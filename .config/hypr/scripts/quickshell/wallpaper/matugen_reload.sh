#!/usr/bin/env bash

# ------------------------------------------------------------------------------
# 1. Flatten Matugen v4.0 Nested JSON for Quickshell
# ------------------------------------------------------------------------------
# Updated to match your config.toml output path
QS_JSON="$HOME/.config/hypr/scripts/quickshell/qs_colors.json"

python3 -c '
import json
import sys

def flatten_colors(obj):
    if isinstance(obj, dict):
        if "color" in obj and isinstance(obj["color"], str):
            return obj["color"]
        return {k: flatten_colors(v) for k, v in obj.items()}
    elif isinstance(obj, list):
        return [flatten_colors(x) for x in obj]
    return obj

target_file = sys.argv[1]
try:
    with open(target_file, "r") as f:
        data = json.load(f)
    
    flat_data = flatten_colors(data)
    
    with open(target_file, "w") as f:
        json.dump(flat_data, f, indent=4)
        
except FileNotFoundError:
    pass
except Exception as e:
    print(f"Error flattening JSON: {e}")
' "$QS_JSON"

# ------------------------------------------------------------------------------
# 2. Flatten Matugen v4.0 Output in Standard Text Configs
# ------------------------------------------------------------------------------
# If Tera dumped {"color": "#hex"} into your text files, this strips it to #hex.
TEXT_FILES=(
    "$HOME/.config/hypr/scripts/quickshell/qs_colors.json"
    "$HOME/.config/kitty/kitty-matugen-colors.conf"
    "$HOME/.config/rofi/theme.rasi"
    "$HOME/.cache/matugen/colors-gtk.css"
    "$HOME/.config/qt5ct/colors/matugen.conf"
    "$HOME/.config/qt6ct/colors/matugen.conf"
    "$HOME/.config/qt5ct/qss/matugen-style.qss"
    "$HOME/.config/qt6ct/qss/matugen-style.qss"
    "$HOME/.config/hypr/colors.lua"
)

for file in "${TEXT_FILES[@]}"; do
    # Check if file exists and we have write permissions (avoids sudo password hangs on SDDM)
    if [ -f "$file" ] && [ -w "$file" ]; then
        # Looks for {"color": "#abcdef"} and replaces it with #abcdef
        sed -i -E 's/\{[[:space:]]*"color":[[:space:]]*"([^"]+)"[[:space:]]*\}/\1/g' "$file"
    elif [ -f "$file" ]; then
        echo "Warning: No write permission for $file (Skipping text clean-up)"
    fi
done

# ------------------------------------------------------------------------------
# 3. Sync SDDM Theme Wallpaper & Colors (if writable without sudo)
# ------------------------------------------------------------------------------
SDDM_THEME_DIR="/usr/share/sddm/themes/matugen-minimal"
CURRENT_WP="$HOME/.cache/quickshell/wallpaper_picker/current_wallpaper.png"

if [ -f "$CURRENT_WP" ] && { [ -w "$SDDM_THEME_DIR/wallpaper.jpg" ] || [ -w "$SDDM_THEME_DIR" ]; }; then
    cp "$CURRENT_WP" "$SDDM_THEME_DIR/wallpaper.jpg" 2>/dev/null || true
    chmod 644 "$SDDM_THEME_DIR/wallpaper.jpg" 2>/dev/null || true
fi

if [ -f "$QS_JSON" ] && { [ -w "$SDDM_THEME_DIR/Colors.qml" ] || [ -w "$SDDM_THEME_DIR" ]; }; then
    python3 -c '
import json
import sys

qs_json_path, colors_qml_path = sys.argv[1], sys.argv[2]
keys = [
    ("base", "#1e1e2e"),
    ("crust", "#11111b"),
    ("mantle", "#181825"),
    ("text", "#cdd6f4"),
    ("subtext0", "#a6adc8"),
    ("surface0", "#313244"),
    ("surface1", "#45475a"),
    ("surface2", "#585b70"),
    ("mauve", "#cba6f7"),
    ("red", "#f38ba8"),
    ("peach", "#fab387"),
    ("blue", "#89b4fa"),
    ("green", "#a6e3a1"),
]
try:
    with open(qs_json_path, "r", encoding="utf-8") as f:
        data = json.load(f)
    lines = ["pragma Singleton", "import QtQuick", "QtObject {"]
    for key, fallback in keys:
        val = data.get(key, fallback)
        if not isinstance(val, str) or not val.startswith("#"):
            val = fallback
        lines.append(f"    readonly property color {key}: \"{val}\"")
    lines.append("}")
    with open(colors_qml_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
except (OSError, json.JSONDecodeError) as e:
    print(f"Error syncing SDDM Colors.qml: {e}")
' "$QS_JSON" "$SDDM_THEME_DIR/Colors.qml"
    chmod 644 "$SDDM_THEME_DIR/Colors.qml" 2>/dev/null || true
fi

# ------------------------------------------------------------------------------
# 4. Reload System Components
# ------------------------------------------------------------------------------

# Reload Kitty instances
killall -USR1 kitty 2>/dev/null || true
