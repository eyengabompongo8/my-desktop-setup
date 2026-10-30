#!/usr/bin/env bash

# Source and initialize quickshell dynamic caching
source "$(dirname "${BASH_SOURCE[0]}")/caching.sh"
qs_ensure_cache "lock"

SNAPSHOT="/tmp/quickshell_lock_bg.png"
trap 'rm -f "$SNAPSHOT"' EXIT

# Capture ultra-fast uncompressed snapshot for the fade transition
if command -v grim >/dev/null 2>&1; then
    grim -l 0 "$SNAPSHOT" 2>/dev/null
fi

quickshell -p ~/.config/hypr/scripts/quickshell/Lock.qml
