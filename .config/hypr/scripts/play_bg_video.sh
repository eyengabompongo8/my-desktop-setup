#!/usr/bin/env bash
# ==============================================================================
# play_bg_video.sh - Play video as desktop wallpaper via mpvpaper
# ==============================================================================

PID_FILE="/tmp/mpvpaper_stream.pid"
LOG_FILE="/tmp/mpvpaper_stream.log"

stop_stream() {
    if [ -f "$PID_FILE" ]; then
        PID=$(cat "$PID_FILE")
        kill -9 "$PID" 2>/dev/null
        rm -f "$PID_FILE"
    fi
    pkill -x "mpvpaper" 2>/dev/null
    
    # Restore standard wallpaper if available
    if [ -f "$HOME/.config/hypr/scripts/init.sh" ]; then
        bash "$HOME/.config/hypr/scripts/init.sh" >/dev/null 2>&1 &
    fi
    
    notify-send -a "mpvpaper" "Video Background" "Video background stopped" -i video-x-generic
    exit 0
}

# Explicit stop
if [ "$1" = "stop" ] || [ "$1" = "kill" ]; then
    stop_stream
fi

# Check if a video stream started by this script is currently active
IS_STREAMING=false
if [ -f "$PID_FILE" ]; then
    RUNNING_PID=$(cat "$PID_FILE")
    if kill -0 "$RUNNING_PID" 2>/dev/null; then
        IS_STREAMING=true
    else
        rm -f "$PID_FILE"
    fi
fi

# Toggle logic:
# - If stream is currently active -> STOP it
# - If stream is NOT active -> proceed to START it
if [ "$1" = "-t" ] || [ "$1" = "--toggle" ]; then
    if [ "$IS_STREAMING" = true ]; then
        stop_stream
    fi
    shift
fi

# Determine video input
INPUT="${1:-}"
if [ -z "$INPUT" ] && command -v wl-paste >/dev/null 2>&1; then
    INPUT=$(wl-paste --no-newline 2>/dev/null)
fi

# Trim leading/trailing whitespace safely without xargs
INPUT="${INPUT#"${INPUT%%[![:space:]]*}"}"
INPUT="${INPUT%"${INPUT##*[![:space:]]}"}"

if [ -z "$INPUT" ]; then
    notify-send -a "mpvpaper" "Video Background" "Clipboard is empty or does not contain a URL" -i dialog-warning
    exit 1
fi

# Validate input as URL or existing file
if ! [[ "$INPUT" =~ ^(https?|rtmp|rtsp|mms):// ]] && [ ! -f "$INPUT" ]; then
    notify-send -a "mpvpaper" "Video Background" "Clipboard does not contain a valid URL or video file" -i dialog-error
    exit 1
fi

# Terminate any existing mpvpaper process before starting the new stream
pkill -x "mpvpaper" 2>/dev/null
sleep 0.15

# Crystal-clear 1080p Full HD options:
# - Prefers high-bitrate HLS (m3u8) streams for YouTube to avoid rate limits and 403 blocks
# - Falls back to best 1080p video + best audio
# - Hardware decoding enabled (auto-safe)
# - Audio enabled with full volume
FORMAT_OPTS="bestvideo[protocol^=m3u8]+bestaudio[protocol^=m3u8]/bestvideo[height<=?1080]+bestaudio/best"
MPV_OPTS="loop --volume=100 --hwdec=auto-safe --ytdl-format=${FORMAT_OPTS} --demuxer-max-bytes=100M --demuxer-readahead-secs=15"

TITLE="${INPUT:0:60}"
[ ${#INPUT} -gt 60 ] && TITLE="${TITLE}..."
notify-send -a "mpvpaper" "Video Background" "Playing (1080p) on background:\n$TITLE" -i video-x-generic

# Launch mpvpaper in background and record its PID
mpvpaper -o "$MPV_OPTS" '*' "$INPUT" > "$LOG_FILE" 2>&1 &
echo $! > "$PID_FILE"

exit 0
