#!/usr/bin/env python3
"""Validate the two active App Store listings and the screenshot set.

No third-party dependencies. Run from anywhere:

    ./scripts/validate-metadata.py

It enforces the App Store Connect limits and the product decisions recorded in
`store.json`:

* name 30, subtitle 30, keywords 100, promotional text 170, description 4000,
  release notes 4000 characters;
* three to five description paragraphs;
* https support/privacy/marketing URLs;
* the untranslated brand "Letter Buckets" in every name and description;
* the agreed SKU, bundle id, primary language, price, categories, age and
  availability;
* five PNG screenshots per active locale and size at the exact store pixel sizes.

1.0 ships English and Italian only. `store.json` lists the two active locales in
`locales` and records RO/DE/RU in `parked_locales`; their metadata and
screenshot folders stay in the repo but are not required for PASS.

It also checks the 23 Game Center achievement images (512x512) and the CSV row
count, because those are part of the same store packet.
"""

from __future__ import annotations

import csv
import json
import sys
from pathlib import Path
from urllib.parse import urlparse

SCRIPT_DIR = Path(__file__).resolve().parent
IOS_DIR = SCRIPT_DIR.parent
REPO_DIR = IOS_DIR.parent
APP_STORE = IOS_DIR / "AppStore"
METADATA = APP_STORE / "metadata"
SCREENSHOTS = APP_STORE / "screenshots"

# 1.0 ships English and Italian; the other three listings are parked.
LOCALES = ["en-US", "it"]
PARKED_LOCALES = ["ro", "de-DE", "ru"]
LIMITS = {
    "name": 30,
    "subtitle": 30,
    "keywords": 100,
    "promotional_text": 170,
    "description": 4000,
    "release_notes": 4000,
    "review_notes": 4000,
}
REQUIRED_TEXT_FILES = [
    "name",
    "subtitle",
    "keywords",
    "promotional_text",
    "description",
    "release_notes",
    "review_notes",
    "support_url",
    "privacy_url",
    "marketing_url",
]
STORES = [
    ("6.9-inch", 1320, 2868),
    ("6.5-inch", 1242, 2688),
    ("13-inch", 2064, 2752),
]
SCREENS = ["home", "level-map", "word-panel", "level-complete", "album"]
BRAND = "Letter Buckets"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"

errors: list[str] = []
checks = 0
store_data: dict = {}


def check(condition: bool, message: str) -> None:
    global checks
    checks += 1
    if not condition:
        errors.append(message)


def read_text(path: Path) -> str:
    return path.read_text(encoding="utf-8").strip()


def png_size(path: Path) -> tuple[int, int] | None:
    try:
        with path.open("rb") as handle:
            header = handle.read(24)
    except OSError:
        return None
    if len(header) < 24 or not header.startswith(PNG_SIGNATURE) or header[12:16] != b"IHDR":
        return None
    width = int.from_bytes(header[16:20], "big")
    height = int.from_bytes(header[20:24], "big")
    return width, height


def validate_store() -> None:
    global store_data
    path = METADATA / "store.json"
    check(path.exists(), "Missing AppStore/metadata/store.json.")
    if not path.exists():
        return
    try:
        store = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as error:
        errors.append(f"store.json is not valid JSON: {error}")
        return
    store_data = store

    expected = {
        "app": BRAND,
        "bundle_id": "com.aiu-media.letterbuckets.ios",
        "sku": "letterbuckets-ios-1",
        "primary_locale": "en-US",
        "price_usd": 2.99,
        "price_model": "paid-upfront",
        "primary_category": "Games",
        "secondary_category": "Educational",
        "age_rating": "4+",
        "availability": "worldwide",
    }
    for key, value in expected.items():
        check(store.get(key) == value, f"store.json {key} must be {value!r}.")
    check(store.get("locales") == LOCALES, f"store.json locales must be {LOCALES}.")
    check(
        store.get("parked_locales") == PARKED_LOCALES,
        f"store.json parked_locales must be {PARKED_LOCALES}.",
    )
    for key in ("support_url", "privacy_url", "marketing_url"):
        check(is_https(store.get(key, "")), f"store.json {key} must be an https URL.")


def is_https(value: str) -> bool:
    if not value.startswith("https://"):
        return False
    parsed = urlparse(value)
    return bool(parsed.netloc) and "." in parsed.netloc


def validate_listing(locale: str) -> None:
    directory = METADATA / locale
    check(directory.is_dir(), f"Missing metadata directory {locale}.")
    if not directory.is_dir():
        return

    for field in REQUIRED_TEXT_FILES:
        path = directory / f"{field}.txt"
        check(path.exists(), f"{locale}: missing {field}.txt.")
        if not path.exists():
            continue
        value = read_text(path)
        check(bool(value), f"{locale}: {field}.txt is empty.")
        if field in LIMITS:
            limit = LIMITS[field]
            check(
                len(value) <= limit,
                f"{locale}: {field} is {len(value)} characters; limit is {limit}.",
            )
        if field in ("description", "release_notes", "review_notes"):
            check(
                "TODO" not in value and "REPLACE_ME" not in value,
                f"{locale}: {field} still contains a placeholder.",
            )

    name = read_text(directory / "name.txt")
    check(name == BRAND, f"{locale}: name must be the untranslated brand {BRAND!r}.")
    description = read_text(directory / "description.txt")
    check(
        BRAND in description,
        f"{locale}: description must mention the untranslated brand {BRAND!r}.",
    )
    check(
        "MOSS" not in description.upper() and "DOINA" not in description.upper(),
        f"{locale}: description still names the retired Romanian voice.",
    )

    paragraphs = [
        paragraph.strip()
        for paragraph in description.split("\n\n")
        if paragraph.strip()
    ]
    check(
        3 <= len(paragraphs) <= 5,
        f"{locale}: description has {len(paragraphs)} paragraphs; expected 3 to 5.",
    )

    keywords = read_text(directory / "keywords.txt")
    tokens = [token for token in keywords.split(",") if token]
    check(" " not in keywords, f"{locale}: keywords must not contain spaces.")
    check(
        len(tokens) == len(set(tokens)),
        f"{locale}: keywords contain a duplicate token.",
    )
    check(not keywords.endswith(","), f"{locale}: keywords end with a comma.")

    for field in ("support_url", "privacy_url", "marketing_url"):
        value = read_text(directory / f"{field}.txt")
        check(is_https(value), f"{locale}: {field} must be an https URL.")

    if store_data:
        for field in ("support_url", "privacy_url", "marketing_url"):
            value = read_text(directory / f"{field}.txt")
            check(
                value == store_data.get(field),
                f"{locale}: {field} differs from store.json.",
            )


def validate_screenshots() -> None:
    for locale in LOCALES:
        for folder, width, height in STORES:
            directory = SCREENSHOTS / locale / folder
            check(
                directory.is_dir(),
                f"Missing screenshot directory screenshots/{locale}/{folder}.",
            )
            if not directory.is_dir():
                continue
            for screen in SCREENS:
                path = directory / f"{screen}.png"
                check(
                    path.is_file(),
                    f"Missing screenshot screenshots/{locale}/{folder}/{screen}.png.",
                )
                if not path.is_file():
                    continue
                size = png_size(path)
                check(size is not None, f"{path.relative_to(REPO_DIR)} is not a PNG.")
                if size is not None:
                    check(
                        size == (width, height),
                        f"{path.relative_to(REPO_DIR)} is {size[0]}x{size[1]}; "
                        f"expected {width}x{height}.",
                    )


def validate_achievements() -> None:
    images = sorted((APP_STORE / "achievements").glob("*.png"))
    check(len(images) == 23, f"Expected 23 achievement PNGs, found {len(images)}.")
    for path in images:
        size = png_size(path)
        check(size is not None, f"{path.name} is not a PNG.")
        if size is not None:
            check(
                size == (512, 512),
                f"{path.name} is {size[0]}x{size[1]}; achievement images must be 512x512.",
            )

    csv_path = REPO_DIR / "docs" / "ios" / "achievements.csv"
    check(csv_path.exists(), "Missing docs/ios/achievements.csv.")
    if csv_path.exists():
        with csv_path.open(encoding="utf-8", newline="") as handle:
            rows = list(csv.DictReader(handle))
        check(len(rows) == 23, f"achievements.csv has {len(rows)} rows; expected 23.")
        check(
            len({row.get("id") for row in rows}) == len(rows),
            "achievements.csv contains duplicate ids.",
        )
        total = sum(int(row.get("points", "0")) for row in rows)
        check(total == 560, f"achievements.csv points total {total}; expected 560.")


def main() -> int:
    validate_store()
    for locale in LOCALES:
        validate_listing(locale)
    validate_screenshots()
    validate_achievements()

    if errors:
        print(f"FAIL: {len(errors)} problem(s) across {checks} checks.\n")
        for error in errors:
            print(f"  - {error}")
        return 1

    print(
        f"PASS: {checks} checks across {len(LOCALES)} listings, "
        f"{len(LOCALES) * len(STORES) * len(SCREENS)} screenshots and "
        f"{len(list((APP_STORE / 'achievements').glob('*.png')))} achievement images."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
