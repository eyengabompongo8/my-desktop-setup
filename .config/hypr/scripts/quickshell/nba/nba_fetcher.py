#!/usr/bin/env python3
"""Fetch NBA scores, upcoming games, grouped player stats, images, and news for Quickshell."""

from __future__ import annotations

import concurrent.futures
import datetime as dt
import gzip
import json
import os
import re
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

ESPN_SCOREBOARD_URL = "https://site.api.espn.com/apis/site/v2/sports/basketball/nba/scoreboard"
ESPN_NEWS_URL = "https://site.api.espn.com/apis/site/v2/sports/basketball/nba/news?limit=8"
ESPN_NBA_LOGO_URL = "https://a.espncdn.com/i/teamlogos/leagues/500/nba.png"
REQUEST_TIMEOUT = 8
IMAGE_TIMEOUT = 6
USER_AGENT = "quickshell-nba-ticker/1.0"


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
    return game_dt.astimezone().strftime("%H:%M")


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

        games.append(
            {
                "id": str(event.get("id") or ""),
                "status": norm_status,
                "status_text": status_text,
                "start_iso": str(event.get("date") or ""),
                "start_local": start_local,
                "away": away,
                "home": home,
                "leaders": leaders,
            }
        )

    return games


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
        links = item.get("links") or {}
        web = links.get("web") if isinstance(links, dict) else {}
        url = str(web.get("href") or "") if isinstance(web, dict) else ""
        articles.append({"headline": headline, "url": url})
    return articles[:5]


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
            leader["headshot"] = uri_map.get(key, "")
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


def main() -> int:
    cache_dir = get_cache_dir()
    cache_path = cache_dir / "nba_data.json"
    img_dir = get_img_dir(cache_dir)

    now_local = dt.datetime.now().astimezone()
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

    tmp_path = cache_path.with_suffix(".json.tmp")
    try:
        tmp_path.write_text(json.dumps(payload), encoding="utf-8")
        os.replace(tmp_path, cache_path)
    except OSError:
        pass

    print(json.dumps(payload))
    return 0


if __name__ == "__main__":
    sys.exit(main())
