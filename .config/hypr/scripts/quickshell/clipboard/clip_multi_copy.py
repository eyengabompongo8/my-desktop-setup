#!/usr/bin/env python3
"""Copy multiple cliphist items at once via multi-MIME file clipboard, joined text, or stitched PNG."""

import argparse
import io
import json
import os
import pathlib
import shutil
import signal
import subprocess
import sys
import time

STAGE_ROOT = pathlib.Path("/tmp/qs-clipboard-multi")
OWNER_PID_FILE = STAGE_ROOT / "owner.pid"
MAX_BATCHES = 3


def detect_image_ext(data: bytes) -> str:
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"
    if data.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    if data.startswith(b"GIF87a") or data.startswith(b"GIF89a"):
        return ".gif"
    if len(data) >= 12 and data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return ".webp"
    if data.startswith(b"BM"):
        return ".bmp"
    return ".png"


def decode_clip(clip_id: str) -> bytes:
    res = subprocess.run(
        ["cliphist", "decode", str(clip_id)],
        capture_output=True,
        check=False,
    )
    return res.stdout if res.returncode == 0 else b""


def stop_previous_owner() -> None:
    if not OWNER_PID_FILE.exists():
        return
    try:
        old_pid = int(OWNER_PID_FILE.read_text(encoding="utf-8").strip())
        if old_pid != os.getpid():
            os.kill(old_pid, signal.SIGTERM)
    except (OSError, ValueError):
        pass
    try:
        OWNER_PID_FILE.unlink(missing_ok=True)
    except OSError:
        pass


def prune_old_batches() -> None:
    if not STAGE_ROOT.exists():
        return
    try:
        batches = sorted(
            (p for p in STAGE_ROOT.iterdir() if p.is_dir()),
            key=lambda p: p.stat().st_mtime,
            reverse=True,
        )
        for old_dir in batches[MAX_BATCHES:]:
            shutil.rmtree(old_dir, ignore_errors=True)
    except OSError:
        pass


def serve_uris_qt(paths: list[str]) -> int:
    """Serve text/uri-list + x-special/gnome-copied-files via Qt until clipboard changes."""
    from PyQt6.QtCore import QByteArray, QMimeData, QTimer, QUrl
    from PyQt6.QtGui import QClipboard, QGuiApplication

    STAGE_ROOT.mkdir(parents=True, exist_ok=True)
    OWNER_PID_FILE.write_text(str(os.getpid()), encoding="utf-8")

    app = QGuiApplication([sys.argv[0]])
    clipboard = app.clipboard()

    uris = [pathlib.Path(p).resolve().as_uri() for p in paths]
    mime = QMimeData()
    mime.setUrls([QUrl.fromLocalFile(str(pathlib.Path(p).resolve())) for p in paths])
    gnome_payload = ("copy\n" + "\n".join(uris)).encode("utf-8")
    mime.setData("x-special/gnome-copied-files", QByteArray(gnome_payload))
    mime.setData("application/x-kde-cutselection", QByteArray(b"0"))

    armed = False

    def on_changed(mode):
        if armed and mode == QClipboard.Mode.Clipboard:
            app.quit()

    clipboard.changed.connect(on_changed)
    clipboard.setMimeData(mime, QClipboard.Mode.Clipboard)

    def arm():
        nonlocal armed
        armed = True

    QTimer.singleShot(300, arm)
    signal.signal(signal.SIGTERM, lambda *_: app.quit())
    signal.signal(signal.SIGINT, lambda *_: app.quit())
    return app.exec()


def copy_as_text(items: list[dict]) -> int:
    stop_previous_owner()
    chunks: list[str] = []
    for item in items:
        raw = decode_clip(item["id"])
        text = raw.decode("utf-8", errors="replace").strip("\r\n")
        if text:
            chunks.append(text)
    if not chunks:
        return 1
    payload = "\n\n".join(chunks).encode("utf-8")
    subprocess.run(["wl-copy"], input=payload, check=False)
    return 0


def copy_as_files(items: list[dict]) -> int:
    stop_previous_owner()
    STAGE_ROOT.mkdir(parents=True, exist_ok=True)
    batch_dir = STAGE_ROOT / f"{int(time.time() * 1000)}-{os.getpid()}"
    batch_dir.mkdir(parents=True, exist_ok=True)

    paths: list[str] = []
    for idx, item in enumerate(items, start=1):
        itype = item.get("type", "text")
        cid = str(item.get("id", idx))

        if itype == "video":
            vpath = item.get("videoPath", "")
            if vpath and os.path.isfile(vpath):
                paths.append(str(pathlib.Path(vpath).resolve()))
            continue

        raw = decode_clip(cid)
        if not raw:
            continue

        if itype == "image":
            ext = detect_image_ext(raw)
            dest = batch_dir / f"clip-{idx:02d}-{cid}{ext}"
            dest.write_bytes(raw)
            paths.append(str(dest.resolve()))
        else:
            dest = batch_dir / f"clip-{idx:02d}-{cid}.txt"
            dest.write_bytes(raw)
            paths.append(str(dest.resolve()))

    prune_old_batches()

    if not paths:
        return 1

    # Spawn detached Qt clipboard owner so browsers/Electron/GTK see both
    # text/uri-list and x-special/gnome-copied-files without text/plain pollution.
    try:
        subprocess.Popen(
            [sys.executable, str(pathlib.Path(__file__).resolve()), "--serve-uris", json.dumps(paths)],
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
        return 0
    except OSError:
        uris = [pathlib.Path(p).resolve().as_uri() for p in paths]
        payload = ("\r\n".join(uris) + "\r\n").encode("utf-8")
        subprocess.run(["wl-copy", "-t", "text/uri-list"], input=payload, check=False)
        return 0


def copy_stitched(items: list[dict]) -> int:
    stop_previous_owner()
    from PIL import Image

    images = []
    for item in items:
        if item.get("type") != "image":
            continue
        raw = decode_clip(item["id"])
        if not raw:
            continue
        try:
            img = Image.open(io.BytesIO(raw)).convert("RGBA")
            images.append(img)
        except OSError:
            continue

    if not images:
        return 1

    gap = 8
    max_w = max(img.width for img in images)
    total_h = sum(img.height for img in images) + gap * (len(images) - 1)
    canvas = Image.new("RGBA", (max_w, total_h), (0, 0, 0, 0))

    y = 0
    for img in images:
        x = (max_w - img.width) // 2
        canvas.paste(img, (x, y), img)
        y += img.height + gap

    buf = io.BytesIO()
    canvas.save(buf, format="PNG")
    subprocess.run(["wl-copy", "-t", "image/png"], input=buf.getvalue(), check=False)
    return 0


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--mode", choices=("auto", "files", "text", "stitch"), default="auto")
    parser.add_argument("--serve-uris", dest="serve_uris", default="")
    parser.add_argument("items_json", nargs="?", default="")
    args = parser.parse_args()

    if args.serve_uris:
        try:
            paths = json.loads(args.serve_uris)
        except json.JSONDecodeError:
            return 1
        if isinstance(paths, list) and paths:
            return serve_uris_qt(paths)
        return 1

    try:
        items = json.loads(args.items_json)
    except json.JSONDecodeError:
        return 1

    if not isinstance(items, list) or not items:
        return 1

    if args.mode == "stitch":
        return copy_stitched(items)
    if args.mode == "text":
        return copy_as_text(items)
    if args.mode == "files":
        return copy_as_files(items)

    if all(item.get("type") == "text" for item in items):
        return copy_as_text(items)
    return copy_as_files(items)


if __name__ == "__main__":
    sys.exit(main())
