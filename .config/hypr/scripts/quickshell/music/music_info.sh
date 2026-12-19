#!/usr/bin/env bash

# -----------------------------------------------------------------------------
# CACHING & INITIALIZATION
# -----------------------------------------------------------------------------
source "$(dirname "${BASH_SOURCE[0]}")/../../caching.sh"
qs_ensure_cache "music"

TMP_DIR="$QS_RUN_MUSIC/covers"
STATE_FILE="$QS_STATE_MUSIC/last_state.json"

mkdir -p "$TMP_DIR"
PLACEHOLDER="$TMP_DIR/placeholder_blank.png"

# Prevent cold-boot D-Bus hangs from keeping the script alive
PT="timeout 1.5 playerctl"

# ImageMagick command detection
if command -v magick >/dev/null 2>&1; then
    IM="magick"
else
    IM="convert"
fi

# --- 1. ENSURE PLACEHOLDER EXISTS ---
if [ ! -f "$PLACEHOLDER" ]; then
    $IM -size 500x500 xc:"#313244" "$PLACEHOLDER" 2>/dev/null
fi

# Optional targeted player argument
TARGET_PLAYER="$1"

# --- 2. DEVICE INFO (WIREWPLUMBER) ---
dev_icon="󰓃"; dev_name="Speaker"
node_name=$(timeout 0.5 wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk -F'"' '/node\.name/ {print $2}')
node_desc=$(timeout 0.5 wpctl inspect @DEFAULT_AUDIO_SINK@ 2>/dev/null | awk -F'"' '/node\.description/ {print $2}')

if [[ "$node_name" == *"bluez"* ]]; then
    dev_icon="󰂯"
    [ -n "$node_desc" ] && dev_name="$node_desc" || dev_name="Bluetooth"
elif [[ "$node_name" == *"usb"* ]]; then
    dev_icon="󰓃"; dev_name="USB Audio"
elif [[ "$node_name" == *"pci"* ]]; then
    dev_icon="󰓃"; dev_name="System"
elif [ -n "$node_desc" ]; then
    dev_name="$node_desc"
fi

# --- 3. DISCOVER ALL RUNNING PLAYERS (Preserve playerctld MRU Order) ---
ALL_PLAYERS_RAW=$($PT -l 2>/dev/null | awk '!seen[$0]++')

players_json_arr=()
primary_idx=-1
primary_status=""
idx=0

if [ -n "$ALL_PLAYERS_RAW" ]; then
    while IFS= read -r p; do
        p=$(echo "$p" | tr -d '[:space:]')
        [ -z "$p" ] && continue
        # Ignore playerctld proxy daemon as it duplicates another player
        [ "$p" = "playerctld" ] && continue

        # Single query to fetch all metadata at once with unambiguous Unit Separator delimiter
        SEP=$'\x1f'
        raw_info=$($PT -p "$p" metadata --format "{{status}}${SEP}{{playerName}}${SEP}{{title}}${SEP}{{artist}}${SEP}{{mpris:artUrl}}${SEP}{{mpris:length}}${SEP}{{position}}" 2>/dev/null)

        if [ -n "$raw_info" ]; then
            IFS="$SEP" read -r p_status p_player_raw p_title p_artist p_rawUrl p_len_micro p_pos_micro <<< "$raw_info"
        else
            p_status=$($PT -p "$p" status 2>/dev/null)
            [ -z "$p_status" ] && continue
            p_player_raw=$($PT -p "$p" status -f "{{playerName}}" 2>/dev/null | head -n 1)
            p_title=""
            p_artist=""
            p_rawUrl=""
            p_len_micro=0
            p_pos_micro=0
        fi

        [ -z "$p_player_raw" ] && p_player_raw="$p"
        p_player_nice="${p_player_raw^}"
        [ -z "$p_title" ] && p_title="${p_player_nice}"

        # Timing calculations
        if [ -n "$p_len_micro" ] && [ "$p_len_micro" -gt 0 ] 2>/dev/null; then
            p_len_sec=$((p_len_micro / 1000000))
        else
            p_len_sec=0
        fi

        if [ "$p_status" != "Stopped" ] && [ -n "$p_pos_micro" ] && [ "$p_pos_micro" -gt 0 ] 2>/dev/null; then
            p_pos_sec=$((p_pos_micro / 1000000))
        else
            p_pos_sec=0
        fi

        p_len_str=$(printf "%02d:%02d" $((p_len_sec/60)) $((p_len_sec%60)))
        p_pos_str=$(printf "%02d:%02d" $((p_pos_sec/60)) $((p_pos_sec%60)))
        p_time_str="${p_pos_str} / ${p_len_str}"

        if [ "$p_len_sec" -gt 0 ]; then
            p_percent=$((p_pos_sec * 100 / p_len_sec))
        else
            p_percent=0
        fi

        # Cover art processing
        if [ -n "$p_rawUrl" ]; then
            trackHash=$(echo "$p_rawUrl" | md5sum | cut -d" " -f1)
        else
            idStr="${p_title:-unknown}-${p_artist:-unknown}"
            trackHash=$(echo "$idStr" | md5sum | cut -d" " -f1)
        fi

        p_finalArt="$TMP_DIR/${trackHash}_art.jpg"
        p_blurPath="$TMP_DIR/${trackHash}_blur.png"
        p_colorPath="$TMP_DIR/${trackHash}_grad.txt"
        p_textPath="$TMP_DIR/${trackHash}_text.txt"
        p_lockFile="$TMP_DIR/${trackHash}.lock"

        p_displayArt="$PLACEHOLDER"
        p_displayBlur="$PLACEHOLDER"
        p_displayGrad="linear-gradient(45deg, #cba6f7, #89b4fa, #f38ba8, #cba6f7)"
        p_displayText="#cdd6f4"

        if [ -f "$p_finalArt" ] && [ -s "$p_finalArt" ]; then
            p_displayArt="$p_finalArt"
            if [ -f "$p_blurPath" ]; then p_displayBlur="$p_blurPath"; fi
            if [ -f "$p_colorPath" ]; then p_displayGrad=$(cat "$p_colorPath"); fi
            if [ -f "$p_textPath" ]; then p_displayText=$(cat "$p_textPath"); fi
        else
            if [ ! -f "$p_lockFile" ] && [ -n "$p_rawUrl" ]; then
                touch "$p_lockFile"
                (
                    tempArt="$TMP_DIR/${trackHash}_temp_art.jpg"
                    tempBlur="$TMP_DIR/${trackHash}_temp_blur.png"

                    if [[ "$p_rawUrl" == http* ]]; then
                        curl -s -L --max-time 10 -o "$tempArt" "$p_rawUrl"
                    else
                        cleanPath=$(echo "$p_rawUrl" | sed 's/file:\/\///g')
                        if [ -f "$cleanPath" ]; then
                            cp "$cleanPath" "$tempArt"
                        else
                            cp "$PLACEHOLDER" "$tempArt"
                        fi
                    fi

                    if [ ! -s "$tempArt" ]; then
                        cp "$PLACEHOLDER" "$tempArt"
                    fi

                    isPlaceholder=$($IM "$tempArt" -format "%[hex:u.p{0,0}]" info: 2>/dev/null | cut -c1-6)

                    if [[ "$isPlaceholder" == "313244" ]] || [[ -z "$isPlaceholder" ]]; then
                        cp "$tempArt" "$tempBlur"
                    else
                        $IM "$tempArt" -blur 0x20 -brightness-contrast -30x-10 "$tempBlur" 2>/dev/null

                        colors=$($IM "$tempArt" -resize 50x50 -alpha off +dither -quantize RGB -colors 3 -depth 8 -format "%c" histogram:info: 2>/dev/null | grep -E -o '#[0-9A-Fa-f]{6}' | head -n 3 | tr '\n' ' ')
                        read -r -a color_array <<< "$colors"

                        c1=${color_array[0]:-#cba6f7}
                        c2=${color_array[1]:-$c1}
                        c3=${color_array[2]:-$c1}

                        echo "linear-gradient(45deg, $c1, $c2, $c3, $c1)" > "$p_colorPath"

                        opp_raw=$($IM xc:"$c1" -alpha off -negate -depth 8 -format "%[hex:u]" info: 2>/dev/null | grep -E -o '[0-9A-Fa-f]{6}' | head -n 1)
                        if [ -n "$opp_raw" ]; then
                            echo "#$opp_raw" > "$p_textPath"
                        else
                            echo "#cdd6f4" > "$p_textPath"
                        fi
                    fi

                    mv "$tempBlur" "$p_blurPath"
                    mv "$tempArt" "$p_finalArt"

                    rm "$p_lockFile"
                    (cd "$TMP_DIR" && ls -1t | tail -n +31 | xargs -r rm 2>/dev/null)
                ) </dev/null >/dev/null 2>&1 &
            fi
        fi

        item_json=$(jq -n -c \
            --arg title "$p_title" \
            --arg artist "$p_artist" \
            --arg status "$p_status" \
            --arg len "$p_len_sec" \
            --arg pos "$p_pos_sec" \
            --arg len_str "$p_len_str" \
            --arg pos_str "$p_pos_str" \
            --arg time_str "$p_time_str" \
            --arg percent "$p_percent" \
            --arg source "$p_player_nice" \
            --arg pname "$p_player_raw" \
            --arg blur "$p_displayBlur" \
            --arg grad "$p_displayGrad" \
            --arg txtColor "$p_displayText" \
            --arg devIcon "$dev_icon" \
            --arg devName "$dev_name" \
            --arg finalArt "$p_displayArt" \
            '{
                title: $title,
                artist: $artist,
                status: $status,
                length: ($len | tonumber),
                position: ($pos | tonumber),
                lengthStr: $len_str,
                positionStr: $pos_str,
                timeStr: $time_str,
                percent: ($percent | tonumber),
                source: $source,
                playerName: $pname,
                blur: $blur,
                grad: $grad,
                textColor: $txtColor,
                deviceIcon: $devIcon,
                deviceName: $devName,
                artUrl: $finalArt
            }')

        players_json_arr+=("$item_json")

        # Select primary player (honoring TARGET_PLAYER if matched, else prefer Playing, then Paused)
        if [ -n "$TARGET_PLAYER" ] && [ "$p_player_raw" = "$TARGET_PLAYER" -o "$p" = "$TARGET_PLAYER" ]; then
            primary_idx=$idx
            primary_status="$p_status"
        elif [ -z "$TARGET_PLAYER" ] || [ "$primary_idx" -lt 0 ]; then
            if [ "$p_status" = "Playing" ] && [ "$primary_status" != "Playing" ]; then
                primary_idx=$idx
                primary_status="Playing"
            elif [ "$p_status" = "Paused" ] && [ "$primary_idx" -lt 0 ]; then
                primary_idx=$idx
                primary_status="Paused"
            elif [ "$primary_idx" -lt 0 ]; then
                primary_idx=$idx
                primary_status="$p_status"
            fi
        fi

        idx=$((idx + 1))
    done <<< "$ALL_PLAYERS_RAW"
fi

# --- 4. OUTPUT RESULTS ---
if [ ${#players_json_arr[@]} -gt 0 ]; then
    [ "$primary_idx" -lt 0 ] && primary_idx=0
    primary_json="${players_json_arr[$primary_idx]}"

    # Save state if primary is playing
    prim_status=$(echo "$primary_json" | jq -r '.status')
    if [ "$prim_status" = "Playing" ]; then
        prim_pos=$(echo "$primary_json" | jq -r '.position')
        prim_len=$(echo "$primary_json" | jq -r '.length')
        jq -n -c --argjson pos_sec "$prim_pos" --argjson len_sec "$prim_len" \
            '{pos_sec: $pos_sec, len_sec: $len_sec}' > "$STATE_FILE"
    fi

    # Output combined JSON
    printf '%s\n' "${players_json_arr[@]}" | jq -s -c \
        --argjson primary "$primary_json" \
        '$primary + {players: .}'
else
    # --- FALLBACK (Stopped / No Active Players) ---
    if [ -f "$STATE_FILE" ]; then
        last_pos_sec=$(jq -r '.pos_sec' "$STATE_FILE" 2>/dev/null)
        last_len_sec=$(jq -r '.len_sec' "$STATE_FILE" 2>/dev/null)
    else
        last_pos_sec=0; last_len_sec=0
    fi

    if [ -z "$last_pos_sec" ] || [ "$last_pos_sec" = "null" ]; then last_pos_sec=0; fi
    if [ -z "$last_len_sec" ] || [ "$last_len_sec" = "null" ] || [ "$last_len_sec" -eq 0 ]; then last_len_sec=1; fi

    last_percent=$((last_pos_sec * 100 / last_len_sec))
    last_pos_str=$(printf "%02d:%02d" $((last_pos_sec/60)) $((last_pos_sec%60)))
    last_len_str=$(printf "%02d:%02d" $((last_len_sec/60)) $((last_len_sec%60)))
    last_time_str="${last_pos_str} / ${last_len_str}"

    jq -n -c \
        --arg placeholder "$PLACEHOLDER" \
        --arg pos_str "$last_pos_str" \
        --arg len_str "$last_len_str" \
        --arg time_str "$last_time_str" \
        --argjson percent "$last_percent" \
        --arg devIcon "$dev_icon" \
        --arg devName "$dev_name" \
        '{
            title: "Not Playing",
            artist: "",
            status: "Stopped",
            percent: $percent,
            length: 0,
            position: 0,
            lengthStr: $len_str,
            positionStr: $pos_str,
            timeStr: $time_str,
            source: "Offline",
            playerName: "",
            blur: $placeholder,
            grad: "linear-gradient(45deg, #cba6f7, #89b4fa, #f38ba8, #cba6f7)",
            textColor: "#cdd6f4",
            deviceIcon: $devIcon,
            deviceName: $devName,
            artUrl: $placeholder,
            players: []
        }'
fi
