#!/usr/bin/env python3
"""Fetch NBA scores, upcoming games, grouped player stats, images, and news for Quickshell."""

from __future__ import annotations

import argparse
import concurrent.futures
import datetime as dt
import gzip
import json
import os
import re
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

ESPN_SCOREBOARD_URL = "https://site.api.espn.com/apis/site/v2/sports/basketball/nba/scoreboard"
ESPN_SUMMARY_URL = "https://site.api.espn.com/apis/site/v2/sports/basketball/nba/summary?event="
ESPN_NEWS_URL = "https://site.api.espn.com/apis/site/v2/sports/basketball/nba/news?limit=12"
ESPN_NBA_LOGO_URL = "https://a.espncdn.com/i/teamlogos/leagues/500/nba.png"
REQUEST_TIMEOUT = 8
IMAGE_TIMEOUT = 6
USER_AGENT = "quickshell-nba-ticker/1.0"
DISPLAY_TZ_NAME = os.environ.get("QS_NBA_TZ", "Europe/Madrid")


def get_display_tz() -> dt.tzinfo | None:
    try:
        return ZoneInfo(DISPLAY_TZ_NAME)
    except ZoneInfoNotFoundError:
        return None


DISPLAY_TZ = get_display_tz()


def get_cache_dir() -> Path:
    env_dir = os.environ.get("QS_CACHE_NBA")
    cache_dir = Path(env_dir) if env_dir else (Path.home() / ".cache" / "quickshell" / "nba")
    cache_dir.mkdir(parents=True, exist_ok=True)
    return cache_dir


def get_img_dir(cache_dir: Path) -> Path:
    img_dir = cache_dir / "img"
    img_dir.mkdir(parents=True, exist_ok=True)
    return img_dir


def fetch_json(url: str) -> dict[str, Any] | None:
    req = urllib.request.Request(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept": "application/json",
            "Accept-Encoding": "gzip",
        },
    )
    try:
        with urllib.request.urlopen(req, timeout=REQUEST_TIMEOUT) as resp:
            raw = resp.read()
            if resp.headers.get("Content-Encoding", "").lower() == "gzip":
                raw = gzip.decompress(raw)
            data = json.loads(raw.decode("utf-8"))
            return data if isinstance(data, dict) else None
    except (
        urllib.error.URLError,
        urllib.error.HTTPError,
        TimeoutError,
        OSError,
        gzip.BadGzipFile,
        UnicodeDecodeError,
        json.JSONDecodeError,
    ):
        return None


def download_image(url: str, dest: Path) -> str:
    """Download image to local cache if not already present; return file:// URI or empty string."""
    if not url:
        return ""
    if dest.exists() and dest.stat().st_size > 100:
        return dest.as_uri()
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(req, timeout=IMAGE_TIMEOUT) as resp:
            data = resp.read()
        if len(data) > 100:
            tmp = dest.with_suffix(".tmp")
            tmp.write_bytes(data)
            os.replace(tmp, dest)
            return dest.as_uri()
    except (urllib.error.URLError, urllib.error.HTTPError, TimeoutError, OSError):
        pass
    return ""


def make_circular_headshot(src: Path, dest: Path, size: int = 64) -> str:
    """Pre-clip a player headshot into a smooth circular RGBA PNG."""
    if dest.exists() and dest.stat().st_size > 100:
        return dest.as_uri()
    if not src.exists() or src.stat().st_size <= 100:
        return ""
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        return src.as_uri()

    try:
        with Image.open(src) as raw:
            im = raw.convert("RGBA")
            w, h = im.size
            if w <= 0 or h <= 0:
                return src.as_uri()
            side = min(w, h)
            left = (w - side) // 2
            im = im.crop((left, 0, left + side, side))
            im = im.resize((size, size), Image.Resampling.LANCZOS)

            mask_hi = Image.new("L", (size * 4, size * 4), 0)
            draw = ImageDraw.Draw(mask_hi)
            draw.ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
            mask = mask_hi.resize((size, size), Image.Resampling.LANCZOS)

            alpha = im.getchannel("A")
            from PIL import ImageChops
            im.putalpha(ImageChops.multiply(alpha, mask))

            tmp = dest.with_suffix(".tmp")
            im.save(tmp, format="PNG")
            os.replace(tmp, dest)
            return dest.as_uri()
    except OSError:
        return src.as_uri()


def sanitize_key(text: str) -> str:
    return re.sub(r"[^a-zA-Z0-9_-]", "", text.lower()) or "unknown"


def parse_iso_utc(iso_str: str) -> dt.datetime | None:
    if not iso_str:
        return None
    try:
        return dt.datetime.fromisoformat(iso_str.replace("Z", "+00:00"))
    except ValueError:
        return None


def format_local_time(game_dt: dt.datetime | None) -> str:
    if game_dt is None:
        return "TBD"
    return game_dt.astimezone(DISPLAY_TZ).strftime("%H:%M")


def extract_team_info(competitor: dict[str, Any]) -> dict[str, Any]:
    team = competitor.get("team") or {}
    records = competitor.get("records") or []
    record_str = records[0].get("summary", "") if records and isinstance(records[0], dict) else ""
    score_raw = competitor.get("score", "0")
    try:
        score_val = int(score_raw)
    except (TypeError, ValueError):
        score_val = 0
    return {
        "abbr": str(team.get("abbreviation") or team.get("shortDisplayName") or "???"),
        "name": str(team.get("shortDisplayName") or team.get("displayName") or ""),
        "score": score_val,
        "record": str(record_str),
        "winner": bool(competitor.get("winner", False)),
        "logo_url": str(team.get("logo") or ""),
        "logo": "",
    }


def extract_team_top_leader(competitor: dict[str, Any]) -> dict[str, Any] | None:
    """Extract the top standout player stat line for a single team competitor."""
    team = competitor.get("team") or {}
    team_abbr = str(team.get("abbreviation") or "")
    players: dict[str, dict[str, Any]] = {}

    for cat in competitor.get("leaders") or []:
        if not isinstance(cat, dict):
            continue
        cat_name = str(cat.get("name") or "").lower()
        if cat_name not in {"points", "rebounds", "assists", "rating"}:
            continue
        leaders = cat.get("leaders") or []
        if not leaders or not isinstance(leaders[0], dict):
            continue
        top = leaders[0]
        athlete = top.get("athlete") or {}
        name = str(athlete.get("shortName") or athlete.get("displayName") or "")
        if not name:
            continue
        athlete_id = str(athlete.get("id") or sanitize_key(name))
        entry = players.setdefault(
            athlete_id,
            {
                "id": athlete_id,
                "name": name,
                "team": team_abbr,
                "headshot_url": str(athlete.get("headshot") or ""),
                "headshot": "",
                "pts": 0,
                "reb": 0,
                "ast": 0,
                "summary": "",
            },
        )
        if not entry["headshot_url"] and athlete.get("headshot"):
            entry["headshot_url"] = str(athlete.get("headshot"))

        display_val = str(top.get("displayValue") or "")
        if cat_name == "rating":
            entry["summary"] = display_val
        else:
            try:
                num = int(float(top.get("value", 0)))
            except (TypeError, ValueError):
                num = 0
            if cat_name == "points":
                entry["pts"] = num
            elif cat_name == "rebounds":
                entry["reb"] = num
            elif cat_name == "assists":
                entry["ast"] = num

    candidates: list[dict[str, Any]] = []
    for entry in players.values():
        if entry["pts"] == 0 and not entry["summary"]:
            continue
        if entry["summary"]:
            # Compact ESPN summary like "27 PTS, 6 REB, 6 AST, 3 BLK" -> "27p 6r 6a 3b" or clean short form
            stats_str = entry["summary"]
        else:
            parts = []
            if entry["pts"] > 0:
                parts.append(f"{entry['pts']} PTS")
            if entry["reb"] > 0:
                parts.append(f"{entry['reb']} REB")
            if entry["ast"] > 0:
                parts.append(f"{entry['ast']} AST")
            stats_str = ", ".join(parts)
        entry["stats"] = stats_str
        candidates.append(entry)

    if not candidates:
        return None
    candidates.sort(key=lambda item: (item["pts"], item["reb"] + item["ast"]), reverse=True)
    return candidates[0]


def parse_events(data: dict[str, Any] | None) -> list[dict[str, Any]]:
    if not data:
        return []

    games: list[dict[str, Any]] = []
    for event in data.get("events") or []:
        if not isinstance(event, dict):
            continue
        competitions = event.get("competitions") or []
        if not competitions or not isinstance(competitions[0], dict):
            continue
        comp = competitions[0]
        competitors = comp.get("competitors") or []
        if len(competitors) < 2:
            continue

        away_comp = next((c for c in competitors if c.get("homeAway") == "away"), competitors[1])
        home_comp = next((c for c in competitors if c.get("homeAway") == "home"), competitors[0])

        away = extract_team_info(away_comp)
        home = extract_team_info(home_comp)

        status_obj = comp.get("status") or event.get("status") or {}
        status_type = status_obj.get("type") or {}
        state = str(status_type.get("state") or "pre")
        short_detail = str(status_type.get("shortDetail") or "")

        game_dt = parse_iso_utc(str(event.get("date") or ""))
        start_local = format_local_time(game_dt)

        if state == "in":
            norm_status = "live"
            status_text = short_detail or "LIVE"
        elif state == "post":
            norm_status = "final"
            status_text = short_detail or "FINAL"
        else:
            norm_status = "upcoming"
            status_text = start_local

        leaders: list[dict[str, Any]] = []
        if norm_status in {"live", "final"}:
            away_leader = extract_team_top_leader(away_comp)
            home_leader = extract_team_top_leader(home_comp)
            if away_leader:
                leaders.append(away_leader)
            if home_leader:
                leaders.append(home_leader)
            # Put higher scorer first
            leaders.sort(key=lambda p: (p["pts"], p["reb"] + p["ast"]), reverse=True)

        event_id = str(event.get("id") or "")
        espn_url = f"https://www.espn.com/nba/game/_/gameId/{event_id}" if event_id else ""
        for link in event.get("links") or []:
            if isinstance(link, dict) and link.get("href"):
                espn_url = str(link["href"])
                break

        games.append(
            {
                "id": event_id,
                "status": norm_status,
                "status_text": status_text,
                "start_iso": str(event.get("date") or ""),
                "start_local": start_local,
                "espn_url": espn_url,
                "away": away,
                "home": home,
                "leaders": leaders,
            }
        )

    return games


def format_news_time(iso_str: str) -> str:
    pub_dt = parse_iso_utc(iso_str)
    if pub_dt is None:
        return ""
    local_dt = pub_dt.astimezone(DISPLAY_TZ)
    now_local = dt.datetime.now(DISPLAY_TZ)
    diff_min = int((now_local - local_dt).total_seconds() // 60)
    if 0 <= diff_min < 60:
        return f"{max(1, diff_min)}m ago"
    if 60 <= diff_min < 1440:
        return f"{diff_min // 60}h ago"
    return local_dt.strftime("%b %d")


def parse_news(data: dict[str, Any] | None) -> list[dict[str, str]]:
    if not data:
        return []
    articles: list[dict[str, str]] = []
    for item in data.get("articles") or []:
        if not isinstance(item, dict):
            continue
        headline = str(item.get("headline") or "").strip()
        if not headline:
            continue
        description = str(item.get("description") or "").strip()
        published = format_news_time(str(item.get("published") or ""))
        links = item.get("links") or {}
        web = links.get("web") if isinstance(links, dict) else {}
        url = str(web.get("href") or "") if isinstance(web, dict) else ""
        articles.append(
            {
                "headline": headline,
                "description": description,
                "published": published,
                "url": url,
            }
        )
    return articles[:10]


def hydrate_images(games: list[dict[str, Any]], img_dir: Path) -> None:
    """Download and cache all referenced team logos and player headshots in parallel."""
    jobs: dict[str, tuple[str, Path]] = {}

    for g in games:
        for side in ("away", "home"):
            team = g[side]
            url = team.get("logo_url", "")
            if url:
                key = f"team_{sanitize_key(team['abbr'])}"
                jobs[key] = (url, img_dir / f"{key}.png")
        for leader in g.get("leaders") or []:
            url = leader.get("headshot_url", "")
            if url:
                key = f"player_{sanitize_key(leader['id'])}"
                jobs[key] = (url, img_dir / f"{key}.png")

    uri_map: dict[str, str] = {}
    if jobs:
        with concurrent.futures.ThreadPoolExecutor(max_workers=8) as pool:
            future_to_key = {
                pool.submit(download_image, url, dest): key for key, (url, dest) in jobs.items()
            }
            for fut in concurrent.futures.as_completed(future_to_key):
                key = future_to_key[fut]
                uri_map[key] = fut.result()

    for g in games:
        for side in ("away", "home"):
            team = g[side]
            key = f"team_{sanitize_key(team['abbr'])}"
            team["logo"] = uri_map.get(key, "")
            team.pop("logo_url", None)
        for leader in g.get("leaders") or []:
            key = f"player_{sanitize_key(leader['id'])}"
            raw_uri = uri_map.get(key, "")
            if raw_uri:
                raw_path = img_dir / f"{key}.png"
                circle_path = img_dir / f"{key}_circle.png"
                leader["headshot"] = make_circular_headshot(raw_path, circle_path)
            else:
                leader["headshot"] = ""
            leader.pop("headshot_url", None)


def build_ticker_items(
    games: list[dict[str, Any]],
    news: list[dict[str, str]],
) -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []

    live_games = [g for g in games if g["status"] == "live"]
    final_games = [g for g in games if g["status"] == "final"]
    upcoming_games = [g for g in games if g["status"] == "upcoming"]

    for g in live_games:
        items.append(
            {
                "type": "game",
                "status": "live",
                "badge": "LIVE",
                "accent": "red",
                "status_text": g["status_text"],
                "away": g["away"],
                "home": g["home"],
                "leaders": g["leaders"],
            }
        )

    for g in final_games[:8]:
        items.append(
            {
                "type": "game",
                "status": "final",
                "badge": "FINAL",
                "accent": "green",
                "status_text": g["status_text"],
                "away": g["away"],
                "home": g["home"],
                "leaders": g["leaders"],
            }
        )

    for g in upcoming_games[:8]:
        items.append(
            {
                "type": "upcoming",
                "badge": g["start_local"],
                "accent": "blue",
                "away": g["away"],
                "home": g["home"],
            }
        )

    for n in news[:5]:
        items.append(
            {
                "type": "news",
                "badge": "NEWS",
                "accent": "peach",
                "text": n["headline"],
            }
        )

    return items


def compute_poll_interval(games: list[dict[str, Any]]) -> int:
    if any(g["status"] == "live" for g in games):
        return 60
    now_utc = dt.datetime.now(dt.timezone.utc)
    idle_sec = 1800
    best_sec = idle_sec
    for g in games:
        if g["status"] == "upcoming":
            tip = parse_iso_utc(g["start_iso"])
            if tip is not None:
                delta_sec = (tip - now_utc).total_seconds()
                if -900 <= delta_sec <= 300:
                    return 180
                if 300 < delta_sec < best_sec:
                    best_sec = max(180, int(delta_sec))
    return best_sec


def write_json_atomic(path: Path, data: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp_path = path.with_suffix(".json.tmp")
    try:
        tmp_path.write_text(json.dumps(data), encoding="utf-8")
        os.replace(tmp_path, path)
    except OSError:
        pass


def fetch_date_games(
    date_str: str,
    cache_dir: Path,
    img_dir: Path,
    force: bool = False,
) -> dict[str, Any]:
    if not re.fullmatch(r"\d{8}", date_str):
        return {"date": date_str, "cached": False, "games": [], "error": "Invalid date"}

    dates_dir = cache_dir / "dates"
    dates_dir.mkdir(parents=True, exist_ok=True)
    cache_file = dates_dir / f"{date_str}.json"

    today_str = dt.datetime.now(DISPLAY_TZ).strftime("%Y%m%d")

    if not force and cache_file.exists():
        try:
            age_sec = time.time() - cache_file.stat().st_mtime
            cached = json.loads(cache_file.read_text(encoding="utf-8"))
            cached_games = cached.get("games") or []
            all_final = all(g.get("status") == "final" for g in cached_games)
            use_cache = False
            if date_str < today_str and all_final:
                # Past dates with finalized games never change — cache permanently
                use_cache = True
            elif date_str == today_str and age_sec < 60:
                use_cache = True
            elif date_str > today_str and age_sec < 21600:
                use_cache = True
            if use_cache:
                cached["cached"] = True
                return cached
        except (OSError, json.JSONDecodeError):
            pass

    raw = fetch_json(f"{ESPN_SCOREBOARD_URL}?dates={date_str}")
    if raw is None:
        if cache_file.exists():
            try:
                cached = json.loads(cache_file.read_text(encoding="utf-8"))
                cached["cached"] = True
                cached["stale"] = True
                return cached
            except (OSError, json.JSONDecodeError):
                pass
        return {"date": date_str, "cached": False, "stale": True, "games": []}

    games = parse_events(raw)
    hydrate_images(games, img_dir)
    payload = {
        "date": date_str,
        "cached": False,
        "stale": False,
        "games": games,
    }
    write_json_atomic(cache_file, payload)
    return payload


def parse_boxscore_payload(event_id: str, data: dict[str, Any], img_dir: Path) -> dict[str, Any]:
    header = data.get("header") or {}
    comps = header.get("competitions") or []
    comp = comps[0] if comps and isinstance(comps[0], dict) else {}
    status_obj = comp.get("status") or {}
    status_type = status_obj.get("type") or {}
    state = str(status_type.get("state") or "post")
    short_detail = str(status_type.get("shortDetail") or "")

    if state == "in":
        norm_status = "live"
        status_text = short_detail or "LIVE"
    elif state == "post":
        norm_status = "final"
        status_text = short_detail or "FINAL"
    else:
        norm_status = "upcoming"
        game_dt = parse_iso_utc(str(comp.get("date") or ""))
        status_text = format_local_time(game_dt) if game_dt else (short_detail or "UPCOMING")

    comp_meta: dict[str, dict[str, Any]] = {}
    for c in comp.get("competitors") or []:
        if not isinstance(c, dict):
            continue
        t = c.get("team") or {}
        abbr = str(t.get("abbreviation") or "")
        records = c.get("record") or c.get("records") or []
        rec_str = ""
        if isinstance(records, list) and records and isinstance(records[0], dict):
            rec_str = str(records[0].get("displayValue") or records[0].get("summary") or "")
        logos = t.get("logos") or []
        logo_url = str(logos[0].get("href") or "") if logos and isinstance(logos[0], dict) else ""
        try:
            score_val = int(c.get("score") or 0)
        except (TypeError, ValueError):
            score_val = 0
        comp_meta[abbr] = {
            "homeAway": str(c.get("homeAway") or ""),
            "name": str(t.get("shortDisplayName") or t.get("displayName") or abbr),
            "score": score_val,
            "record": rec_str,
            "logo_url": logo_url,
        }

    box = data.get("boxscore") or {}
    teams_out: list[dict[str, Any]] = []
    img_jobs: dict[str, tuple[str, Path]] = {}

    for team_block in box.get("players") or []:
        if not isinstance(team_block, dict):
            continue
        team_obj = team_block.get("team") or {}
        abbr = str(team_obj.get("abbreviation") or "???")
        meta = comp_meta.get(abbr, {})
        logo_url = str(team_obj.get("logo") or meta.get("logo_url") or "")
        if logo_url:
            tkey = f"team_{sanitize_key(abbr)}"
            img_jobs[tkey] = (logo_url, img_dir / f"{tkey}.png")

        stat_groups = team_block.get("statistics") or []
        group = stat_groups[0] if stat_groups and isinstance(stat_groups[0], dict) else {}
        labels = [str(lbl).upper() for lbl in (group.get("labels") or [])]
        lbl_idx = {lbl: idx for idx, lbl in enumerate(labels)}

        def stat_val(arr: list[Any], key: str, idx_map: dict[str, int] = lbl_idx) -> str:
            idx = idx_map.get(key)
            if idx is None or idx >= len(arr):
                return "-"
            return str(arr[idx])

        players_out: list[dict[str, Any]] = []
        for row in group.get("athletes") or []:
            if not isinstance(row, dict):
                continue
            athlete = row.get("athlete") or {}
            name = str(athlete.get("shortName") or athlete.get("displayName") or "")
            if not name:
                continue
            pid = str(athlete.get("id") or sanitize_key(name))
            pos_obj = athlete.get("position") or {}
            pos = str(pos_obj.get("abbreviation") or "")
            headshot_obj = athlete.get("headshot")
            headshot_url = ""
            if isinstance(headshot_obj, dict):
                headshot_url = str(headshot_obj.get("href") or "")
            elif isinstance(headshot_obj, str):
                headshot_url = headshot_obj
            if headshot_url:
                pkey = f"player_{sanitize_key(pid)}"
                img_jobs[pkey] = (headshot_url, img_dir / f"{pkey}.png")

            dnp = bool(row.get("didNotPlay", False))
            stats = row.get("stats") or []
            if not stats:
                dnp = True

            players_out.append(
                {
                    "id": pid,
                    "name": name,
                    "pos": pos,
                    "starter": bool(row.get("starter", False)),
                    "dnp": dnp,
                    "reason": str(row.get("reason") or ""),
                    "headshot": "",
                    "min": stat_val(stats, "MIN"),
                    "pts": stat_val(stats, "PTS"),
                    "reb": stat_val(stats, "REB"),
                    "ast": stat_val(stats, "AST"),
                    "stl": stat_val(stats, "STL"),
                    "blk": stat_val(stats, "BLK"),
                    "fg": stat_val(stats, "FG"),
                    "tp": stat_val(stats, "3PT"),
                    "ft": stat_val(stats, "FT"),
                    "to": stat_val(stats, "TO"),
                    "pm": stat_val(stats, "+/-"),
                }
            )

        teams_out.append(
            {
                "abbr": abbr,
                "name": str(meta.get("name") or team_obj.get("shortDisplayName") or abbr),
                "homeAway": str(meta.get("homeAway") or ""),
                "score": int(meta.get("score") or 0),
                "record": str(meta.get("record") or ""),
                "logo": "",
                "players": players_out,
            }
        )

    # Order away first, home second
    teams_out.sort(key=lambda t: 0 if t["homeAway"] == "away" else 1)

    uri_map: dict[str, str] = {}
    if img_jobs:
        with concurrent.futures.ThreadPoolExecutor(max_workers=10) as pool:
            fmap = {
                pool.submit(download_image, url, dest): key
                for key, (url, dest) in img_jobs.items()
            }
            for fut in concurrent.futures.as_completed(fmap):
                uri_map[fmap[fut]] = fut.result()

    for team_entry in teams_out:
        tkey = f"team_{sanitize_key(team_entry['abbr'])}"
        team_entry["logo"] = uri_map.get(tkey, "")
        for p in team_entry["players"]:
            pkey = f"player_{sanitize_key(p['id'])}"
            p["headshot"] = uri_map.get(pkey, "")

    return {
        "event_id": event_id,
        "status": norm_status,
        "status_text": status_text,
        "espn_url": f"https://www.espn.com/nba/boxscore/_/gameId/{event_id}",
        "cached": False,
        "teams": teams_out,
    }


def fetch_boxscore(
    event_id: str,
    cache_dir: Path,
    img_dir: Path,
    force: bool = False,
) -> dict[str, Any]:
    if not re.fullmatch(r"\d+", event_id):
        return {"event_id": event_id, "cached": False, "teams": [], "error": "Invalid event ID"}

    box_dir = cache_dir / "boxscores"
    box_dir.mkdir(parents=True, exist_ok=True)
    cache_file = box_dir / f"{event_id}.json"

    if not force and cache_file.exists():
        try:
            age_sec = time.time() - cache_file.stat().st_mtime
            cached = json.loads(cache_file.read_text(encoding="utf-8"))
            if cached.get("status") == "final" or age_sec < 45:
                cached["cached"] = True
                return cached
        except (OSError, json.JSONDecodeError):
            pass

    raw = fetch_json(f"{ESPN_SUMMARY_URL}{event_id}")
    if raw is None:
        if cache_file.exists():
            try:
                cached = json.loads(cache_file.read_text(encoding="utf-8"))
                cached["cached"] = True
                cached["stale"] = True
                return cached
            except (OSError, json.JSONDecodeError):
                pass
        return {"event_id": event_id, "cached": False, "stale": True, "teams": []}

    payload = parse_boxscore_payload(event_id, raw, img_dir)
    write_json_atomic(cache_file, payload)
    return payload


def main() -> int:
    parser = argparse.ArgumentParser(description="Fetch NBA data for Quickshell.")
    parser.add_argument("--date", default="", help="Fetch games for a specific date (YYYYMMDD)")
    parser.add_argument("--boxscore", default="", help="Fetch full boxscore for an ESPN event ID")
    parser.add_argument("--force", action="store_true", help="Bypass disk cache")
    args = parser.parse_args()

    cache_dir = get_cache_dir()
    img_dir = get_img_dir(cache_dir)

    if args.boxscore:
        result = fetch_boxscore(args.boxscore.strip(), cache_dir, img_dir, force=args.force)
        print(json.dumps(result))
        return 0

    if args.date:
        result = fetch_date_games(args.date.strip(), cache_dir, img_dir, force=args.force)
        print(json.dumps(result))
        return 0

    cache_path = cache_dir / "nba_data.json"

    now_local = dt.datetime.now(DISPLAY_TZ)
    yesterday_str = (now_local - dt.timedelta(days=1)).strftime("%Y%m%d")
    yesterday_url = f"{ESPN_SCOREBOARD_URL}?dates={yesterday_str}"

    with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
        fut_today = pool.submit(fetch_json, ESPN_SCOREBOARD_URL)
        fut_yesterday = pool.submit(fetch_json, yesterday_url)
        fut_news = pool.submit(fetch_json, ESPN_NEWS_URL)

        today_raw = fut_today.result()
        yesterday_raw = fut_yesterday.result()
        news_raw = fut_news.result()

    if today_raw is None and yesterday_raw is None and news_raw is None:
        if cache_path.exists():
            try:
                cached = json.loads(cache_path.read_text(encoding="utf-8"))
                cached["stale"] = True
                print(json.dumps(cached))
                return 0
            except (OSError, json.JSONDecodeError):
                pass
        fallback = {
            "updated_at": now_local.isoformat(timespec="seconds"),
            "stale": True,
            "has_live_games": False,
            "suggested_poll_sec": 120,
            "games": [],
            "news": [],
            "ticker_items": [
                {
                    "type": "news",
                    "badge": "NBA",
                    "text": "Unable to reach NBA feed — retrying soon",
                    "accent": "yellow",
                }
            ],
        }
        print(json.dumps(fallback))
        return 0

    today_games = parse_events(today_raw)
    yest_games = parse_events(yesterday_raw)
    news = parse_news(news_raw)

    if not any(g["status"] == "upcoming" for g in today_games):
        tomorrow_str = (now_local + dt.timedelta(days=1)).strftime("%Y%m%d")
        tomorrow_raw = fetch_json(f"{ESPN_SCOREBOARD_URL}?dates={tomorrow_str}")
        for g in parse_events(tomorrow_raw):
            if g["status"] == "upcoming":
                today_games.append(g)

    seen_ids: set[str] = set()
    all_games: list[dict[str, Any]] = []
    for g in today_games:
        seen_ids.add(g["id"])
        all_games.append(g)

    has_today_completed_or_live = any(g["status"] in {"live", "final"} for g in today_games)
    if not has_today_completed_or_live:
        for g in yest_games:
            if g["id"] not in seen_ids and g["status"] == "final":
                seen_ids.add(g["id"])
                all_games.append(g)

    hydrate_images(all_games, img_dir)
    league_logo = download_image(ESPN_NBA_LOGO_URL, img_dir / "nba_league.png")
    ticker_items = build_ticker_items(all_games, news)

    if not ticker_items:
        ticker_items = [
            {
                "type": "news",
                "badge": "NBA",
                "text": "No NBA games scheduled right now",
                "accent": "blue",
            }
        ]

    payload = {
        "updated_at": now_local.isoformat(timespec="seconds"),
        "stale": False,
        "has_live_games": any(g["status"] == "live" for g in all_games),
        "league_logo": league_logo,
        "suggested_poll_sec": compute_poll_interval(all_games),
        "games": all_games,
        "news": news,
        "ticker_items": ticker_items,
    }

    write_json_atomic(cache_path, payload)

    print(json.dumps(payload))
    return 0


if __name__ == "__main__":
    sys.exit(main())
