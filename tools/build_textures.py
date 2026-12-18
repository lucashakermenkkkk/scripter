#!/usr/bin/env python3
"""Pixel-art texture generator for Pixel Mines.

Reads build/config.json (run `lune run tools/dump_config` first) so every
colour comes from the game's own configs, and writes:

  assets/textures/top_<zone>.png    grass/sand/snow... overlays (tileable)
  assets/textures/side_<zone>.png   dirt band strata (tileable)
  assets/textures/ore_<id>.png      48 ore faces, detail grows with rarity
  docs/img/textures.png             contact sheet for review

Textures are drawn at 16x16 (true pixel art) and upscaled with nearest
neighbour to 256x256 so Roblox's bilinear filtering keeps them crisp. They
are RGBA overlays: transparent pixels let the part colour (and its per-cell
shade variation) show through, so one texture works for every shade.

Deterministic: the same config always produces byte-identical files.
"""
from __future__ import annotations

import colorsys
import json
import random
import zlib
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
CONFIG = ROOT / "build" / "config.json"
OUT = ROOT / "assets" / "textures"
SHEET = ROOT / "docs" / "img" / "textures.png"

ART = 16
SCALE = 16  # 16 * 16 = 256 px
INK = (24, 20, 37)

RGB = tuple[int, int, int]
RGBA = tuple[int, int, int, int]


def rng_for(key: str) -> random.Random:
    return random.Random(zlib.crc32(key.encode()))


def shade(c: RGB, f: float) -> RGB:
    return tuple(max(0, min(255, round(v * f))) for v in c)  # type: ignore[return-value]


def mix(a: RGB, b: RGB, t: float) -> RGB:
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))  # type: ignore[return-value]


def hue_shift(c: RGB, dh: float, ds: float = 0.0, dv: float = 0.0) -> RGB:
    h, s, v = colorsys.rgb_to_hsv(*(x / 255 for x in c))
    h = (h + dh) % 1
    s = max(0, min(1, s + ds))
    v = max(0, min(1, v + dv))
    return tuple(round(x * 255) for x in colorsys.hsv_to_rgb(h, s, v))  # type: ignore[return-value]


class Canvas:
    """16x16 RGBA canvas with wrap-around plotting (seamless tiling)."""

    def __init__(self, fill: RGBA = (0, 0, 0, 0)) -> None:
        self.img = Image.new("RGBA", (ART, ART), fill)
        self.px = self.img.load()

    def set(self, x: int, y: int, color: RGB, alpha: int = 255) -> None:
        self.px[x % ART, y % ART] = (*color, alpha)

    def get_alpha(self, x: int, y: int) -> int:
        return self.px[x % ART, y % ART][3]

    def line(self, pts: list[tuple[int, int]], color: RGB, alpha: int = 255) -> None:
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            steps = max(abs(x1 - x0), abs(y1 - y0), 1)
            for i in range(steps + 1):
                t = i / steps
                self.set(round(x0 + (x1 - x0) * t), round(y0 + (y1 - y0) * t), color, alpha)

    def export(self, path: Path) -> Image.Image:
        big = self.img.resize((ART * SCALE, ART * SCALE), Image.NEAREST)
        path.parent.mkdir(parents=True, exist_ok=True)
        big.save(path, optimize=True)
        return big


# ── top overlays per biome ───────────────────────────────────────────────


def top_grass(c: Canvas, r: random.Random, t: dict) -> None:
    g = tuple(t["ground"])
    for _ in range(34):
        x, y = r.randrange(ART), r.randrange(ART)
        c.set(x, y, shade(g, 1.25), 200)
        c.set(x, y + 1, shade(g, 0.78), 170)
    flowers = [(255, 240, 120), (255, 140, 190), (255, 255, 255), (140, 200, 255)]
    for _ in range(3):
        x, y = r.randrange(ART), r.randrange(ART)
        col = r.choice(flowers)
        c.set(x, y, col, 255)
        c.set(x + 1, y, shade(col, 0.8), 230)


def top_sand(c: Canvas, r: random.Random, t: dict) -> None:
    g = tuple(t["ground"])
    for _ in range(40):
        c.set(r.randrange(ART), r.randrange(ART), shade(g, r.choice([0.85, 1.15])), 150)
    # wind ripples
    for row in range(2, ART, 5):
        off = r.randrange(ART)
        c.line([(off, row), (off + 5, row), (off + 7, row + 1)], shade(g, 0.8), 140)
    for _ in range(2):
        x, y = r.randrange(ART), r.randrange(ART)
        c.set(x, y, (120, 96, 70), 230)  # pebble


def top_snow(c: Canvas, r: random.Random, t: dict) -> None:
    for _ in range(26):
        c.set(r.randrange(ART), r.randrange(ART), (255, 255, 255), 210)
    for _ in range(14):
        c.set(r.randrange(ART), r.randrange(ART), (180, 210, 240), 150)
    for _ in range(3):
        x, y = r.randrange(ART), r.randrange(ART)
        for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
            c.set(x + dx, y + dy, (225, 245, 255), 255 if (dx, dy) == (0, 0) else 170)


def top_basalt(c: Canvas, r: random.Random, t: dict) -> None:
    g = tuple(t["ground"])
    glow = (255, 140, 40)
    for _ in range(30):
        c.set(r.randrange(ART), r.randrange(ART), shade(g, r.choice([0.7, 1.3])), 160)
    for _ in range(2):  # glowing cracks that wrap around the tile
        x, y = r.randrange(ART), r.randrange(ART)
        pts = [(x, y)]
        for _ in range(5):
            x += r.choice([-1, 0, 1, 2])
            y += r.choice([1, 2])
            pts.append((x, y))
        c.line(pts, glow, 255)
        for px, py in pts[1:-1]:
            c.set(px + 1, py, (255, 220, 120), 200)


def top_cosmic(c: Canvas, r: random.Random, t: dict) -> None:
    g = tuple(t["ground"])
    for _ in range(26):
        c.set(r.randrange(ART), r.randrange(ART), shade(g, r.choice([0.7, 1.3])), 150)
    for _ in range(4):
        x, y = r.randrange(ART), r.randrange(ART)
        star = r.choice([(255, 255, 255), (255, 220, 255), (170, 230, 255)])
        c.set(x, y, star, 255)
        if r.random() < 0.5:
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                c.set(x + dx, y + dy, star, 110)


def top_crystal(c: Canvas, r: random.Random, t: dict) -> None:
    g = tuple(t["ground"])
    accent = tuple(t["accent"])
    for _ in range(20):
        c.set(r.randrange(ART), r.randrange(ART), shade(g, 1.2), 140)
    for _ in range(3):  # little diamond facets
        x, y = r.randrange(ART), r.randrange(ART)
        for dx, dy, f in ((0, -1, 1.5), (-1, 0, 1.1), (1, 0, 0.8), (0, 1, 0.6), (0, 0, 1.25)):
            c.set(x + dx, y + dy, shade(accent, f), 230)


def top_marble(c: Canvas, r: random.Random, t: dict) -> None:
    g = tuple(t["ground"])
    vein = mix(g, (150, 140, 170), 0.5)
    for _ in range(2):
        x, y = r.randrange(ART), r.randrange(ART)
        pts = [(x, y)]
        for _ in range(9):
            x += r.choice([1, 2])
            y += r.choice([-1, 0, 1])
            pts.append((x, y))
        c.line(pts, vein, 150)
    for _ in range(10):
        c.set(r.randrange(ART), r.randrange(ART), (255, 250, 235), 160)
    # gold flecks: it is Olympus after all
    for _ in range(2):
        c.set(r.randrange(ART), r.randrange(ART), (255, 210, 80), 230)


def top_glitch(c: Canvas, r: random.Random, t: dict) -> None:
    accent = tuple(t["accent"])
    for _ in range(4):  # scanline fragments
        y = r.randrange(ART)
        x = r.randrange(ART)
        length = r.randrange(2, 6)
        col = r.choice([accent, (255, 255, 255), hue_shift(accent, 0.5)])
        for i in range(length):
            c.set(x + i, y, col, 200)
    for _ in range(12):
        c.set(r.randrange(ART), r.randrange(ART), (0, 0, 0), 120)
    # faint void grid
    for i in range(0, ART, 8):
        for j in range(ART):
            c.set(i, j, shade(accent, 0.6), 50)
            c.set(j, i, shade(accent, 0.6), 50)


def top_plaza(c: Canvas, r: random.Random, t: dict) -> None:
    g = tuple(t["ground"])
    for _ in range(24):
        c.set(r.randrange(ART), r.randrange(ART), shade(g, r.choice([0.85, 1.2])), 170)
    flowers = [(255, 230, 90), (255, 255, 255)]
    for _ in range(2):
        c.set(r.randrange(ART), r.randrange(ART), r.choice(flowers), 255)


TOP_STYLE = {
    "hub": top_plaza,
    "meadow": top_grass,
    "canyon": top_sand,
    "frost": top_snow,
    "magma": top_basalt,
    "cosmic": top_cosmic,
    "crystal": top_crystal,
    "olympus": top_marble,
    "apeiron": top_glitch,
}


def side_strata(c: Canvas, r: random.Random, t: dict) -> None:
    side = tuple(t["groundSide"])
    for y in range(ART):
        band = 1.0 + 0.12 * ((y // 4) % 2) - 0.06
        for x in range(ART):
            if r.random() < 0.55:
                c.set(x, y, shade(side, band + r.uniform(-0.08, 0.08)), 120)
    for _ in range(5):  # pebbles with a highlight
        x, y = r.randrange(ART), r.randrange(ART)
        stone = mix(side, (150, 150, 155), 0.55)
        c.set(x, y, stone, 255)
        c.set(x + 1, y, shade(stone, 0.75), 255)
        c.set(x, y - 1, shade(stone, 1.25), 220)
    if r.random() < 0.7:  # a root or a fossil
        x, y = r.randrange(ART), r.randrange(ART)
        c.line([(x, y), (x + 2, y + 1), (x + 3, y + 3)], shade(side, 0.6), 200)


# ── ores ─────────────────────────────────────────────────────────────────

RARITY_TIER = {"Common": 0, "Uncommon": 1, "Rare": 2, "Epic": 3, "Legendary": 4, "Mythic": 5, "Secret": 6}


def ore_texture(c: Canvas, r: random.Random, ore: dict) -> None:
    tier = RARITY_TIER.get(ore["rarity"], 0)
    base = tuple(ore["color"])
    speck = tuple(ore["speck"])
    # bevel: light top-left, dark bottom-right (classic voxel block)
    for i in range(ART):
        c.set(i, 0, shade(base, 1.35), 200)
        c.set(0, i, shade(base, 1.25), 170)
        c.set(i, ART - 1, shade(base, 0.6), 220)
        c.set(ART - 1, i, shade(base, 0.7), 200)
    # stone grain
    for _ in range(22):
        c.set(1 + r.randrange(ART - 2), 1 + r.randrange(ART - 2), shade(base, r.choice([0.85, 1.12])), 150)
    # mineral clusters: more and bigger with rarity
    clusters = 2 + tier
    for _ in range(clusters):
        cx, cy = 2 + r.randrange(ART - 4), 2 + r.randrange(ART - 4)
        size = 1 + min(tier, 3) // 2 + r.randrange(2)
        for dx in range(-size, size + 1):
            for dy in range(-size, size + 1):
                if abs(dx) + abs(dy) <= size and r.random() < 0.85:
                    f = 1.25 if dx + dy < 0 else (0.8 if dx + dy > 0 else 1.0)
                    c.set(cx + dx, cy + dy, shade(speck, f), 255)
        if tier >= 2:  # sparkle on top of the cluster
            c.set(cx - 1, cy - 1, (255, 255, 255), 230)
    if tier >= 3:  # veins
        x, y = r.randrange(2, ART - 2), 1
        pts = [(x, y)]
        while y < ART - 2:
            x = max(1, min(ART - 2, x + r.choice([-1, 0, 1])))
            y += r.choice([1, 2])
            pts.append((x, y))
        c.line(pts, shade(speck, 1.15), 210)
    if tier >= 5:  # shimmering crown pixels
        for _ in range(4):
            c.set(1 + r.randrange(ART - 2), 1 + r.randrange(ART - 2), (255, 255, 255), 255)
    if tier >= 6:  # secret ores: rainbow pixels
        for i in range(8):
            col = tuple(round(v * 255) for v in colorsys.hsv_to_rgb(i / 8, 0.7, 1.0))
            c.set(1 + r.randrange(ART - 2), 1 + r.randrange(ART - 2), col, 255)


# ── main ─────────────────────────────────────────────────────────────────


def main() -> None:
    if not CONFIG.exists():
        raise SystemExit("build/config.json missing: run `lune run tools/dump_config` first")
    config = json.loads(CONFIG.read_text())
    previews: list[tuple[str, Image.Image, RGB]] = []

    for world in config["worlds"]:
        zone, theme = world["id"], world["theme"]
        top = Canvas()
        TOP_STYLE.get(zone, top_grass)(top, rng_for("top_" + zone), theme)
        previews.append((f"top_{zone}", top.export(OUT / f"top_{zone}.png"), tuple(theme["ground"])))
        side = Canvas()
        side_strata(side, rng_for("side_" + zone), theme)
        previews.append((f"side_{zone}", side.export(OUT / f"side_{zone}.png"), tuple(theme["groundSide"])))

    for ore in config["ores"]:
        canvas = Canvas()
        ore_texture(canvas, rng_for(ore["texture"]), ore)
        previews.append((ore["texture"], canvas.export(OUT / f"{ore['texture']}.png"), tuple(ore["color"])))

    # Contact sheet: each overlay composited on its part colour, 2x2 tiled
    # to prove seamless tiling.
    cell = 96
    cols = 12
    rows = (len(previews) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * cell), INK)
    for i, (_, img, base) in enumerate(previews):
        small = img.resize((cell // 2, cell // 2), Image.NEAREST)
        tile = Image.new("RGBA", (cell, cell), (*base, 255))
        for ox in (0, cell // 2):
            for oy in (0, cell // 2):
                tile.alpha_composite(small, (ox, oy))
        sheet.paste(tile.convert("RGB"), ((i % cols) * cell, (i // cols) * cell))
    SHEET.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(SHEET, optimize=True)
    print(f"wrote {len(previews)} textures to {OUT.relative_to(ROOT)} and {SHEET.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
