#!/usr/bin/env python3
"""Generate the App Store product page Header and Search Results images.

Outputs flattened RGB PNGs (no alpha) for en-US and it:
  ios/AppStore/creative-assets/<locale>/header.png          3840x1646 (21:9)
  ios/AppStore/creative-assets/<locale>/search-results.png  3840x2560 (3:2)

Uses the app's own Nunito fonts, palette, iPhone screenshots and sticker art.
Both layouts keep the wordmark, tagline and screenshot cards inside Apple's
documented Art Safe Area for each placement.
"""
import math
import pathlib
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

REPO = pathlib.Path(__file__).resolve().parents[2]
OUT = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else REPO / "ios/AppStore/creative-assets"
FONT_DIR = REPO / "ios/LetterBuckets/Resources/Fonts"
SHOT_DIR = REPO / "ios/AppStore/screenshots"

FONT_XB = str(FONT_DIR / "Nunito-ExtraBold.ttf")
FONT_SB = str(FONT_DIR / "Nunito-SemiBold.ttf")

PAPER = (253, 246, 233)
PAPER_DEEP = (249, 236, 210)
PAPER_STAGE_BORDER = (236, 215, 178)
INK = (74, 59, 47)
INK_SOFT = (111, 94, 76)
BORDER = (227, 211, 183)
SAGE = (116, 167, 47)
SAGE_LIGHT = (232, 241, 216)
OCHRE = (232, 135, 31)
GOLD = (245, 183, 60)
BERRY = (198, 79, 120)
CREAM = (255, 248, 234)
GOLD_PALE = (251, 232, 190)
BERRY_PALE = (245, 218, 227)
SAGE_PALE = (225, 237, 204)

STICKERS = {
    "pets": REPO / "static/art/stickers/l01.webp",
    "breakfast": REPO / "static/art/stickers/l02.webp",
    "garden": REPO / "static/art/stickers/l03.webp",
    "bedtime": REPO / "static/art/stickers/l10.webp",
    "unicorn": REPO / "static/art/p2/stickers/l42.webp",
    "rainbow": REPO / "static/art/p3/stickers/l33.webp",
}


def font(path, size):
    return ImageFont.truetype(path, size)


def lerp(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def paper_gradient(size, c1=PAPER, c2=(251, 238, 218)):
    w, h = size
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    t = (0.35 * xx / w + 0.65 * yy / h)[..., None]
    c1a = np.array(c1, dtype=np.float32)
    c2a = np.array(c2, dtype=np.float32)
    arr = c1a + (c2a - c1a) * t
    return Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def rounded_mask(size, radius, ss=2):
    w, h = size
    m = Image.new("L", (w * ss, h * ss), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, w * ss - 1, h * ss - 1], radius=radius * ss, fill=255)
    return m.resize((w, h), Image.Resampling.LANCZOS)


def circle_mask(size, ss=2):
    w, h = size
    m = Image.new("L", (w * ss, h * ss), 0)
    d = ImageDraw.Draw(m)
    d.ellipse([0, 0, w * ss - 1, h * ss - 1], fill=255)
    return m.resize((w, h), Image.Resampling.LANCZOS)


def paste_rotated(canvas, img, center, angle=0.0, shadow=True, blur=26, offset=(0, 14), alpha=0.20):
    rot = img.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True) if angle else img
    x = int(round(center[0] - rot.width / 2))
    y = int(round(center[1] - rot.height / 2))
    if shadow:
        a = rot.split()[-1]
        shadow_layer = Image.new("RGBA", rot.size, (60, 45, 30, 0))
        sh_a = a.point(lambda v: int(v * alpha))
        shadow_layer.putalpha(sh_a)
        # pad for blur so it does not clip
        pad = blur * 2
        big = Image.new("RGBA", (rot.width + pad * 2, rot.height + pad * 2), (0, 0, 0, 0))
        big.alpha_composite(shadow_layer, (pad, pad))
        big = big.filter(ImageFilter.GaussianBlur(blur))
        canvas.alpha_composite(big, (x - pad + offset[0], y - pad + offset[1]))
    canvas.alpha_composite(rot, (x, y))


def screenshot_card(path, height, border=10, radius=42):
    im = Image.open(path).convert("RGB")
    w = round(im.width * height / im.height)
    shot = im.resize((w, height), Image.Resampling.LANCZOS).convert("RGBA")
    inner_mask = rounded_mask((w, height), radius)
    shot.putalpha(inner_mask)
    card = Image.new("RGBA", (w + 2 * border, height + 2 * border), (0, 0, 0, 0))
    outer_mask = rounded_mask(card.size, radius + border)
    bg = Image.new("RGBA", card.size, CREAM + (255,))
    d = ImageDraw.Draw(bg)
    # outline as a separate rounded border drawn over bg then masked
    d.rounded_rectangle(
        [2, 2, card.width - 3, card.height - 3],
        radius=radius + border,
        outline=(214, 196, 164, 255),
        width=max(4, border // 3),
    )
    bg.putalpha(outer_mask)
    card.alpha_composite(bg)
    card.alpha_composite(shot, (border, border))
    return card


def sticker_tile(key, size, border=None):
    im = Image.open(STICKERS[key]).convert("RGB")
    border = border or max(5, round(size * 0.028))
    inner = size - 2 * border
    im = im.resize((inner, inner), Image.Resampling.LANCZOS)
    radius = round(inner * 0.22)
    card = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bg = Image.new("RGBA", (size, size), (255, 248, 234, 255))
    d = ImageDraw.Draw(bg)
    d.rounded_rectangle([2, 2, size - 3, size - 3], radius=radius + border, outline=(224, 205, 172, 255), width=max(4, border // 2))
    bg.putalpha(rounded_mask((size, size), radius + border))
    card.alpha_composite(bg)
    inner_img = im.convert("RGBA")
    inner_img.putalpha(rounded_mask((inner, inner), radius))
    card.alpha_composite(inner_img, (border, border))
    return card


def letter_tile(letter, size, color, fill=CREAM, border_color=BORDER):
    ss = 2
    w = size * ss
    img = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rad = int(w * 0.24)
    bw = max(4, int(w * 0.032))
    d.rounded_rectangle([0, 0, w - 1, w - 1], radius=rad, fill=fill + (255,))
    d.rounded_rectangle([bw // 2, bw // 2, w - 1 - bw // 2, w - 1 - bw // 2], radius=rad - bw // 2, outline=border_color + (255,), width=bw)
    f = font(FONT_XB, int(w * 0.56))
    bbox = f.getbbox(letter)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text(((w - tw) / 2 - bbox[0], (w - th) / 2 - bbox[1]), letter, font=f, fill=color + (255,))
    return img.resize((size, size), Image.Resampling.LANCZOS)


def star_points(cx, cy, outer, inner, points=5, rotation=-math.pi / 2):
    pts = []
    for i in range(points * 2):
        ang = rotation + i * math.pi / points
        r = outer if i % 2 == 0 else inner
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    return pts


def draw_confetti(canvas, spec, scale=1.0):
    """spec: list of (kind, x, y, size, angle, color, alpha)"""
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for kind, x, y, size, angle, color, alpha in spec:
        s = size * scale
        if kind == "dot":
            r = s / 2
            d.ellipse([x - r, y - r, x + r, y + r], fill=color + (int(255 * alpha),))
        elif kind == "bar":
            w, h = s * 0.36, s
            tmp = Image.new("RGBA", (int(w) + 8, int(h) + 8), (0, 0, 0, 0))
            td = ImageDraw.Draw(tmp)
            td.rounded_rectangle([4, 4, 4 + w, 4 + h], radius=w * 0.45, fill=color + (int(255 * alpha),))
            rot = tmp.rotate(angle, resample=Image.Resampling.BICUBIC, expand=True)
            layer.alpha_composite(rot, (int(x - rot.width / 2), int(y - rot.height / 2)))
        elif kind == "star":
            pts = star_points(x, y, s / 2, s / 4.4)
            d.polygon(pts, fill=color + (int(255 * alpha),))
    canvas.alpha_composite(layer)


def draw_text_top(canvas, x, y, text, f, fill):
    d = ImageDraw.Draw(canvas)
    bbox = f.getbbox(text)
    d.text((x - bbox[0], y - bbox[1]), text, font=f, fill=fill)


def text_size(text, f):
    b = f.getbbox(text)
    return b[2] - b[0], b[3] - b[1]


def blob(canvas, cx, cy, rx, ry, color, alpha=1.0):
    layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=color + (int(255 * alpha),))
    canvas.alpha_composite(layer)


def stage(canvas, box, radius, fill=PAPER_DEEP, border=PAPER_STAGE_BORDER):
    x0, y0, x1, y1 = box
    w, h = x1 - x0, y1 - y0
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rounded_rectangle([0, 0, w - 1, h - 1], radius=radius, fill=fill + (255,))
    d.rounded_rectangle([6, 6, w - 7, h - 7], radius=radius - 6, outline=border + (255,), width=8)
    mask = rounded_mask((w, h), radius)
    layer.putalpha(mask)
    canvas.alpha_composite(layer, (x0, y0))


def add_aux_decor(canvas, items):
    """Draw sticker/letter tiles and confetti outside the central stage."""
    # items: (kind, key_or_letter, center, size, angle, color_or_None)
    for kind, key, center, size, angle, color in items:
        if kind == "sticker":
            tile = sticker_tile(key, size)
        else:
            tile = letter_tile(key, size, color or OCHRE)
        paste_rotated(canvas, tile, center, angle=angle, shadow=True, blur=max(10, size // 12), offset=(0, max(8, size // 18)), alpha=0.16)


LOCALES = {
    "en-US": {
        "code": "en-US",
        "line1": "Letter",
        "line2": "Buckets",
        "tagline_lines": ["Gentle word games", "for little ones"],
        "screens": ["home.png", "word-panel.png", "level-complete.png"],
    },
    "it": {
        "code": "it",
        "line1": "Letter",
        "line2": "Buckets",
        "tagline_lines": ["Parole gentili", "per i più piccoli"],
        "screens": ["home.png", "word-panel.png", "level-complete.png"],
    },
}


def make_header(loc, out_dir):
    W, H = 3840, 1646
    canvas = paper_gradient((W, H))
    # Large soft shapes in the auxiliary area
    blob(canvas, 3320, 300, 520, 520, GOLD_PALE, 0.70)
    blob(canvas, 520, 1360, 640, 360, SAGE_PALE, 0.55)
    blob(canvas, 2950, 1450, 360, 260, BERRY_PALE, 0.40)
    # Stage behind the safe area
    stage(canvas, (1000, 372, 2840, 1280), radius=380)

    # Confetti (auxiliary zone + a little inside stage)
    confetti = [
        ("dot", 180, 450, 34, 0, OCHRE, 0.85), ("bar", 760, 250, 60, -20, BERRY, 0.80),
        ("star", 860, 620, 46, 0, GOLD, 0.95), ("dot", 610, 1380, 28, 0, SAGE, 0.8),
        ("bar", 220, 1180, 52, 28, GOLD, 0.8), ("dot", 930, 1040, 26, 0, BERRY, 0.75),
        ("star", 3010, 300, 44, 0, OCHRE, 0.9), ("dot", 3640, 600, 36, 0, SAGE, 0.8),
        ("bar", 3660, 980, 64, -24, BERRY, 0.8), ("dot", 3050, 1350, 30, 0, OCHRE, 0.85),
        ("star", 3520, 1330, 42, 0, GOLD, 0.95), ("bar", 3300, 1480, 46, 22, SAGE, 0.8),
        ("dot", 1320, 250, 28, 0, OCHRE, 0.8), ("bar", 2490, 260, 46, 16, SAGE, 0.75),
        ("star", 2230, 1260, 36, 0, BERRY, 0.8), ("dot", 1610, 1290, 24, 0, GOLD, 0.9),
        ("bar", 2020, 1340, 42, -18, OCHRE, 0.8),
    ]
    draw_confetti(canvas, confetti)

    # Auxiliary tile/sticker composition on the left and right margins
    add_aux_decor(canvas, [
        ("sticker", "pets", (250, 330), 300, -8, None),
        ("letter", "A", (650, 300), 210, -10, OCHRE),
        ("letter", "B", (150, 820), 196, 8, SAGE),
        ("sticker", "bedtime", (430, 1170), 300, 7, None),
        ("letter", "C", (760, 1080), 186, 12, BERRY),
        ("letter", "L", (850, 760), 158, -14, GOLD),
        ("sticker", "garden", (3590, 340), 300, 8, None),
        ("letter", "O", (3180, 300), 200, 11, SAGE),
        ("letter", "K", (3700, 860), 186, -7, OCHRE),
        ("sticker", "unicorn", (3420, 1200), 296, -7, None),
        ("letter", "E", (3030, 1060), 180, -13, BERRY),
        ("letter", "T", (3120, 760), 156, 16, GOLD),
    ])

    # Safe-area content: text block on the left, screenshot fan on the right.
    # Safe rect: x 1097..2743, y 493..1154
    tx = 1138
    f_title = font(FONT_XB, 214)
    f_tag = font(FONT_SB, 84)
    title_top = 540
    draw_text_top(canvas, tx, title_top, loc["line1"], f_title, INK)
    draw_text_top(canvas, tx, title_top + 170, loc["line2"], f_title, INK)
    tag_top = title_top + 360
    for i, line in enumerate(loc["tagline_lines"]):
        draw_text_top(canvas, tx + 2, tag_top + i * 88, line, f_tag, INK_SOFT)

    # Screenshot cards (centres all inside safe area)
    shot_dir = SHOT_DIR / loc["code"] / "6.3-inch"
    card_h = 540
    cards = [
        (shot_dir / loc["screens"][0], (2205, 828), -7.0, 10),
        (shot_dir / loc["screens"][1], (2370, 822), 0.0, 10),
        (shot_dir / loc["screens"][2], (2538, 828), 6.5, 10),
    ]
    # back sticker props peeking from behind cards
    paste_rotated(canvas, sticker_tile("garden", 140), (2066, 620), angle=-10, shadow=True, blur=14, offset=(0, 8), alpha=0.15)
    paste_rotated(canvas, sticker_tile("pets", 138), (2640, 1020), angle=9, shadow=True, blur=14, offset=(0, 8), alpha=0.15)
    for path, center, angle, border in cards:
        paste_rotated(canvas, screenshot_card(path, card_h, border=border), center, angle=angle, shadow=True, blur=28, offset=(0, 16), alpha=0.20)
    # small foreground letters
    paste_rotated(canvas, letter_tile("L", 92, OCHRE), (2605, 574), angle=12, shadow=True, blur=12, offset=(0, 6), alpha=0.15)
    paste_rotated(canvas, letter_tile("A", 84, SAGE), (2020, 1062), angle=-12, shadow=True, blur=12, offset=(0, 6), alpha=0.15)

    final = canvas.convert("RGB")
    path = out_dir / loc["code"] / "header.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    final.save(path, optimize=True)
    return path


def make_search(loc, out_dir):
    W, H = 3840, 2560
    canvas = paper_gradient((W, H))
    blob(canvas, 3260, 460, 720, 720, GOLD_PALE, 0.70)
    blob(canvas, 620, 2180, 820, 520, SAGE_PALE, 0.55)
    blob(canvas, 3000, 2240, 540, 360, BERRY_PALE, 0.42)
    stage(canvas, (668, 604, 3172, 1956), radius=470)

    confetti = [
        ("dot", 300, 620, 52, 0, OCHRE, 0.85), ("bar", 1080, 260, 84, -20, BERRY, 0.8),
        ("star", 1180, 760, 64, 0, GOLD, 0.95), ("dot", 760, 2060, 44, 0, SAGE, 0.8),
        ("bar", 310, 1800, 76, 28, GOLD, 0.8), ("dot", 1580, 2080, 38, 0, BERRY, 0.75),
        ("star", 3160, 420, 64, 0, OCHRE, 0.9), ("dot", 3560, 1040, 52, 0, SAGE, 0.8),
        ("bar", 3640, 1600, 88, -24, BERRY, 0.8), ("dot", 3220, 2140, 44, 0, OCHRE, 0.85),
        ("star", 3500, 2120, 58, 0, GOLD, 0.95), ("bar", 3000, 2350, 68, 22, SAGE, 0.8),
        ("dot", 1560, 470, 38, 0, OCHRE, 0.8), ("bar", 2360, 460, 70, 16, SAGE, 0.75),
        ("star", 2070, 1850, 50, 0, BERRY, 0.8), ("dot", 1560, 1880, 34, 0, GOLD, 0.9),
        ("bar", 2380, 2010, 62, -18, OCHRE, 0.8), ("dot", 2600, 380, 36, 0, BERRY, 0.75),
    ]
    draw_confetti(canvas, confetti)

    add_aux_decor(canvas, [
        ("sticker", "pets", (330, 300), 420, -8, None),
        ("letter", "A", (860, 300), 290, -9, OCHRE),
        ("letter", "B", (180, 1450), 270, 8, SAGE),
        ("sticker", "bedtime", (440, 2080), 420, 7, None),
        ("letter", "C", (1080, 2180), 260, 12, BERRY),
        ("letter", "L", (540, 1040), 230, -14, GOLD),
        ("sticker", "garden", (3580, 310), 420, 8, None),
        ("letter", "O", (3120, 240), 280, 12, SAGE),
        ("letter", "K", (3700, 1480), 270, -7, OCHRE),
        ("sticker", "unicorn", (3420, 2090), 420, -7, None),
        ("letter", "E", (2950, 2210), 250, -12, BERRY),
        ("letter", "T", (3180, 1140), 220, 16, GOLD),
    ])

    # Safe rect: x 836..3004, y 765..1795
    tx = 884
    f_title = font(FONT_XB, 260)
    f_tag = font(FONT_SB, 100)
    title_top = 960
    draw_text_top(canvas, tx, title_top, loc["line1"], f_title, INK)
    draw_text_top(canvas, tx, title_top + 207, loc["line2"], f_title, INK)
    tag_top = title_top + 440
    for i, line in enumerate(loc["tagline_lines"]):
        draw_text_top(canvas, tx + 2, tag_top + i * 106, line, f_tag, INK_SOFT)

    shot_dir = SHOT_DIR / loc["code"] / "6.3-inch"
    card_h = 860
    cards = [
        (shot_dir / loc["screens"][0], (2225, 1272), -6.0, 16),
        (shot_dir / loc["screens"][1], (2430, 1258), 0.0, 16),
        (shot_dir / loc["screens"][2], (2640, 1272), 5.5, 16),
    ]
    paste_rotated(canvas, sticker_tile("garden", 214), (2048, 880), angle=-10, shadow=True, blur=18, offset=(0, 10), alpha=0.15)
    paste_rotated(canvas, sticker_tile("pets", 212), (2832, 1658), angle=9, shadow=True, blur=18, offset=(0, 10), alpha=0.15)
    for path, center, angle, border in cards:
        paste_rotated(canvas, screenshot_card(path, card_h, border=border), center, angle=angle, shadow=True, blur=38, offset=(0, 22), alpha=0.20)
    paste_rotated(canvas, letter_tile("L", 142, OCHRE), (2735, 822), angle=12, shadow=True, blur=16, offset=(0, 8), alpha=0.15)
    paste_rotated(canvas, letter_tile("A", 126, SAGE), (2000, 1672), angle=-12, shadow=True, blur=16, offset=(0, 8), alpha=0.15)

    final = canvas.convert("RGB")
    path = out_dir / loc["code"] / "search-results.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    final.save(path, optimize=True)
    return path


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for loc in LOCALES.values():
        p1 = make_header(loc, OUT)
        p2 = make_search(loc, OUT)
        print("wrote", p1, p2)
