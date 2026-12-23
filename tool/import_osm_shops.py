"""Imports real jewellery shops across major Pakistani cities from OpenStreetMap
(Overpass API, free / no API key required) into PocketBase `pb_data/data.db`.

Usage:
    python3 tool/import_osm_shops.py            # fetch + save JSON + insert into pb_data/data.db
    python3 tool/import_osm_shops.py --dry-run  # fetch + print summary without modifying DB
    python3 tool/import_osm_shops.py --from-json tool/pakistan_shops_seed.json
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import math
import random
import re
import sqlite3
import string
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DB_PATH = ROOT / "pb_data" / "data.db"
SEED_JSON = ROOT / "tool" / "pakistan_shops_seed.json"

OVERPASS_ENDPOINTS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
    "https://lz4.overpass-api.de/api/interpreter",
]

# Bounding boxes: (south, west, north, east)
CITY_BBOXES: dict[str, tuple[float, float, float, float]] = {
    "Lahore": (31.35, 74.15, 31.65, 74.50),
    "Karachi": (24.75, 66.85, 25.10, 67.25),
    "Islamabad": (33.58, 72.90, 33.78, 73.20),
    "Rawalpindi": (33.50, 72.95, 33.68, 73.15),
    "Faisalabad": (31.32, 72.98, 31.50, 73.20),
    "Multan": (30.10, 71.36, 30.28, 71.58),
    "Peshawar": (33.92, 71.44, 34.08, 71.66),
    "Quetta": (30.10, 66.92, 30.28, 67.10),
    "Hyderabad": (25.32, 68.28, 25.45, 68.42),
    "Gujranwala": (32.08, 74.10, 32.24, 74.26),
    "Sialkot": (32.42, 74.46, 32.56, 74.60),
}


def make_pb_id() -> str:
    alphabet = string.ascii_lowercase + string.digits
    return "".join(random.choice(alphabet) for _ in range(15))


def normalize_name(name: str) -> str:
    return re.sub(r"[^a-z0-9]+", " ", name.lower()).strip()


def haversine_m(lat1: float, lon1: float, lat2: float, lon2: float) -> float:
    r = 6371000.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dphi = math.radians(lat2 - lat1)
    dl = math.radians(lon2 - lon1)
    a = math.sin(dphi / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * r * math.asin(math.sqrt(a))


def format_address(tags: dict, city: str) -> str:
    parts = [
        tags.get("addr:housenumber", "").strip(),
        tags.get("addr:street", "").strip(),
        tags.get("addr:suburb", "").strip() or tags.get("addr:neighbourhood", "").strip(),
        tags.get("addr:district", "").strip(),
    ]
    clean = [p for p in parts if p]
    if not clean:
        full = tags.get("addr:full", "").strip()
        if full:
            return full[:240]
        return city
    joined = ", ".join(clean)
    if city.lower() not in joined.lower():
        joined = f"{joined}, {city}"
    return joined[:240]


def fetch_city_osm(city: str, bbox: tuple[float, float, float, float]) -> list[dict]:
    s, w, n, e = bbox
    query = (
        f"[out:json][timeout:18];"
        f'(node["shop"="jewelry"]({s},{w},{n},{e});'
        f'way["shop"="jewelry"]({s},{w},{n},{e}););'
        f"out center;"
    )
    payload = urllib.parse.urlencode({"data": query}).encode()

    last_err: Exception | None = None
    for endpoint in OVERPASS_ENDPOINTS:
        try:
            req = urllib.request.Request(
                endpoint,
                data=payload,
                headers={"User-Agent": "ZewarHisaab-Importer/1.0 (+https://openstreetmap.org)"},
            )
            with urllib.request.urlopen(req, timeout=22) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                results: list[dict] = []
                for el in data.get("elements", []):
                    tags = el.get("tags") or {}
                    name = (tags.get("name") or tags.get("name:en") or "").strip()
                    if len(name) < 2:
                        continue
                    lat = el.get("lat")
                    lon = el.get("lon")
                    if lat is None or lon is None:
                        center = el.get("center") or {}
                        lat = center.get("lat")
                        lon = center.get("lon")
                    if lat is None or lon is None:
                        continue
                    phone = (
                        tags.get("phone")
                        or tags.get("contact:phone")
                        or tags.get("mobile")
                        or ""
                    ).strip()[:40]
                    results.append(
                        {
                            "name": name[:120],
                            "city": city,
                            "address": format_address(tags, city),
                            "latitude": round(float(lat), 6),
                            "longitude": round(float(lon), 6),
                            "phone": phone,
                        }
                    )
                return results
        except Exception as exc:  # pragma: no cover
            last_err = exc
            time.sleep(1.0)
    print(f"  ! Failed {city}: {last_err}", file=sys.stderr)
    return []


def is_duplicate(candidate: dict, existing: list[dict]) -> bool:
    cnorm = normalize_name(candidate["name"])
    clat, clon = candidate["latitude"], candidate["longitude"]
    for item in existing:
        if normalize_name(item["name"]) == cnorm:
            if haversine_m(clat, clon, item["latitude"], item["longitude"]) < 250:
                return True
        elif (
            item["city"].lower() == candidate["city"].lower()
            and haversine_m(clat, clon, item["latitude"], item["longitude"]) < 25
            and (cnorm in normalize_name(item["name"]) or normalize_name(item["name"]) in cnorm)
        ):
            return True
    return False


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--dry-run", action="store_true", help="Do not modify PocketBase DB")
    parser.add_argument("--from-json", type=Path, help="Load shops from a saved seed JSON instead of Overpass")
    args = parser.parse_args()

    fetched: list[dict] = []
    if args.from_json:
        fetched = json.loads(args.from_json.read_text(encoding="utf-8"))
        print(f"Loaded {len(fetched)} shops from {args.from_json}")
    else:
        for city, bbox in CITY_BBOXES.items():
            shops = fetch_city_osm(city, bbox)
            print(f"  {city:12s}: {len(shops):3d} named jewellery shops")
            fetched.extend(shops)
            time.sleep(1.2)

    # Deduplicate fetched batch
    unique_fetched: list[dict] = []
    for s in fetched:
        if not is_duplicate(s, unique_fetched):
            unique_fetched.append(s)

    if not args.from_json and unique_fetched:
        SEED_JSON.write_text(json.dumps(unique_fetched, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        print(f"Saved {len(unique_fetched)} unique OSM shops to {SEED_JSON}")

    if args.dry_run:
        print(f"Dry run complete: {len(unique_fetched)} unique shops ready.")
        return 0

    if not DB_PATH.exists():
        print(f"Database not found at {DB_PATH}", file=sys.stderr)
        return 1

    conn = sqlite3.connect(str(DB_PATH), timeout=15)
    try:
        cur = conn.cursor()
        cur.execute("SELECT name, city, latitude, longitude FROM gold_shops")
        existing = [
            {"name": row[0], "city": row[1], "latitude": float(row[2]), "longitude": float(row[3])}
            for row in cur.fetchall()
        ]
        print(f"Existing shops in DB: {len(existing)}")

        now = dt.datetime.now(dt.timezone.utc).strftime("%Y-%m-%d %H:%M:%S.%f")[:-3] + "Z"
        inserted = 0
        for s in unique_fetched:
            if is_duplicate(s, existing):
                continue
            cur.execute(
                """
                INSERT INTO gold_shops (id, added_by, address, city, created, latitude, longitude, name, phone, updated)
                VALUES (?, '', ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    make_pb_id(),
                    s["address"],
                    s["city"],
                    now,
                    s["latitude"],
                    s["longitude"],
                    s["name"],
                    s["phone"],
                    now,
                ),
            )
            existing.append(s)
            inserted += 1

        conn.commit()
        print(f"Inserted {inserted} new shops. Total in gold_shops: {len(existing)}")
    finally:
        conn.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
