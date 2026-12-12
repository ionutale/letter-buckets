#!/usr/bin/env python3
"""Rebuild the 18 chapter/world Game Center icons from the exported art.

R67: the achievement images are store-facing, so the chapter and world emblems
use the same die-cut sticker art the child sees in the album. The five
milestones keep their bucket-and-star art. The ids, file names and 512x512 RGB
contract are unchanged.

    ./scripts/generate-achievement-icons.py

The source art is read from `static/art/`; nothing in that tree is modified.
"""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SCRIPT_DIR = Path(__file__).resolve().parent
IOS_DIR = SCRIPT_DIR.parent
REPO_DIR = IOS_DIR.parent
ART = REPO_DIR / "static" / "art"
OUT = IOS_DIR / "AppStore" / "achievements"
FONT = IOS_DIR / "LetterBuckets" / "Resources" / "Fonts" / "Nunito-ExtraBold.ttf"

PAPER = (253, 246, 233)
INK = (74, 55, 40)
WORLD_COLORS = {
    "p1": (117, 167, 48),
    "p2": (232, 135, 32),
    "p3": (198, 80, 120),
}
WORLDS = ["p1", "p2", "p3"]


def sticker_path(world: str, level: int) -> Path:
    if world == "p1":
        return ART / "stickers" / f"l{level:02d}.webp"
    return ART / world / "stickers" / f"l{level:02d}.webp"


def rounded_mask(size: tuple[int, int], radius: int) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [(0, 0), (size[0] - 1, size[1] - 1)], radius, fill=255
    )
    return mask


def compose(sticker: Path, world: str, small: str, large: str) -> Image.Image:
    color = WORLD_COLORS[world]
    canvas = Image.open(sticker).convert("RGB").resize((512, 512), Image.LANCZOS)

    overlay = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)

    # The die-cut art already carries a paper backdrop. A thin world-coloured
    # card border and a paper banner keep the label legible on every image.
    draw.rounded_rectangle(
        [14, 14, 497, 497], radius=92, outline=(*color, 255), width=9
    )
    draw.rounded_rectangle(
        [28, 360, 484, 486], radius=52, fill=(*PAPER, 242)
    )

    small_font = ImageFont.truetype(FONT, 28)
    large_font = ImageFont.truetype(FONT, 52 if len(large) < 10 else 43)
    draw.text((256, 389), small, font=small_font, fill=color, anchor="mm")
    draw.text((256, 441), large, font=large_font, fill=INK, anchor="mm")

    canvas = canvas.convert("RGBA")
    canvas.alpha_composite(overlay)
    canvas.putalpha(rounded_mask(canvas.size, 96))

    background = Image.new("RGB", canvas.size, PAPER)
    background.paste(canvas, (0, 0), canvas)
    return background


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    for world in WORLDS:
        for chapter in range(1, 6):
            level = chapter * 10
            icon = compose(
                sticker_path(world, level),
                world,
                f"WORLD {world[1]}",
                f"CHAPTER {chapter}",
            )
            icon.save(OUT / f"chapter_{world}_{chapter}.png")
        icon = compose(
            sticker_path(world, 50), world, "ALL 50 LEVELS", f"WORLD {world[1]}"
        )
        icon.save(OUT / f"world_{world}.png")
    print(f"Wrote 18 icons to {OUT.relative_to(REPO_DIR)}; milestones untouched.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
