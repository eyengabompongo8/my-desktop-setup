#!/usr/bin/env bash
set -euo pipefail

EMOJI="${1:-}"
FOCUS_RELEASED="${2:-0}"
[[ -z "$EMOJI" ]] && exit 0

STATE_DIR="${XDG_RUNTIME_DIR:-/tmp}/qs_emoji_insert"
mkdir -p "$STATE_DIR"

SEQ_FILE="$STATE_DIR/seq"
BACKUP_DATA="$STATE_DIR/clip_backup"
BACKUP_MIME="$STATE_DIR/clip_mime"
BACKUP_EMPTY="$STATE_DIR/clip_empty"
LOCK_FILE="$STATE_DIR/active"

# Increment sequence counter so rapid clicks share one backup and restore once at the end
SEQ=$(( $(cat "$SEQ_FILE" 2>/dev/null || echo 0) + 1 ))
echo "$SEQ" > "$SEQ_FILE"

# Snapshot current clipboard only if no insert burst is already in flight
if [[ ! -f "$LOCK_FILE" ]]; then
    touch "$LOCK_FILE"
    rm -f "$BACKUP_DATA" "$BACKUP_MIME" "$BACKUP_EMPTY"

    MIME=$(wl-paste --list-types 2>/dev/null | head -n 1 || true)
    if [[ -n "$MIME" ]]; then
        printf '%s' "$MIME" > "$BACKUP_MIME"
        wl-paste --no-newline --type "$MIME" > "$BACKUP_DATA" 2>/dev/null || touch "$BACKUP_EMPTY"
    else
        touch "$BACKUP_EMPTY"
    fi
fi

# Paste emoji into the currently focused Hyprland window
wl-copy -- "$EMOJI" >/dev/null 2>&1
if [[ "$FOCUS_RELEASED" == "1" ]]; then
    sleep 0.085
else
    sleep 0.045
fi

WIN_CLASS=$(hyprctl activewindow -j 2>/dev/null | jq -r '.class // empty' || true)
case "$WIN_CLASS" in
    kitty|alacritty|foot|wezterm|org.wezfurlong.wezterm|com.mitchellh.ghostty)
        hyprctl dispatch 'hl.dsp.send_shortcut({ mods = "CTRL SHIFT", key = "V" })' >/dev/null 2>&1 || true
        ;;
    *)
        hyprctl dispatch 'hl.dsp.send_shortcut({ mods = "CTRL", key = "V" })' >/dev/null 2>&1 || true
        ;;
esac

# Wait for the target app to consume the paste, then clean up cliphist & restore clipboard
sleep 0.16

# Remove this temporary emoji from cliphist if it landed at the top
if command -v cliphist >/dev/null 2>&1; then
    TOP_ENTRY=$(cliphist list 2>/dev/null | head -n 1 || true)
    if [[ "$TOP_ENTRY" == *$'\t'"$EMOJI" ]]; then
        printf '%s\n' "$TOP_ENTRY" | cliphist delete >/dev/null 2>&1 || true
    fi
fi

# Only restore the original clipboard if no newer emoji click superseded us
CURRENT_SEQ=$(cat "$SEQ_FILE" 2>/dev/null || echo 0)
if [[ "$CURRENT_SEQ" == "$SEQ" ]]; then
    if [[ -f "$BACKUP_EMPTY" ]]; then
        wl-copy --clear >/dev/null 2>&1 || true
    elif [[ -f "$BACKUP_DATA" && -f "$BACKUP_MIME" ]]; then
        ORIG_MIME=$(cat "$BACKUP_MIME")
        wl-copy --type "$ORIG_MIME" < "$BACKUP_DATA" >/dev/null 2>&1 || true
    fi
    rm -f "$LOCK_FILE" "$BACKUP_DATA" "$BACKUP_MIME" "$BACKUP_EMPTY"
fi
