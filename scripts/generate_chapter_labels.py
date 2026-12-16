#!/usr/bin/env python3
"""Generate the chapter tab label stickers with the same mflux FLUX.2-klein
pipeline and cut-paper style as the collectible stickers.

Run with the studio venv:
  ../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_chapter_labels.py --style-check
  ../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_chapter_labels.py --all
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))

from generate_stickers import STYLE, generate, load_model  # noqa: E402

CANDIDATES = ROOT / "candidates"
CANDIDATE_DIR = CANDIDATES / "chapter-labels"
WEB_OUT = ROOT / "static" / "art" / "chapters"
IOS_ASSETS = ROOT / "ios" / "LetterBuckets" / "Resources" / "Assets.xcassets" / "ChapterLabels"

SIZE = 256

# One emblem per chapter, in the same order as scripts/chapters.json.
CHAPTERS: dict[str, list[tuple[str, str]]] = {
    "p1": [
        ("Home & Garden", "a cozy little house with a flower garden"),
        ("Farm & Animals", "a little red barn with a friendly sheep in front"),
        ("Town & Journeys", "a little row of colourful town houses with a winding road"),
        ("Nature & Weather", "a leafy tree with a warm sun and a small cloud"),
        ("Big Wide World", "a small round planet earth with tiny mountains and clouds"),
    ],
    "p2": [
        ("Around the house", "a cozy armchair with a lamp and a potted plant"),
        ("In the city", "a little city street with a shop and a bus"),
        ("Machines", "a friendly little robot beside a smiling gear"),
        ("Wild places", "a leafy jungle tree with a small parrot"),
        ("Fairy tales", "a little fairy tale castle under a star"),
    ],
    "p3": [
        ("Me and others", "two smiling children holding hands"),
        ("At the table", "a cozy family dinner table with a bowl and a cup"),
        ("Festivals", "colourful festival bunting with a lantern and confetti"),
        ("Sky and earth", "a mountain landscape with the sun and a river"),
        ("Stories and heroes", "an open storybook with a little star and a hero cape"),
    ],
}

LABEL_SUFFIX = (
    ", simple iconic emblem, bold readable silhouette for a small chapter label icon, "
    "few details, clear single subject"
)

STYLE_CHECK_VARIANTS = [
    ("a", "a cozy little house with a flower garden", 4101),
    ("b", "a small cottage with a picket fence and potted flowers", 4102),
    ("c", "a chimney cottage with a leafy garden bush and blooming flowers", 4103),
]

SEED_OFFSET = {"p1": 0, "p2": 100, "p3": 200}


def prompt_for(scene: str) -> str:
    return STYLE.format(scene=scene) + LABEL_SUFFIX


def seed_for(world: str, index: int) -> int:
    # Keep the approved Home & Garden candidate exactly as reviewed.
    if world == "p1" and index == 1:
        return 4101
    return index * 1000 + 17 + SEED_OFFSET[world]


def contact_sheet(pngs: list[Path], out: Path) -> None:
    from PIL import Image, ImageDraw

    cell = 512
    pad = 16
    sheet = Image.new("RGB", (len(pngs) * cell + (len(pngs) + 1) * pad, cell + pad * 2 + 96), "#FDF6E9")
    draw = ImageDraw.Draw(sheet)
    for index, png in enumerate(pngs):
        with Image.open(png) as image:
            big = image.convert("RGB").resize((cell, cell), Image.LANCZOS)
            x = pad + index * (cell + pad)
            sheet.paste(big, (x, pad))
            small = image.convert("RGB").resize((64, 64), Image.LANCZOS)
            sheet.paste(small, (x + cell // 2 - 32, pad + cell + 16))
        draw.text((pad + index * (cell + pad) + 8, pad + cell + 88), f"candidate {index + 1}", fill="#4A3F35")
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out, format="PNG")
    print(f"wrote {out}", flush=True)


def style_check(model) -> None:
    pngs: list[Path] = []
    for key, scene, seed in STYLE_CHECK_VARIANTS:
        png = CANDIDATE_DIR / f"style-p1-c1-{key}.png"
        generate(model, prompt_for(scene), seed=seed, png=png)
        pngs.append(png)
        small = CANDIDATE_DIR / f"style-p1-c1-{key}-64.png"
        from PIL import Image

        with Image.open(png) as image:
            image.convert("RGB").resize((64, 64), Image.LANCZOS).save(small)
        print(f"wrote {png}", flush=True)
    contact_sheet(pngs, CANDIDATE_DIR / "style-p1-c1-sheet.png")


def write_webp(png: Path, webp: Path) -> None:
    from PIL import Image

    webp.parent.mkdir(parents=True, exist_ok=True)
    with Image.open(png) as image:
        image.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).save(webp, "WEBP", quality=78)


def write_ios_asset(png: Path, world: str, index: int) -> None:
    from PIL import Image

    name = f"chapter_{world}_{index}"
    imageset = IOS_ASSETS / f"{name}.imageset"
    imageset.mkdir(parents=True, exist_ok=True)
    with Image.open(png) as image:
        image.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS).save(
            imageset / f"{name}.png", format="PNG", optimize=True
        )
    contents = {
        "images": [{"filename": f"{name}.png", "idiom": "universal", "scale": "1x"}],
        "info": {"author": "xcode", "version": 1},
    }
    (imageset / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")


def all_sheet() -> None:
    from PIL import Image, ImageDraw

    cell = 384
    pad = 12
    label_h = 26
    sheet = Image.new(
        "RGB",
        (5 * cell + 6 * pad, 3 * (cell + label_h) + 4 * pad),
        "#FDF6E9",
    )
    draw = ImageDraw.Draw(sheet)
    for row, world in enumerate(["p1", "p2", "p3"]):
        for col, (name, _scene) in enumerate(CHAPTERS[world]):
            png = CANDIDATE_DIR / f"{world}-c{col + 1}.png"
            if not png.exists():
                continue
            x = pad + col * (cell + pad)
            y = pad + row * (cell + label_h + pad)
            with Image.open(png) as image:
                sheet.paste(image.convert("RGB").resize((cell, cell), Image.LANCZOS), (x, y))
            draw.text((x + 6, y + cell + 6), f"{world} c{col + 1}: {name}", fill="#4A3F35")
    sheet.save(CANDIDATE_DIR / "all-sheet.png", format="PNG")
    print(f"wrote {CANDIDATE_DIR / 'all-sheet.png'}", flush=True)


def generate_all(model, only: set[str] | None, force: bool) -> None:
    for world, chapters in CHAPTERS.items():
        for index, (name, scene) in enumerate(chapters, start=1):
            key = f"{world}:{index}"
            if only and key not in only:
                continue
            png = CANDIDATE_DIR / f"{world}-c{index}.png"
            webp = WEB_OUT / world / f"c{index}.webp"
            if png.exists() and webp.exists() and not force:
                print(f"skip {webp}", flush=True)
                continue
            generate(model, prompt_for(scene), seed=seed_for(world, index), png=png)
            write_webp(png, webp)
            write_ios_asset(png, world, index)
            print(f"wrote {webp}  ({name})", flush=True)
    all_sheet()


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--style-check", action="store_true")
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--only", default="")
    parser.add_argument("--force", action="store_true")
    args = parser.parse_args()
    if not args.style_check and not args.all:
        parser.error("choose --style-check or --all")

    only = {part.strip() for part in args.only.split(",") if part.strip()}
    model = load_model()
    if args.style_check:
        style_check(model)
    else:
        generate_all(model, only or None, args.force)
    return 0


if __name__ == "__main__":
    sys.exit(main())
