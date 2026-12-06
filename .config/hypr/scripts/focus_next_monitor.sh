#!/bin/bash

# Cycle focus to the next monitor
hyprctl dispatch 'hl.dsp.focus({ monitor = "+1" })'

# Get the newly focused monitor's geometry
monitor=$(hyprctl monitors -j | jq '.[] | select(.focused == true)')
x=$(echo "$monitor" | jq '(.x + (.width / 2 / .scale)) | round')
y=$(echo "$monitor" | jq '(.y + (.height / 2 / .scale)) | round')

# Move cursor to the center of that monitor
if [[ -n "$x" && -n "$y" ]]; then
  hyprctl dispatch "hl.dsp.cursor.move({ x = $x, y = $y })"
fi
