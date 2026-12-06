#!/usr/bin/env bash

source "$(dirname "${BASH_SOURCE[0]}")/caching.sh"
qs_ensure_cache "wallpaper_picker"

FLAG="$QS_STATE_WALLPAPER_PICKER/wallpaper_initialized"
CACHE_IMG="$QS_CACHE_WALLPAPER_PICKER/current_wallpaper.png"
CACHE_VIDEO="$QS_CACHE_WALLPAPER_PICKER/current_wallpaper_video"

RELOAD_SCRIPT_PATH="$(dirname "${BASH_SOURCE[0]}")/quickshell/wallpaper/matugen_reload.sh"

wait_for_awww() {
    local i=0
    while [ "$i" -lt 30 ]; do
        if awww query >/dev/null 2>&1 && [ -n "$(awww query 2>/dev/null)" ]; then
            return 0
        fi
        sleep 0.1
        i=$((i + 1))
    done
    return 1
}

restore_wallpaper() {
    local target_mon="${1:-}"
    if wait_for_awww && [ -f "$CACHE_IMG" ]; then
        if [ -n "$target_mon" ]; then
            awww img -o "$target_mon" "$CACHE_IMG" --transition-type none >/dev/null 2>&1 &
        else
            # Fill any uninitialized/blank outputs (e.g., a newly connected monitor with no awww cache)
            while IFS= read -r mon; do
                [ -n "$mon" ] || continue
                awww img -o "$mon" "$CACHE_IMG" --transition-type none >/dev/null 2>&1 &
            done < <(awww query 2>/dev/null | awk -F': ' '/currently displaying: color:/ { print $2 }')
        fi
    fi

    if [ -f "$CACHE_VIDEO" ]; then
        local video_file
        video_file=$(cat "$CACHE_VIDEO")
        if [ -n "$video_file" ] && [ -f "$video_file" ] && ! pgrep -x mpvpaper >/dev/null 2>&1; then
            mpvpaper -p -o 'loop --no-audio --load-scripts=no --hwdec=nvdec --hwdec-extra-frames=1 --vo=gpu --gpu-dumb-mode=yes --scale=bilinear --cscale=bilinear --dscale=bilinear --dither=no --demuxer-max-bytes=10M --demuxer-max-back-bytes=0 --demuxer-readahead-secs=1 --cache=no' '*' "$video_file" >/dev/null 2>&1 &
        fi
    fi
}

# Fast path for monitor hotplug: only restore wallpaper on the newly attached output
if [ "${1:-}" = "--restore-wallpaper" ]; then
    restore_wallpaper "${2:-}"
    exit 0
fi

# If the flag exists, restore any missing/video wallpaper, run matugen and the reload script, then exit
if [ -f "$FLAG" ]; then
    restore_wallpaper

    # Use the cached wallpaper image for matugen
    if [ -f "$CACHE_IMG" ]; then
        matugen image "$CACHE_IMG" --source-color-index 0
    fi
    
    if [ -f "$RELOAD_SCRIPT_PATH" ]; then
        chmod +x "$RELOAD_SCRIPT_PATH"
        bash "$RELOAD_SCRIPT_PATH"
    fi
    
    exit 0
fi

# If no wallpaper dir is set, default to a common one to prevent find from failing
WALLPAPER_DIR="${WALLPAPER_DIR:-$HOME/Pictures/Wallpapers}"

sleep 0.5

# Find a random file
file=$(find "$WALLPAPER_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" \) 2>/dev/null | shuf -n 1)

if [ -n "$file" ]; then
    # Copy to our persistent cache location instead of /tmp
    cp "$file" "$CACHE_IMG"
    
    awww img "$file" --transition-type any --transition-pos 0.5,0.5 --transition-fps 144 --transition-duration 1 &
    
    matugen image "$file" --source-color-index 0
    
    # Execute reload script if it exists
    if [ -f "$RELOAD_SCRIPT_PATH" ]; then
        chmod +x "$RELOAD_SCRIPT_PATH"
        bash "$RELOAD_SCRIPT_PATH"
    fi
fi

mkdir -p "$(dirname "$FLAG")"
touch "$FLAG"
