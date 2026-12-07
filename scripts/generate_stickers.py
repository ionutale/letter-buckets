#!/usr/bin/env python3
"""Generate the 50 collectible stickers (one per level) with the same mflux
FLUX.2-klein pipeline as the level illustrations.

Run with the studio venv:
  ../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_stickers.py --style-check
  ../flux2-klein-mlx-studio/.venv/bin/python scripts/generate_stickers.py --package p1 --all
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent / "lib"))

from atomic_write import atomic_replace  # noqa: E402

CANDIDATES = ROOT / "candidates"

PACKAGES = {
    "p1": {
        "themes": ROOT / "scripts" / "themes.json",
        "out": ROOT / "static" / "art" / "stickers",
    },
    "p2": {
        "themes": ROOT / "scripts" / "themes.p2.json",
        "out": ROOT / "static" / "art" / "p2" / "stickers",
    },
    "p3": {
        "themes": ROOT / "scripts" / "themes.p3.json",
        "out": ROOT / "static" / "art" / "p3" / "stickers",
    },
}

WIDTH = 768
HEIGHT = 768
STEPS = 4
GUIDANCE = 1.0
SIZE = 256

STYLE_TAIL = (
    "warm cream background, rounded simple shapes, muted sage ochre and berry palette, "
    "gentle warm light, centered vignette, child-friendly, cozy, no text, no letters, "
    "no words, no signs, no photorealistic faces"
)

STICKER_SUFFIX = (
    "single main object, centered, generous empty margin, plain warm cream background, "
    "no border, no frame, no shadow, no writing or lettering on any object, "
    "die-cut sticker design"
)

STYLE = (
    "Soft cut-paper storybook sticker of {scene}, visible layered paper edges, soft shadows, "
    + STYLE_TAIL
    + ", "
    + STICKER_SUFFIX
)


def load_model():
    from mflux.models.common.config import ModelConfig
    from mflux.models.flux2.variants import Flux2Klein

    print("loading FLUX.2-klein 4B…", flush=True)
    return Flux2Klein(model_config=ModelConfig.flux2_klein_4b())


def generate(model, prompt: str, seed: int, png: Path) -> None:
    print(f"  seed {seed}: {prompt[:90]}…", flush=True)
    image = model.generate_image(
        seed=seed,
        prompt=prompt,
        num_inference_steps=STEPS,
        width=WIDTH,
        height=HEIGHT,
        guidance=GUIDANCE,
    )
    png.parent.mkdir(parents=True, exist_ok=True)
    image.save(path=str(png), export_json_metadata=False, overwrite=True)


def to_webp(png: Path, webp: Path) -> None:
    from PIL import Image

    webp.parent.mkdir(parents=True, exist_ok=True)
    # Encode into a hidden sibling first: an interrupted run leaves the
    # previous sticker in place instead of a truncated WebP.
    with atomic_replace(webp) as temp:
        with Image.open(png) as image:
            image = image.convert("RGB").resize((SIZE, SIZE), Image.LANCZOS)
            image.save(temp, "WEBP", quality=78)
    png.unlink(missing_ok=True)


def style_check(model) -> None:
    scene = load_themes("p1")[0]
    for quality in (78, 72):
        prompt = STYLE.format(scene=scene)
        png = CANDIDATES / f"sticker-style-{quality}.png"
        generate(model, prompt, seed=2000 + quality, png=png)
        to_webp(png, CANDIDATES / f"sticker-style-{quality}.webp")
        print(f"wrote {png}", flush=True)


def load_themes(package: str) -> list[str]:
    path = PACKAGES[package]["themes"]
    if not path.exists():
        raise SystemExit(f"{path.name} missing; run `pnpm content:export` first")
    return json.loads(path.read_text())


def generate_all(
    model, package: str, only: set[int] | None, force: bool, seed_offset: int = 0
) -> None:
    themes = load_themes(package)
    if len(themes) != 50:
        raise SystemExit(f"expected 50 themes, found {len(themes)}")
    out = PACKAGES[package]["out"]

    for index, scene in enumerate(themes, start=1):
        if only and index not in only:
            continue
        webp = out / f"l{index:02}.webp"
        if webp.exists() and not force:
            print(f"skip {webp.name}", flush=True)
            continue
        prompt = STYLE.format(scene=scene)
        png = CANDIDATES / f"sticker-{package}-l{index:02}.png"
        generate(model, prompt, seed=index * 1000 + 1 + seed_offset, png=png)
        to_webp(png, webp)
        print(f"wrote {webp}", flush=True)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--style-check", action="store_true")
    parser.add_argument("--all", action="store_true")
    parser.add_argument("--only", default="")
    parser.add_argument("--force", action="store_true")
    parser.add_argument("--package", choices=sorted(PACKAGES), default="p1")
    parser.add_argument("--seed-offset", type=int, default=0)
    args = parser.parse_args()

    if not args.style_check and not args.all:
        parser.error("choose --style-check or --all")

    only = {int(part) for part in args.only.split(",") if part.strip()}
    model = load_model()

    if args.style_check:
        style_check(model)
    else:
        generate_all(model, args.package, only or None, args.force, args.seed_offset)
    return 0


if __name__ == "__main__":
    sys.exit(main())
