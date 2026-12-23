#!/usr/bin/env python3
"""Pixel-art UI icons for Pixel Mines (32x32, upscaled to 256x256).

Each icon is drawn with a few aliased primitives, then an automatic ink
outline is added around every opaque shape, which gives the whole set the
same chunky 8-bit look as the in-game panels. Writes:

  assets/images/icon_<name>.png
  docs/img/icons.png   contact sheet on the UI panel colour
"""
from __future__ import annotations

import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "images"
SHEET = ROOT / "docs" / "img" / "icons.png"

N = 32
SCALE = 8
INK = (24, 20, 37, 255)
WHITE = (255, 255, 255, 255)


def c(r: int, g: int, b: int, a: int = 255) -> tuple[int, int, int, int]:
    return (r, g, b, a)


GOLD, GOLD_D, GOLD_L = c(255, 205, 50), c(200, 140, 30), c(255, 240, 150)
GEM, GEM_D, GEM_L = c(90, 220, 255), c(40, 140, 210), c(200, 250, 255)
PURPLE, PURPLE_D, PURPLE_L = c(170, 90, 255), c(100, 40, 170), c(215, 170, 255)
GREEN, GREEN_D, GREEN_L = c(80, 214, 96), c(40, 140, 60), c(170, 245, 160)
RED, RED_D, RED_L = c(240, 70, 80), c(150, 30, 46), c(255, 150, 150)
BROWN, BROWN_D, BROWN_L = c(150, 96, 52), c(100, 60, 30), c(200, 140, 80)
GREY, GREY_D, GREY_L = c(150, 150, 165), c(90, 90, 105), c(210, 210, 220)
PINK, PINK_D = c(255, 100, 190), c(180, 50, 130)
ORANGE, ORANGE_D = c(255, 150, 40), c(180, 90, 20)
PAPER, PAPER_D = c(255, 244, 214), c(215, 190, 140)
TEAL, TEAL_D, TEAL_L = c(80, 200, 180), c(40, 120, 110), c(150, 255, 230)


class Icon:
    def __init__(self) -> None:
        self.img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def ellipse(self, box, fill):
        self.d.ellipse(box, fill=fill)

    def rect(self, box, fill):
        self.d.rectangle(box, fill=fill)

    def poly(self, pts, fill):
        self.d.polygon(pts, fill=fill)

    def line(self, pts, fill, width=1):
        self.d.line(pts, fill=fill, width=width)

    def px(self, x, y, fill):
        if 0 <= x < N and 0 <= y < N:
            self.img.putpixel((x, y), fill)

    def arc(self, box, start, end, fill, width=1):
        self.d.arc(box, start, end, fill=fill, width=width)

    def outlined(self) -> Image.Image:
        """Adds a 1px ink outline around every opaque pixel."""
        src = self.img
        out = src.copy()
        for y in range(N):
            for x in range(N):
                if src.getpixel((x, y))[3] == 0:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < N and 0 <= ny < N and src.getpixel((nx, ny))[3] > 0:
                            out.putpixel((x, y), INK)
                            break
        return out


def coin(i: Icon):
    i.ellipse((4, 4, 27, 27), GOLD_D)
    i.ellipse((4, 3, 27, 25), GOLD)
    i.ellipse((8, 7, 23, 21), GOLD_D)
    i.ellipse((9, 7, 23, 20), GOLD)
    i.rect((15, 9, 16, 18), GOLD_D)  # embossed bar
    i.arc((6, 5, 25, 23), 190, 250, GOLD_L, 2)


def gem(i: Icon):
    i.poly([(8, 9), (24, 9), (29, 14), (16, 29), (3, 14)], GEM)
    i.poly([(8, 9), (24, 9), (21, 14), (11, 14)], GEM_L)
    i.poly([(3, 14), (11, 14), (16, 29)], GEM_D)
    i.poly([(21, 14), (29, 14), (16, 29)], c(60, 180, 235))
    i.px(10, 11, WHITE)
    i.px(11, 11, WHITE)


def rebirth(i: Icon):
    i.arc((5, 5, 26, 26), 200, 340, PURPLE, 4)
    i.arc((5, 5, 26, 26), 20, 160, PURPLE, 4)
    i.poly([(24, 3), (29, 11), (20, 11)], PURPLE_L)  # arrow heads
    i.poly([(7, 28), (2, 20), (11, 20)], PURPLE_L)
    i.ellipse((13, 13, 18, 18), PURPLE_D)


def bag(i: Icon):
    i.rect((8, 3, 23, 7), BROWN_D)  # handle loop
    i.rect((11, 4, 20, 6), (0, 0, 0, 0))
    i.rect((6, 8, 25, 28), BROWN)
    i.rect((6, 8, 25, 14), BROWN_L)  # flap
    i.rect((14, 12, 17, 16), GOLD)  # buckle
    i.rect((8, 18, 23, 26), BROWN_D)  # pocket
    i.rect((9, 19, 22, 25), BROWN)


def paw(i: Icon):
    for box in ((4, 9, 10, 16), (10, 4, 16, 11), (16, 4, 22, 11), (22, 9, 28, 16)):
        i.ellipse(box, ORANGE)
    i.ellipse((8, 14, 24, 28), ORANGE)
    i.ellipse((11, 17, 21, 25), c(255, 190, 120))


def pickaxe(i: Icon):
    i.line([(8, 27), (22, 9)], BROWN, 3)
    i.line([(9, 27), (23, 9)], BROWN_D, 1)
    i.poly([(6, 9), (14, 4), (22, 4), (29, 10), (26, 12), (20, 8), (14, 8), (8, 12)], GREY)
    i.poly([(14, 4), (22, 4), (24, 6), (14, 6)], GREY_L)
    i.px(26, 11, GREY_D)
    i.px(7, 11, GREY_D)


def forge(i: Icon):
    i.rect((9, 7, 22, 15), PAPER)  # letter tile
    i.rect((9, 13, 22, 15), PAPER_D)
    i.line([(13, 13), (15, 8), (17, 8), (19, 13)], PINK_D, 1)  # "A"
    i.line([(14, 11), (18, 11)], PINK_D, 1)
    i.poly([(3, 17), (29, 17), (25, 21), (7, 21)], GREY)  # anvil
    i.rect((11, 21, 21, 24), GREY_D)
    i.rect((7, 25, 25, 28), GREY)
    i.line([(4, 17), (28, 17)], GREY_L, 1)


def tree(i: Icon):
    i.line([(16, 26), (16, 14)], GREEN_D, 2)
    i.line([(16, 18), (7, 9)], GREEN_D, 2)
    i.line([(16, 18), (25, 9)], GREEN_D, 2)
    for box, col in (((3, 4, 11, 12), GREEN), ((21, 4, 29, 12), GREEN), ((12, 9, 20, 17), GREEN_L), ((11, 23, 21, 30), GOLD)):
        i.ellipse(box, col)


def quest(i: Icon):
    i.rect((7, 5, 24, 27), PAPER)
    i.rect((5, 3, 26, 7), PAPER_D)  # scroll rolls
    i.rect((5, 25, 26, 29), PAPER_D)
    for y in (11, 15, 19):
        i.line([(10, y), (21, y)], BROWN, 1)
    i.px(21, 22, RED)
    i.ellipse((17, 20, 23, 26), RED)  # wax seal


def gift(i: Icon):
    i.rect((5, 13, 26, 28), RED)
    i.rect((3, 9, 28, 14), RED_L)
    i.rect((14, 9, 17, 28), GOLD)
    i.ellipse((8, 3, 15, 10), GOLD)
    i.ellipse((16, 3, 23, 10), GOLD)
    i.ellipse((10, 5, 13, 8), GOLD_D)
    i.ellipse((18, 5, 21, 8), GOLD_D)


def worldmap(i: Icon):
    i.poly([(3, 7), (11, 4), (20, 7), (28, 4), (28, 25), (20, 28), (11, 25), (3, 28)], PAPER)
    i.poly([(11, 4), (20, 7), (20, 28), (11, 25)], PAPER_D)
    for x, y in ((6, 22), (8, 19), (10, 17), (13, 15), (16, 14), (19, 12)):
        i.px(x, y, BROWN)
    i.line([(21, 8), (25, 12)], RED, 2)
    i.line([(25, 8), (21, 12)], RED, 2)


def rune(i: Icon):
    i.poly([(8, 4), (24, 4), (27, 9), (27, 28), (5, 28), (5, 9)], TEAL_D)
    i.poly([(8, 4), (24, 4), (27, 9), (5, 9)], TEAL)
    i.line([(16, 11), (16, 25)], TEAL_L, 2)  # glyph
    i.line([(16, 13), (22, 17)], TEAL_L, 2)
    i.line([(16, 18), (10, 22)], TEAL_L, 2)


def book(i: Icon):
    """Book of Findings: leather tome with a glowing rune."""
    i.poly([(8, 3), (26, 3), (26, 25), (8, 25), (5, 27), (5, 6)], BROWN_D)  # back cover + spine
    i.rect((8, 23, 26, 28), PAPER)  # page block
    i.line([(8, 25), (26, 25)], PAPER_D)
    i.line([(8, 27), (26, 27)], PAPER_D)
    i.rect((5, 28, 26, 29), BROWN_D)
    i.rect((9, 3, 26, 23), BROWN)  # front cover
    i.rect((9, 3, 10, 23), BROWN_L)
    for x, y in ((24, 3), (24, 21)):
        i.rect((x, y, 26, y + 2), GOLD)  # corners
    i.poly([(18, 6), (23, 13), (18, 20), (13, 13)], GOLD)
    i.poly([(18, 8), (21, 13), (18, 18), (15, 13)], TEAL)
    i.line([(18, 10), (18, 16)], WHITE)
    i.poly([(20, 23), (23, 23), (23, 30), (21, 28), (20, 30)], RED)  # ribbon


def store(i: Icon):
    i.arc((10, 2, 21, 14), 180, 360, GREEN_D, 2)  # handles
    i.poly([(5, 9), (26, 9), (28, 29), (3, 29)], GREEN)
    i.poly([(5, 9), (26, 9), (26, 12), (5, 12)], GREEN_L)
    star = []
    for k in range(10):
        r = 7 if k % 2 == 0 else 3
        a = -math.pi / 2 + k * math.pi / 5
        star.append((15.5 + r * math.cos(a), 20 + r * math.sin(a)))
    i.poly(star, GOLD)


def settings(i: Icon):
    for k in range(8):
        a = k * math.pi / 4
        x, y = 16 + 11 * math.cos(a), 16 + 11 * math.sin(a)
        i.rect((x - 3, y - 3, x + 2, y + 2), GREY)
    i.ellipse((6, 6, 26, 26), GREY)
    i.ellipse((7, 6, 25, 23), GREY_L)
    i.ellipse((11, 11, 21, 21), GREY_D)
    i.ellipse((13, 13, 19, 19), (0, 0, 0, 0))


def vip(i: Icon):
    i.poly([(3, 11), (10, 17), (16, 6), (22, 17), (29, 11), (26, 25), (6, 25)], GOLD)
    i.rect((6, 24, 26, 28), GOLD_D)
    for x, col in ((9, RED), (16, GEM), (23, GREEN)):
        i.ellipse((x - 2, 24, x + 1, 27), col)
    for x, y in ((3, 11), (16, 6), (29, 11)):
        i.ellipse((x - 2, y - 2, x + 1, y + 1), GOLD_L)


def clover(i: Icon):
    i.line([(16, 17), (20, 29)], GREEN_D, 2)
    for box in ((6, 4, 16, 14), (16, 4, 26, 14), (6, 14, 16, 24), (16, 14, 26, 24)):
        i.ellipse(box, GREEN)
    i.ellipse((8, 6, 13, 10), GREEN_L)
    i.ellipse((13, 12, 19, 18), GREEN_D)


def egg(i: Icon):
    i.ellipse((7, 3, 25, 29), c(250, 245, 230))
    i.ellipse((14, 21, 25, 29), c(220, 210, 190))
    for x, y in ((11, 10), (19, 14), (13, 19), (20, 7)):
        i.ellipse((x - 2, y - 2, x + 2, y + 2), ORANGE)
    i.px(11, 6, WHITE)


def sell(i: Icon):
    i.ellipse((5, 10, 27, 30), BROWN_L)  # money sack
    i.poly([(11, 5), (21, 5), (18, 11), (14, 11)], BROWN_L)
    i.rect((12, 10, 20, 12), BROWN_D)  # tie
    i.line([(16, 15), (16, 26)], GOLD_D, 2)  # "$"
    i.arc((11, 15, 20, 21), 90, 330, GOLD_D, 2)
    i.arc((12, 20, 21, 26), 270, 150, GOLD_D, 2)


def chest(i: Icon):
    i.rect((4, 14, 27, 28), BROWN)
    i.ellipse((4, 6, 27, 20), BROWN_L)
    i.rect((4, 13, 27, 15), GOLD_D)
    i.rect((4, 13, 6, 28), GOLD)
    i.rect((25, 13, 27, 28), GOLD)
    i.rect((14, 12, 17, 18), GOLD)
    i.px(15, 15, INK)


def potion(i: Icon):
    i.rect((13, 3, 18, 7), BROWN)  # cork
    i.rect((12, 7, 19, 11), c(200, 230, 255))
    i.ellipse((5, 10, 26, 30), c(200, 230, 255))
    i.ellipse((6, 16, 25, 29), PINK)
    i.ellipse((8, 18, 13, 22), c(255, 180, 230))
    i.px(9, 13, WHITE)


ICONS = {
    "coin": coin,
    "gem": gem,
    "rebirth": rebirth,
    "bag": bag,
    "paw": paw,
    "pickaxe": pickaxe,
    "forge": forge,
    "tree": tree,
    "quest": quest,
    "gift": gift,
    "map": worldmap,
    "rune": rune,
    "book": book,
    "store": store,
    "settings": settings,
    "vip": vip,
    "clover": clover,
    "egg": egg,
    "sell": sell,
    "chest": chest,
    "potion": potion,
}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    rendered = []
    for name, draw in ICONS.items():
        icon = Icon()
        draw(icon)
        img = icon.outlined().resize((N * SCALE, N * SCALE), Image.NEAREST)
        img.save(OUT / f"icon_{name}.png", optimize=True)
        rendered.append(img)
    cell = 96
    cols = 10
    rows = (len(rendered) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell, rows * cell), (58, 46, 92, 255))
    for k, img in enumerate(rendered):
        sheet.alpha_composite(img.resize((cell - 16, cell - 16), Image.NEAREST), ((k % cols) * cell + 8, (k // cols) * cell + 8))
    SHEET.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(SHEET, optimize=True)
    print(f"wrote {len(rendered)} icons to {OUT.relative_to(ROOT)} and {SHEET.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
