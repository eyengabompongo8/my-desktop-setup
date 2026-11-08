#!/usr/bin/env bash

# Arguments: [sound_name_or_file] [volume_0_to_1] [pack]
EVENT_OR_FILE="${1:-}"
VOLUME="${2:-1.0}"
PACK="${3:-default}"

[ -z "$EVENT_OR_FILE" ] && exit 0

SOUNDS_DIR="$HOME/.config/hypr/scripts/quickshell/sounds"
TARGET_FILE=""

# If direct file path provided
if [[ -f "$EVENT_OR_FILE" ]]; then
    TARGET_FILE="$EVENT_OR_FILE"
else
    # Check active pack then fallback to default pack
    CANDIDATES=(
        "$SOUNDS_DIR/packs/$PACK/${EVENT_OR_FILE}"
        "$SOUNDS_DIR/packs/$PACK/${EVENT_OR_FILE}.wav"
        "$SOUNDS_DIR/packs/$PACK/${EVENT_OR_FILE}.oga"
        "$SOUNDS_DIR/packs/$PACK/${EVENT_OR_FILE}.ogg"
        "$SOUNDS_DIR/packs/default/${EVENT_OR_FILE}"
        "$SOUNDS_DIR/packs/default/${EVENT_OR_FILE}.wav"
        "$SOUNDS_DIR/packs/default/${EVENT_OR_FILE}.oga"
        "$SOUNDS_DIR/packs/default/${EVENT_OR_FILE}.ogg"
    )
    for c in "${CANDIDATES[@]}"; do
        if [[ -f "$c" ]]; then
            TARGET_FILE="$c"
            break
        fi
    done
fi

[ -z "$TARGET_FILE" ] || [ ! -f "$TARGET_FILE" ] && exit 0

# Volume clamp (0.0 - 1.0)
VOL=$(awk -v v="$VOLUME" 'BEGIN { if (v < 0) v = 0; if (v > 1) v = 1; printf "%.2f", v }')
[ "$VOL" = "0.00" ] && exit 0

# Playback engine cascade: PipeWire (pw-play) -> PulseAudio (paplay) -> libcanberra
if command -v pw-play &>/dev/null; then
    exec pw-play --volume "$VOL" "$TARGET_FILE" 2>/dev/null
elif command -v paplay &>/dev/null; then
    PA_VOL=$(awk -v v="$VOL" 'BEGIN { printf "%d", v * 65536 }')
    exec paplay --volume="$PA_VOL" "$TARGET_FILE" 2>/dev/null
elif command -v canberra-gtk-play &>/dev/null; then
    exec canberra-gtk-play -f "$TARGET_FILE" 2>/dev/null
fi
