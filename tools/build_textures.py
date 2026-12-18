#!/usr/bin/env python3
"""Pixel-art texture generator for Pixel Mines.

Reads build/config.json (run `lune run tools/dump_config` first) so every
colour comes from the game's own configs, and writes:

  assets/textures/studs.png         classic studs, 2 x 2 per tile (smooth, tileable)
  assets/textures/inlet.png         the matching inlets for bottom faces
  assets/textures/spawn_star.png    our own spawn mark (decal)
  assets/textures/ore_<id>.png      48 ore faces, detail grows with rarity
  docs/img/textures.png             contact sheet for review

Ore textures are drawn at 16x16 (true pixel art) and upscaled with nearest
neighbour to 256x256 so Roblox's bilinear filtering keeps them crisp. They
are RGBA overlays: transparent pixels let the part colour (and its per-cell
shade variation) show through, so one texture works for every shade.

Deterministic: the same config always produces byte-identical files.
"""
from __future__ import annotations

import colorsys
import json
import math
import random
import zlib
from pathlib import Path

import numpy as np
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


# ── classic brick surfaces ───────────────────────────────────────────────
# Smooth (not pixelated) overlays drawn 4x larger and downsampled, so the
# edges are antialiased. Light comes from the top left. Transparent where the
# plastic is flat, so the part colour shows through.

HI = 1024  # supersampled canvas
SMOOTH = 256  # exported size: 2 x 2 studs, StudsPerTile = 2 in Voxel.studs


def _disc_mask(size: int, cx: float, cy: float, radius: float):
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    return np.hypot(x - cx, y - cy) <= radius, x - cx, y - cy


def _export_smooth(rgba, path: Path) -> Image.Image:
    img = Image.fromarray(np.clip(rgba, 0, 255).astype("uint8"), "RGBA")
    img = img.resize((SMOOTH, SMOOTH), Image.LANCZOS)
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)
    return img


def _paint(rgba, mask, color: RGB, alpha) -> None:
    """Alpha-composite `color` with per-pixel `alpha` (0..255) where mask is set."""
    a = np.where(mask, alpha, 0).astype(np.float32) / 255.0
    base_a = rgba[..., 3] / 255.0
    out_a = a + base_a * (1 - a)
    for i, ch in enumerate(color):
        num = ch * a + rgba[..., i] * base_a * (1 - a)
        rgba[..., i] = np.where(out_a > 0, num / np.maximum(out_a, 1e-6), 0)
    rgba[..., 3] = out_a * 255


def stud_overlay(inlet: bool) -> np.ndarray:
    rgba = np.zeros((HI, HI, 4), np.float32)
    cell = HI // 2
    radius = cell * 0.3  # a stud is a bit over half a stud wide
    for cx in (cell * 0.5, cell * 1.5):
        for cy in (cell * 0.5, cell * 1.5):
            disc, dx, dy = _disc_mask(HI, cx, cy, radius)
            if not inlet:
                # soft drop shadow towards the bottom right, outside the stud
                shadow, _, _ = _disc_mask(HI, cx + radius * 0.14, cy + radius * 0.18, radius * 1.04)
                _paint(rgba, shadow & ~disc, (0, 0, 0), 75)
            # lighting term along the light direction (top-left = negative x/y)
            lit = -(dx + dy) / (radius * 1.414)
            rim = np.hypot(dx, dy) / radius  # 0 centre .. 1 edge
            edge = np.clip((rim - 0.72) / 0.28, 0, 1)  # bevel ring
            if inlet:
                lit = -lit  # a hole: the far wall catches the light
                _paint(rgba, disc, (0, 0, 0), 60)
            top = np.clip(lit, 0, 1) * edge * 170
            low = np.clip(-lit, 0, 1) * edge * 150
            _paint(rgba, disc, (255, 255, 255), top)
            _paint(rgba, disc, (0, 0, 0), low)
            if not inlet:
                cap = (0.35 + 0.65 * np.clip(lit + 0.3, 0, 1)) * (rim < 0.74) * 38
                _paint(rgba, disc, (255, 255, 255), cap)
    return rgba


def spawn_star() -> np.ndarray:
    """Our own spawn mark: a black 10-point star inside a thin ring."""
    rgba = np.zeros((HI, HI, 4), np.float32)
    c = HI / 2
    star = Image.new("L", (HI, HI), 0)
    draw = ImageDraw.Draw(star)
    points = []
    for i in range(20):
        r = HI * (0.42 if i % 2 == 0 else 0.2)
        a = -math.pi / 2 + i * math.pi / 10
        points.append((c + math.cos(a) * r, c + math.sin(a) * r))
    draw.polygon(points, fill=255)
    draw.ellipse([c - HI * 0.47, c - HI * 0.47, c + HI * 0.47, c + HI * 0.47], outline=255, width=HI // 40)
    draw.ellipse([c - HI * 0.07, c - HI * 0.07, c + HI * 0.07, c + HI * 0.07], fill=0)  # hollow centre
    mask = np.asarray(star) > 0
    _paint(rgba, mask, (27, 24, 30), 255)
    return rgba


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

    grey, yellow = (163, 162, 165), (245, 205, 48)
    previews.append(("studs", _export_smooth(stud_overlay(False), OUT / "studs.png"), grey))
    previews.append(("inlet", _export_smooth(stud_overlay(True), OUT / "inlet.png"), grey))
    previews.append(("spawn_star", _export_smooth(spawn_star(), OUT / "spawn_star.png"), yellow))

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
