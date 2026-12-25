#!/usr/bin/env bash
# ==============================================================================
# restore_wallpaper.sh - Restore/sync current wallpaper across active monitors
# Uses current_wallpaper.png (and optional current_wallpaper_video) written by
# WallpaperPicker.qml. Handles both static images (awww) and video (mpvpaper).
# Usage:
#   restore_wallpaper.sh [--ensure] [--wait]
# ==============================================================================

set -u

SCRIPT_DIR="$(dirname "${BASH_SOURCE[0]}")"
# shellcheck source=/dev/null
source "$SCRIPT_DIR/caching.sh"
qs_ensure_cache "wallpaper_picker"

CACHE_DIR="$QS_CACHE_WALLPAPER_PICKER"
CACHE_IMG="$CACHE_DIR/current_wallpaper.png"
CACHE_VID="$CACHE_DIR/current_wallpaper_video"
LOCK_FILE="$QS_RUN_DIR/wallpaper_restore.lock"
LOG_FILE="$QS_LOG_DIR/awww_debug.log"

MPV_OPTS="loop --no-audio --load-scripts=no --hwdec=nvdec --hwdec-extra-frames=1 --vo=gpu --gpu-dumb-mode=yes --scale=bilinear --cscale=bilinear --dscale=bilinear --dither=no --demuxer-max-bytes=10M --demuxer-max-back-bytes=0 --demuxer-readahead-secs=1 --cache=no"

ENSURE_ONLY=false
WAIT_SETTLE=false
for arg in "$@"; do
    case "$arg" in
        --ensure) ENSURE_ONLY=true ;;
        --wait) WAIT_SETTLE=true ;;
    esac
done

# Acquire lock with short retry to coalesce rapid hotplug events
exec 9>"$LOCK_FILE"
if ! flock -w 3 9; then
    exit 0
fi

if [ "$WAIT_SETTLE" = true ]; then
    sleep 0.45
fi

# Ensure awww-daemon is running and responsive
if ! pgrep -x "awww-daemon" >/dev/null 2>&1; then
    awww-daemon >/dev/null 2>&1 &
    disown 2>/dev/null || true
    for _ in $(seq 1 25); do
        awww query >/dev/null 2>&1 && break
        sleep 0.1
    done
fi

[ ! -f "$CACHE_IMG" ] && [ ! -f "$CACHE_VID" ] && exit 0

python3 - "$CACHE_IMG" "$CACHE_VID" "$ENSURE_ONLY" "$MPV_OPTS" "$LOG_FILE" <<'PY'
import json
import os
import subprocess
import sys
import time

cache_img, cache_vid_file, ensure_only_str, mpv_opts, log_file = sys.argv[1:6]
ensure_only = ensure_only_str == "true"

vid_src = ""
if os.path.isfile(cache_vid_file):
    try:
        with open(cache_vid_file, encoding="utf-8") as f:
            candidate = f.read().strip()
        if candidate and os.path.isfile(candidate):
            vid_src = candidate
    except OSError:
        vid_src = ""

# Active non-disabled, non-mirrored monitors from Hyprland
try:
    mons = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True))
except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
    mons = []

active_mons = [
    m["name"]
    for m in mons
    if not m.get("disabled", False) and m.get("mirrorOf", "none") in ("", "none", None)
]
if not active_mons:
    sys.exit(0)

# Inspect current layers per monitor
try:
    layers = json.loads(subprocess.check_output(["hyprctl", "layers", "-j"], text=True))
except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
    layers = {}


def monitor_has_layer(mon_name, namespace):
    mon_data = layers.get(mon_name, {})
    levels = mon_data.get("levels", {})
    for lvl_items in levels.values():
        for item in lvl_items:
            if item.get("namespace") == namespace:
                return True
    return False


# Inspect current awww images per monitor
awww_current = {}
try:
    out = subprocess.check_output(["awww", "query"], text=True, stderr=subprocess.DEVNULL)
    for line in out.splitlines():
        parts = line.split(":")
        if len(parts) >= 2:
            mname = parts[1].strip() if parts[0].strip() == "" else parts[0].strip()
            if "image:" in line:
                awww_current[mname] = line.split("image:", 1)[1].strip()
except (OSError, subprocess.SubprocessError):
    pass


def apply_awww_for_monitor(mon, img_path):
    for _ in range(4):
        with open(log_file, "a", encoding="utf-8") as lf:
            res = subprocess.run(
                ["awww", "img", "-o", mon, img_path, "--transition-type", "none"],
                stdout=subprocess.DEVNULL,
                stderr=lf,
                check=False,
            )
        if res.returncode == 0:
            return True
        time.sleep(0.35)
    return False


# 1. Ensure awww static/backdrop image is applied where needed
if os.path.isfile(cache_img):
    need_daemon_restart = False
    for mon in active_mons:
        has_image = bool(awww_current.get(mon, ""))
        if (not ensure_only) or (not has_image) or (not monitor_has_layer(mon, "awww-daemon")):
            if not apply_awww_for_monitor(mon, cache_img):
                need_daemon_restart = True

    if not need_daemon_restart:
        try:
            layers = json.loads(subprocess.check_output(["hyprctl", "layers", "-j"], text=True))
            if not all(monitor_has_layer(m, "awww-daemon") for m in active_mons):
                need_daemon_restart = True
        except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
            pass

    if need_daemon_restart:
        subprocess.run(["awww", "kill"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
        subprocess.run(["pkill", "-x", "awww-daemon"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
        time.sleep(0.2)
        subprocess.Popen(["awww-daemon"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        for _ in range(25):
            if subprocess.run(["awww", "query"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False).returncode == 0:
                break
            time.sleep(0.1)
        for mon in active_mons:
            apply_awww_for_monitor(mon, cache_img)

# 2. Handle mpvpaper video wallpaper if active
if vid_src:
    already_ok = all(monitor_has_layer(m, "mpvpaper") for m in active_mons)
    if already_ok:
        try:
            pg = subprocess.check_output(["pgrep", "-a", "-x", "mpvpaper"], text=True)
            lines = [ln for ln in pg.splitlines() if ln.strip()]
            if not (len(lines) == 1 and vid_src in lines[0] and " * " in lines[0]):
                already_ok = False
        except (OSError, subprocess.SubprocessError):
            already_ok = False
    if not already_ok:
        subprocess.run(["pkill", "-x", "mpvpaper"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
        time.sleep(0.15)
        with open(log_file, "a", encoding="utf-8") as lf:
            subprocess.Popen(
                ["mpvpaper", "-p", "-o", mpv_opts, "*", vid_src],
                stdout=lf,
                stderr=lf,
                start_new_session=True,
            )
else:
    subprocess.run(["pkill", "-x", "mpvpaper"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
PY
