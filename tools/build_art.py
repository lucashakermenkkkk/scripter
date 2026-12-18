#!/usr/bin/env python3
"""Compose the Roblox game icon and thumbnails from the AI key art.

The key art in assets/art/raw/ was generated text-free (Higgsfield), so the
title is set here in a real pixel font, crisp at any size and easy to
localise:

  assets/art/raw/icon_raw.jpg          -> assets/art/icon_512.png
  assets/art/raw/thumb_mining_raw.jpg  -> assets/art/thumb_mining.jpg  1920x1080
  assets/art/raw/thumb_forge_raw.jpg   -> assets/art/thumb_forge.jpg   1920x1080

Font: Press Start 2P (SIL Open Font License), downloaded into build/ on
first run; it is not committed.

Usage: python3 tools/build_art.py [--lang pt|en]
"""
from __future__ import annotations

import argparse
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "assets" / "art" / "raw"
OUT = ROOT / "assets" / "art"
FONT = ROOT / "build" / "PressStart2P-Regular.ttf"
FONT_URL = "https://raw.githubusercontent.com/google/fonts/main/ofl/pressstart2p/PressStart2P-Regular.ttf"

TITLE = "PIXEL MINES"
TAGLINES = {
    "pt": {"mining": "MINERE  COLETE  EVOLUA", "forge": "FORJE A PALAVRA", "forge2": "46 RARIDADES"},
    "en": {"mining": "MINE  HATCH  EVOLVE", "forge": "FORGE THE WORD", "forge2": "46 RARITIES"},
}

GOLD_TOP = (255, 230, 90)
GOLD_BOTTOM = (255, 140, 30)
INK = (28, 16, 48)


def font(size: int) -> ImageFont.FreeTypeFont:
    if not FONT.exists():
        FONT.parent.mkdir(parents=True, exist_ok=True)
        urllib.request.urlretrieve(FONT_URL, FONT)
    return ImageFont.truetype(str(FONT), size)


def cover(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    """Scale to fill `size`, cropping the overflow (centre crop)."""
    w, h = image.size
    scale = max(size[0] / w, size[1] / h)
    image = image.resize((round(w * scale), round(h * scale)), Image.LANCZOS)
    left = (image.width - size[0]) // 2
    top = (image.height - size[1]) // 2
    return image.crop((left, top, left + size[0], top + size[1]))


def gradient_text(text: str, f: ImageFont.FreeTypeFont, top: tuple, bottom: tuple) -> Image.Image:
    """Text filled with a stepped vertical gradient (4 bands, retro style)."""
    bbox = f.getbbox(text)
    w, h = bbox[2] - bbox[0], bbox[3] - bbox[1]
    mask = Image.new("L", (w, h))
    ImageDraw.Draw(mask).text((-bbox[0], -bbox[1]), text, font=f, fill=255)
    fill = Image.new("RGBA", (w, h))
    bands = 4
    draw = ImageDraw.Draw(fill)
    for i in range(bands):
        t = i / (bands - 1)
        color = tuple(round(top[c] + (bottom[c] - top[c]) * t) for c in range(3)) + (255,)
        draw.rectangle((0, h * i // bands, w, h * (i + 1) // bands), fill=color)
    fill.putalpha(mask)
    return fill


def stamp(canvas: Image.Image, glyphs: Image.Image, xy: tuple[int, int], outline: int, shadow: int) -> None:
    """Paste text with a chunky square outline and a hard drop shadow."""
    alpha = glyphs.getchannel("A")
    pad = outline + shadow
    big = Image.new("L", (glyphs.width + pad * 2, glyphs.height + pad * 2))
    big.paste(alpha, (pad, pad))
    ring = big.filter(ImageFilter.MaxFilter(outline * 2 + 1))  # square dilation = pixel outline
    x, y = xy[0] - pad, xy[1] - pad
    shadow_layer = Image.new("RGBA", big.size, (0, 0, 0, 0))
    shadow_layer.putalpha(ring.point(lambda v: 150 if v else 0))
    canvas.alpha_composite(shadow_layer, (x + shadow, y + shadow))
    ink = Image.new("RGBA", big.size, INK + (255,))
    ink.putalpha(ring)
    canvas.alpha_composite(ink, (x, y))
    canvas.alpha_composite(glyphs, xy)


def title_block(canvas: Image.Image, lines: list[tuple[str, int, tuple, tuple]], anchor_x: float, top: int, align: str) -> None:
    y = top
    for text, size, c1, c2 in lines:
        glyphs = gradient_text(text, font(size), c1, c2)
        if align == "center":
            x = round(anchor_x - glyphs.width / 2)
        elif align == "right":
            x = round(anchor_x - glyphs.width)
        else:
            x = round(anchor_x)
        outline = max(4, size // 9)
        stamp(canvas, glyphs, (x, y), outline, outline + 2)
        y += glyphs.height + outline * 2 + size // 3


def vignette(canvas: Image.Image, side: str, strength: int = 150) -> None:
    """Darken one side so the title reads over busy art."""
    w, h = canvas.size
    grad = Image.new("L", (w, 1))
    for x in range(w):
        t = x / w if side == "right" else 1 - x / w
        grad.putpixel((x, 0), round(max(0.0, (t - 0.45) / 0.55) ** 1.6 * strength))
    shade = Image.new("RGBA", (w, h), (12, 6, 30, 0))
    shade.putalpha(grad.resize((w, h)))
    canvas.alpha_composite(shade)


def find_raw(stem: str) -> Path | None:
    for ext in (".png", ".jpg", ".webp"):
        if (RAW / f"{stem}{ext}").exists():
            return RAW / f"{stem}{ext}"
    return None


def build_icon() -> list[Path]:
    src = find_raw("icon_raw")
    if src is None:
        return []
    base = cover(Image.open(src).convert("RGBA"), (1024, 1024))
    path = OUT / "icon_512.png"  # Roblox game icons are 512x512
    base.resize((512, 512), Image.LANCZOS).save(path, optimize=True)
    return [path]


def build_thumb(name: str, side: str, lines: list[tuple[str, int, tuple, tuple]]) -> list[Path]:
    src = find_raw(f"thumb_{name}_raw")
    if src is None:
        return []
    canvas = cover(Image.open(src).convert("RGBA"), (1920, 1080))
    vignette(canvas, side)
    if side == "left":
        title_block(canvas, lines, 560, 330, "center")
    else:
        title_block(canvas, lines, 1360, 330, "center")
    path = OUT / f"thumb_{name}.jpg"
    canvas.convert("RGB").save(path, quality=93, optimize=True, subsampling=0)
    return [path]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--lang", choices=sorted(TAGLINES), default="pt")
    args = parser.parse_args()
    tag = TAGLINES[args.lang]
    white, cyan = (255, 255, 255), (120, 230, 255)
    pink, violet = (255, 140, 230), (160, 110, 255)
    outputs = build_icon()
    outputs += build_thumb(
        "mining",
        "left",
        [("PIXEL", 120, GOLD_TOP, GOLD_BOTTOM), ("MINES", 120, GOLD_TOP, GOLD_BOTTOM), (tag["mining"], 34, white, cyan)],
    )
    outputs += build_thumb(
        "forge",
        "right",
        [
            ("PIXEL", 110, GOLD_TOP, GOLD_BOTTOM),
            ("MINES", 110, GOLD_TOP, GOLD_BOTTOM),
            (tag["forge"], 40, white, cyan),
            (tag["forge2"], 40, pink, violet),
        ],
    )
    if not outputs:
        raise SystemExit(f"no key art found in {RAW.relative_to(ROOT)}")
    for path in outputs:
        print("wrote", path.relative_to(ROOT))


if __name__ == "__main__":
    main()
