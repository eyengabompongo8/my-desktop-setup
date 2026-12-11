#!/usr/bin/env bash
# ==============================================================================
# restore_wallpaper.sh - Multi-monitor aware wallpaper restore & sync
# Handles both static images (awww) and video wallpapers (mpvpaper).
# Usage:
#   restore_wallpaper.sh [--ensure] [--wait] [--save-video <src> <thumb> <outputs>] [--save-image <src> <outputs>]
# ==============================================================================

set -u

SCRIPT_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$SCRIPT_DIR/caching.sh"
qs_ensure_cache "wallpaper_picker"

CACHE_DIR="$QS_CACHE_WALLPAPER_PICKER"
STATE_FILE="$CACHE_DIR/current_state.json"
CACHE_IMG="$CACHE_DIR/current_wallpaper.png"
LOCK_FILE="$QS_RUN_DIR/wallpaper_restore.lock"
LOG_FILE="$QS_LOG_DIR/awww_debug.log"

MPV_OPTS="loop --no-audio --hwdec=nvdec --hwdec-extra-frames=1 --vo=gpu --gpu-dumb-mode=yes --scale=bilinear --cscale=bilinear --dscale=bilinear --dither=no --demuxer-max-bytes=10M --demuxer-max-back-bytes=0 --demuxer-readahead-secs=1 --cache=no"

save_state() {
    local wtype="$1"
    local src="$2"
    local thumb="$3"
    local outputs="$4"

    mkdir -p "$CACHE_DIR"
    python3 - "$STATE_FILE" "$wtype" "$src" "$thumb" "$outputs" <<'PY'
import json, os, sys
state_file, wtype, src, thumb, outputs = sys.argv[1:6]
state = {"default": {"type": wtype, "source": src, "thumb": thumb}, "per_monitor": {}}
if os.path.exists(state_file):
    try:
        with open(state_file) as f:
            old = json.load(f)
        if isinstance(old, dict):
            state["per_monitor"] = old.get("per_monitor", {})
            if "default" in old:
                state["default"] = old["default"]
    except Exception:
        pass

entry = {"type": wtype, "source": src, "thumb": thumb}
if outputs in ("all", "*", ""):
    state["default"] = entry
    state["per_monitor"] = {}
else:
    if not state.get("default", {}).get("source"):
        state["default"] = entry
    for mon in [m.strip() for m in outputs.split(",") if m.strip()]:
        state["per_monitor"][mon] = entry

tmp = state_file + ".tmp"
with open(tmp, "w") as f:
    json.dump(state, f, indent=2)
os.replace(tmp, state_file)
PY
}

# Handle state-saving subcommands (no lock needed to wait long)
if [[ "${1:-}" == "--save-video" ]]; then
    save_state "video" "${2:-}" "${3:-}" "${4:-all}"
    exit 0
elif [[ "${1:-}" == "--save-image" ]]; then
    save_state "image" "${2:-}" "${2:-}" "${3:-all}"
    exit 0
fi

ENSURE_ONLY=false
WAIT_SETTLE=false
for arg in "$@"; do
    case "$arg" in
        --ensure) ENSURE_ONLY=true ;;
        --wait) WAIT_SETTLE=true ;;
    esac
done

# Acquire non-blocking flock with short retry to coalesce rapid hotplug events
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

# Seed state file if missing by inspecting live mpvpaper / awww / cached image
if [ ! -f "$STATE_FILE" ]; then
    LIVE_VID=$(pgrep -a -x mpvpaper 2>/dev/null | head -n1 | awk '{print $NF}')
    if [ -n "$LIVE_VID" ] && [ -f "$LIVE_VID" ]; then
        save_state "video" "$LIVE_VID" "$CACHE_IMG" "all"
    else
        LIVE_IMG=$(awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)
        if [ -n "$LIVE_IMG" ] && [ -f "$LIVE_IMG" ]; then
            save_state "image" "$LIVE_IMG" "$LIVE_IMG" "all"
        elif [ -f "$CACHE_IMG" ]; then
            save_state "image" "$CACHE_IMG" "$CACHE_IMG" "all"
        fi
    fi
fi

[ ! -f "$STATE_FILE" ] && exit 0

# Compute active outputs & apply wallpapers
python3 - "$STATE_FILE" "$CACHE_IMG" "$ENSURE_ONLY" "$MPV_OPTS" "$LOG_FILE" <<'PY'
import json, os, subprocess, sys, time

state_file, cache_img, ensure_only_str, mpv_opts, log_file = sys.argv[1:6]
ensure_only = (ensure_only_str == "true")

try:
    with open(state_file) as f:
        state = json.load(f)
except Exception:
    sys.exit(0)

default_entry = state.get("default") or {}
per_monitor = state.get("per_monitor") or {}

# Active non-disabled, non-mirrored monitors from Hyprland
try:
    mons = json.loads(subprocess.check_output(["hyprctl", "monitors", "-j"], text=True))
except Exception:
    mons = []

active_mons = [
    m["name"] for m in mons
    if not m.get("disabled", False) and m.get("mirrorOf", "none") in ("", "none", None)
]
if not active_mons:
    sys.exit(0)

# Inspect current layers per monitor
try:
    layers = json.loads(subprocess.check_output(["hyprctl", "layers", "-j"], text=True))
except Exception:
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
        # Format: ": eDP-1: 1600x900, scale: 1.2, currently displaying: image: /path"
        parts = line.split(":")
        if len(parts) >= 2:
            mname = parts[1].strip() if parts[0].strip() == "" else parts[0].strip()
            if "image:" in line:
                awww_current[mname] = line.split("image:", 1)[1].strip()
except Exception:
    pass

# Resolve target entry per active monitor
targets = {}
for mon in active_mons:
    entry = per_monitor.get(mon) or default_entry
    if entry and entry.get("source") and os.path.exists(entry["source"]):
        targets[mon] = entry
    elif os.path.exists(cache_img):
        targets[mon] = {"type": "image", "source": cache_img, "thumb": cache_img}

if not targets:
    sys.exit(0)

# Check if all monitors share the exact same video
all_same_video = (
    len(targets) == len(active_mons)
    and all(t.get("type") == "video" for t in targets.values())
    and len({t.get("source") for t in targets.values()}) == 1
)

# 1. Ensure awww static/backdrop image is applied where needed
def apply_awww_for_monitor(mon, img_path):
    for _ in range(4):
        with open(log_file, "a") as lf:
            res = subprocess.run(
                ["awww", "img", "-o", mon, img_path, "--transition-type", "none"],
                stdout=subprocess.DEVNULL, stderr=lf
            )
        if res.returncode == 0:
            return True
        time.sleep(0.35)
    return False

need_daemon_restart = False
for mon, entry in targets.items():
    img_path = entry.get("thumb") if entry.get("type") == "video" else entry.get("source")
    if not img_path or not os.path.exists(img_path):
        img_path = cache_img
    if not os.path.exists(img_path):
        continue
    cur_img = awww_current.get(mon, "")
    if (not ensure_only) or (cur_img != img_path) or (not monitor_has_layer(mon, "awww-daemon")):
        if not apply_awww_for_monitor(mon, img_path):
            need_daemon_restart = True

# Re-query layers to verify every active monitor actually has an awww-daemon surface
if not need_daemon_restart:
    try:
        layers = json.loads(subprocess.check_output(["hyprctl", "layers", "-j"], text=True))
        if not all(monitor_has_layer(m, "awww-daemon") for m in targets):
            need_daemon_restart = True
    except Exception:
        pass

if need_daemon_restart:
    subprocess.run(["awww", "kill"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run(["pkill", "-x", "awww-daemon"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    time.sleep(0.2)
    subprocess.Popen(["awww-daemon"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    for _ in range(25):
        if subprocess.run(["awww", "query"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
            break
        time.sleep(0.1)
    for mon, entry in targets.items():
        img_path = entry.get("thumb") if entry.get("type") == "video" else entry.get("source")
        if not img_path or not os.path.exists(img_path):
            img_path = cache_img
        if os.path.exists(img_path):
            apply_awww_for_monitor(mon, img_path)

# 2. Handle mpvpaper video wallpapers
if all_same_video:
    vid_src = next(iter(targets.values()))["source"]
    # Check if an existing mpvpaper '*' is already playing vid_src on every active monitor
    already_ok = all(monitor_has_layer(m, "mpvpaper") for m in active_mons)
    if already_ok:
        try:
            pg = subprocess.check_output(["pgrep", "-a", "-x", "mpvpaper"], text=True)
            lines = [l for l in pg.splitlines() if l.strip()]
            if not (len(lines) == 1 and vid_src in lines[0] and " * " in lines[0]):
                already_ok = False
        except Exception:
            already_ok = False
    if not already_ok:
        subprocess.run(["pkill", "-x", "mpvpaper"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(0.15)
        with open(log_file, "a") as lf:
            subprocess.Popen(
                ["mpvpaper", "-p", "-o", mpv_opts, "*", vid_src],
                stdout=lf, stderr=lf, start_new_session=True
            )
else:
    # Mixed per-monitor or purely static images
    video_mons = {m: t["source"] for m, t in targets.items() if t.get("type") == "video"}
    if not video_mons:
        subprocess.run(["pkill", "-x", "mpvpaper"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    else:
        # Check whether existing per-monitor mpvpaper instances match
        need_restart = False
        try:
            pg = subprocess.check_output(["pgrep", "-a", "-x", "mpvpaper"], text=True)
            lines = [l for l in pg.splitlines() if l.strip()]
            if any(" * " in l for l in lines) or len(lines) != len(video_mons):
                need_restart = True
            else:
                for m, src in video_mons.items():
                    if not (monitor_has_layer(m, "mpvpaper") and any((f" {m} " in l and src in l) for l in lines)):
                        need_restart = True
                        break
        except Exception:
            need_restart = True

        if need_restart:
            subprocess.run(["pkill", "-x", "mpvpaper"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            time.sleep(0.15)
            with open(log_file, "a") as lf:
                for m, src in video_mons.items():
                    subprocess.Popen(
                        ["mpvpaper", "-p", "-o", mpv_opts, m, src],
                        stdout=lf, stderr=lf, start_new_session=True
                    )
PY
