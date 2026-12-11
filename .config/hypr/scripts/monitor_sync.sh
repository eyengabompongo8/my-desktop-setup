#!/usr/bin/env bash
# ==============================================================================
# monitor_sync.sh - Sync wallpaper and Quickshell overlays across active monitors
# Triggered by Hyprland monitor.added / monitor.layout_changed events and
# MonitorPopup layout changes.
# ==============================================================================

set -u

SCRIPT_DIR="$(dirname "${BASH_SOURCE[0]}")"
source "$SCRIPT_DIR/caching.sh"

LOCK_FILE="$QS_RUN_DIR/monitor_sync.lock"
PENDING_FILE="$QS_RUN_DIR/monitor_sync.pending"
LOG_FILE="$QS_LOG_DIR/monitor_sync.log"

log_msg() {
    mkdir -p "$QS_LOG_DIR"
    printf '[%s] %s\n' "$(date '+%H:%M:%S')" "$1" >> "$LOG_FILE"
}

# Mark a sync as pending so rapid bursts of monitor events coalesce cleanly
touch "$PENDING_FILE"

exec 9>"$LOCK_FILE"
if ! flock -n 9; then
    exit 0
fi

sync_once() {
    # Give Hyprland a moment to finish Wayland output negotiation
    sleep 0.8
    log_msg "Running monitor_sync wallpaper pass"

    # Ensure wallpaper (awww / mpvpaper) is applied on every active monitor
    if [ -x "$SCRIPT_DIR/restore_wallpaper.sh" ]; then
        "$SCRIPT_DIR/restore_wallpaper.sh" --ensure 9>&-
    fi
}

while [ -f "$PENDING_FILE" ]; do
    rm -f "$PENDING_FILE"
    sync_once
done
