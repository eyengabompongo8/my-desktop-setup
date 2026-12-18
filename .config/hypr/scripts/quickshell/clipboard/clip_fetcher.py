#!/usr/bin/env python3
import json
import os
import subprocess
import sys
import threading
import urllib.parse

VIDEO_EXTENSIONS = {
    ".mp4",
    ".mkv",
    ".webm",
    ".mov",
    ".avi",
    ".m4v",
    ".flv",
    ".wmv",
    ".ogv",
}


def cleanup_cache(all_lines, cache_dir):
    valid_ids = set()
    # Keep top 100 recent IDs to prevent infinite cache bloat
    for line in all_lines[:100]:
        if "\t" in line:
            valid_ids.add(line.split("\t", 1)[0])

    try:
        for f in os.listdir(cache_dir):
            if f.endswith(".png"):
                iid = f[:-4]
            elif f.endswith(".meta"):
                iid = f[:-5]
            else:
                continue

            if iid not in valid_ids:
                try:
                    os.remove(os.path.join(cache_dir, f))
                except OSError:
                    pass
    except OSError:
        pass


def _strip_wrapping_quotes(text):
    text = text.strip()
    if len(text) >= 2 and text[0] == text[-1] and text[0] in ("'", '"'):
        return text[1:-1].strip()
    return text


def resolve_video_path(iid, preview_content):
    candidate = _strip_wrapping_quotes(preview_content)
    if not candidate.startswith(("file://", "/", "~/")):
        return None

    if candidate.endswith("…"):
        try:
            decoded = subprocess.run(
                ["cliphist", "decode", iid],
                capture_output=True,
                text=True,
                check=False,
            )
            lines = [ln.strip() for ln in decoded.stdout.splitlines() if ln.strip()]
            if len(lines) != 1:
                return None
            candidate = _strip_wrapping_quotes(lines[0])
        except OSError:
            return None

    if candidate.startswith("file://"):
        parsed = urllib.parse.urlparse(candidate)
        path = urllib.parse.unquote(parsed.path)
    elif candidate.startswith("~/"):
        path = os.path.expanduser(candidate)
    else:
        path = candidate

    if os.path.splitext(path)[1].lower() not in VIDEO_EXTENSIONS:
        return None
    if not os.path.isfile(path):
        return None
    return path


def format_duration(seconds_float):
    total_seconds = max(0, int(round(seconds_float)))
    hours, rem = divmod(total_seconds, 3600)
    minutes, seconds = divmod(rem, 60)
    if hours > 0:
        return f"{hours}:{minutes:02d}:{seconds:02d}"
    return f"{minutes}:{seconds:02d}"


def get_video_assets(iid, video_path, cache_dir):
    thumb_path = os.path.join(cache_dir, f"{iid}.png")
    meta_path = os.path.join(cache_dir, f"{iid}.meta")

    if not os.path.exists(thumb_path) or os.path.getsize(thumb_path) == 0:
        try:
            subprocess.run(
                [
                    "ffmpeg",
                    "-y",
                    "-v",
                    "error",
                    "-i",
                    video_path,
                    "-vframes",
                    "1",
                    "-vf",
                    "scale='min(480,iw)':-2",
                    thumb_path,
                ],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                check=False,
            )
        except OSError:
            return "", ""

    if not os.path.exists(thumb_path) or os.path.getsize(thumb_path) == 0:
        return "", ""

    duration_str = ""
    if os.path.exists(meta_path):
        try:
            with open(meta_path, "r", encoding="utf-8") as f:
                duration_str = f.read().strip()
        except OSError:
            duration_str = ""
    else:
        try:
            probe = subprocess.run(
                [
                    "ffprobe",
                    "-v",
                    "error",
                    "-show_entries",
                    "format=duration",
                    "-of",
                    "default=noprint_wrappers=1:nokey=1",
                    video_path,
                ],
                capture_output=True,
                text=True,
                check=False,
            )
            raw_dur = probe.stdout.strip()
            if raw_dur:
                duration_str = format_duration(float(raw_dur))
        except (OSError, ValueError):
            duration_str = ""

        try:
            with open(meta_path, "w", encoding="utf-8") as f:
                f.write(duration_str)
        except OSError:
            pass

    return thumb_path, duration_str


def get_cliphist():
    # Implement pagination arguments
    offset = int(sys.argv[1]) if len(sys.argv) > 1 else 0
    # Slightly smaller limit to make the initial UI pop open faster
    limit = int(sys.argv[2]) if len(sys.argv) > 2 else 12

    # Use dynamically provided cache dir from QML or fallback securely
    cache_dir = (
        sys.argv[3]
        if len(sys.argv) > 3
        else os.environ.get(
            "QS_CACHE_CLIPBOARD",
            os.path.expanduser("~/.cache/quickshell/clipboard"),
        )
    )
    os.makedirs(cache_dir, exist_ok=True)

    try:
        # Fetch the entire list quickly
        result = subprocess.run(["cliphist", "list"], capture_output=True, text=True, check=False)
        raw_lines = result.stdout.strip().split("\n")
        all_lines = [
            ln
            for ln in raw_lines
            if ln and "\tfile:///tmp/qs-clipboard-multi/" not in ln
        ]

        # Slice only the requested chunk
        lines = all_lines[offset : offset + limit]

        # Move cleanup to a background thread so it doesn't block UI
        if offset == 0:
            threading.Thread(target=cleanup_cache, args=(all_lines, cache_dir), daemon=True).start()

    except OSError:
        print("[]")
        return

    items = []
    for line in lines:
        if not line:
            continue
        parts = line.split("\t", 1)
        if len(parts) != 2:
            continue

        iid, content = parts[0], parts[1]
        item_type = "text"
        display_content = content.strip()
        video_path = ""
        file_name = ""
        duration_str = ""

        # Detect images in cliphist output
        if "[[ binary data" in content:
            item_type = "image"
            img_path = os.path.join(cache_dir, f"{iid}.png")

            # CACHING: Only decode the specific item if it doesn't already exist
            if not os.path.exists(img_path):
                with open(img_path, "wb") as f:
                    subprocess.run(["cliphist", "decode", iid], stdout=f, check=False)
            display_content = img_path
        else:
            resolved_video = resolve_video_path(iid, content)
            if resolved_video:
                thumb_path, dur = get_video_assets(iid, resolved_video, cache_dir)
                if thumb_path:
                    item_type = "video"
                    display_content = thumb_path
                    video_path = resolved_video
                    file_name = os.path.basename(resolved_video)
                    duration_str = dur

        items.append(
            {
                "id": iid,
                "content": display_content,
                "type": item_type,
                "videoPath": video_path,
                "fileName": file_name,
                "duration": duration_str,
            }
        )

    print(json.dumps(items))


if __name__ == "__main__":
    get_cliphist()
