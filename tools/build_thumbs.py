#!/usr/bin/env python3
"""Game icon (512x512) and thumbnails (1920x1080) from build/art cut-outs.

Run tools/blender/render_art.py first. Writes assets/art/icon_512.png and
assets/art/thumb_*.png. Every number shown is true in the game's config.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
ART, OUT = ROOT / "build" / "art", ROOT / "assets" / "art"
FONT = "C:/Windows/Fonts/ariblk.ttf"
INK = (24, 20, 37)


def lerp(a, b, t):
    return tuple(int(x + (y - x) * t) for x, y in zip(a, b))


def backdrop(w, h, top, bottom, ground=None, center=(0.5, 0.45), rays=16, ray=46):
    img = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(img)
    for y in range(h):
        d.line([(0, y), (w, y)], fill=lerp(top, bottom, y / h))
    burst = Image.new("L", (w, h), 0)
    b = ImageDraw.Draw(burst)
    cx, cy, far = w * center[0], h * center[1], w * 1.5
    for i in range(rays):
        a, s = i / rays * math.tau, math.tau / rays / 4
        b.polygon([(cx, cy), (cx + math.cos(a - s) * far, cy + math.sin(a - s) * far), (cx + math.cos(a + s) * far, cy + math.sin(a + s) * far)], fill=ray)
    img.paste((255, 255, 255), (0, 0), burst.filter(ImageFilter.GaussianBlur(3)))
    if ground:  # studded floor in perspective
        d = ImageDraw.Draw(img)
        y0 = int(h * 0.74)
        d.rectangle([0, y0, w, h], fill=ground)
        rows = 9
        for r in range(rows):
            a, c = y0 + (h - y0) * (r / rows) ** 1.6, y0 + (h - y0) * ((r + 1) / rows) ** 1.6
            step = 60 + r * 26
            for k in range(-2, int(w / step) + 3):
                x = w / 2 + (k - w / step / 2) * step
                e = step * 0.3
                d.ellipse([x - e, a + (c - a) * 0.2, x + e, a + (c - a) * 0.8], fill=lerp(ground, (255, 255, 255), 0.13))
        d.rectangle([0, y0, w, y0 + 10], fill=lerp(ground, (255, 255, 255), 0.35))
    return img.convert("RGBA")


def cut(name, height, flip=False, dark=False):
    im = Image.open(ART / f"{name}.png").convert("RGBA")
    im = im.crop(im.getchannel("A").getbbox())
    im = im.resize((max(1, round(im.width * height / im.height)), height), Image.LANCZOS)
    if flip:
        im = im.transpose(Image.FLIP_LEFT_RIGHT)
    if dark:
        shade = Image.new("RGBA", im.size, (20, 14, 40, 255))
        shade.putalpha(im.getchannel("A"))
        im = shade
    return im


def stick(img, im, cx, bottom, edge=9, glow=None, shadow=True):
    """Sticker look: white rim, soft floor shadow, optional glow."""
    x, y, pad = round(cx - im.width / 2), round(bottom - im.height), 90
    alpha = Image.new("L", (im.width + pad * 2, im.height + pad * 2), 0)
    alpha.paste(im.getchannel("A"), (pad, pad))
    if shadow:
        s = Image.new("L", img.size, 0)
        ImageDraw.Draw(s).ellipse([cx - im.width * 0.42, bottom - im.height * 0.05, cx + im.width * 0.42, bottom + im.height * 0.04], fill=120)
        img.paste(INK, (0, 0), s.filter(ImageFilter.GaussianBlur(12)))
    if glow:
        g = alpha.filter(ImageFilter.GaussianBlur(38)).point(lambda v: min(255, int(v * 1.7)))
        img.paste(glow, (x - pad, y - pad), g)
    small = alpha.filter(ImageFilter.GaussianBlur(edge * 0.6)).point(lambda v: 255 if v > 22 else 0).filter(ImageFilter.GaussianBlur(1))
    img.paste((255, 255, 255), (x - pad, y - pad), small)
    img.alpha_composite(im, (max(0, x), max(0, y)), (max(0, -x), max(0, -y)))


def text(img, words, cx, cy, size, fill, edge=None, angle=0):
    font = ImageFont.truetype(FONT, size)
    edge = edge or max(6, size // 9)
    box = font.getbbox(words, stroke_width=edge)
    w, h = box[2] - box[0] + 40, box[3] - box[1] + 40
    layer = Image.new("RGBA", (w, h + size // 10), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    at = (20 - box[0], 20 - box[1])
    d.text((at[0], at[1] + size // 12), words, font=font, fill=INK, stroke_width=edge, stroke_fill=INK)
    d.text(at, words, font=font, fill=(255, 255, 255), stroke_width=edge, stroke_fill=INK)
    mask = Image.new("L", layer.size, 0)
    ImageDraw.Draw(mask).text(at, words, font=font, fill=255)
    paint = Image.new("RGB", layer.size)
    p = ImageDraw.Draw(paint)
    for i in range(layer.height):
        p.line([(0, i), (layer.width, i)], fill=lerp(fill[0], fill[1], i / layer.height))
    layer.paste(paint, (0, 0), mask)
    layer = layer.rotate(angle, expand=True, resample=Image.BICUBIC)
    img.alpha_composite(layer, (max(0, round(cx - layer.width / 2)), max(0, round(cy - layer.height / 2))))


def arrow(img, start, bend, end, color=(255, 50, 50), width=40):
    pts = []
    for i in range(41):
        t = i / 40
        pts.append(tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * b + t * t * c for a, b, c in zip(start, bend, end)))
    a = math.atan2(end[1] - bend[1], end[0] - bend[0])
    tip = (end[0] + math.cos(a) * width * 1.6, end[1] + math.sin(a) * width * 1.6)
    head = [tip] + [(end[0] + math.cos(a + s) * width * 1.5, end[1] + math.sin(a + s) * width * 1.5) for s in (1.9, -1.9)]
    d = ImageDraw.Draw(img)
    for c, grow in ((INK, 12), ((255, 255, 255), 6), (color, 0)):
        for x, y in pts:
            r = width / 2 + grow
            d.ellipse([x - r, y - r, x + r, y + r], fill=c)
        d.polygon(head, fill=c)
        if grow:
            d.line(head + head[:2], fill=c, width=grow * 2, joint="curve")


GOLD, PINK = ((255, 246, 130), (255, 170, 20)), ((255, 170, 250), (236, 50, 190))
GREEN, WHITE = ((190, 255, 120), (40, 200, 60)), ((255, 255, 255), (200, 225, 255))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    # icon: must read at 60 px, so one idea and no text
    img = backdrop(1024, 1024, (60, 190, 255), (150, 235, 255), (86, 190, 74), (0.5, 0.42), 14, 90)
    stick(img, cut("fox", 560), 770, 980, 13)
    stick(img, cut("carry", 950), 340, 995, 13, (255, 235, 120))
    img.convert("RGB").resize((512, 512), Image.LANCZOS).save(OUT / "icon_512.png", optimize=True)

    img = backdrop(1920, 1080, (50, 170, 250), (170, 235, 255), (86, 190, 74), (0.68, 0.5))
    stick(img, cut("bunny", 230, True), 760, 960)
    stick(img, cut("swing", 520), 420, 1000)
    stick(img, cut("fox", 860), 1370, 1020, 12, (255, 240, 150))
    text(img, "HUGE PETS!", 560, 150, 150, PINK, angle=3)
    text(img, "x5 POWER", 500, 320, 110, GREEN, angle=3)
    arrow(img, (790, 380), (900, 290), (1040, 300))
    img.convert("RGB").save(OUT / "thumb_huge.png", optimize=True)

    img = backdrop(1920, 1080, (46, 20, 96), (150, 60, 190), None, (0.66, 0.5), 18, 60)
    stick(img, cut("unique", 800, dark=True), 1420, 1020, 10, (255, 220, 90), False)
    text(img, "?", 1450, 640, 310, GOLD)
    stick(img, cut("swing", 480), 330, 1020, 9, None, False)
    text(img, "ONLY 1 PLAYER", 520, 150, 112, WHITE)
    text(img, "CAN OWN IT", 500, 300, 130, GOLD)
    arrow(img, (640, 440), (800, 390), (915, 520))
    img.convert("RGB").save(OUT / "thumb_unique.png", optimize=True)

    img = backdrop(1920, 1080, (255, 150, 70), (255, 225, 150), (150, 100, 62), (0.65, 0.55), 18, 60)
    stick(img, cut("ores", 500), 1190, 980, 11, (150, 255, 170))
    stick(img, cut("swing", 800), 340, 1030, 11)
    text(img, "MINE RARE ORES!", 1170, 150, 122, GREEN, angle=-2)
    text(img, "8 WORLDS", 1200, 320, 104, GOLD, angle=-2)
    img.convert("RGB").save(OUT / "thumb_ores.png", optimize=True)

    img = backdrop(1920, 1080, (40, 120, 240), (150, 220, 255), (86, 190, 74), (0.3, 0.45))
    stick(img, cut("dragon", 640), 1400, 1000, 11, (200, 120, 255))
    stick(img, cut("carry", 1000), 480, 1040, 11, (255, 235, 120))
    text(img, "89 PETS", 1330, 140, 150, GOLD, angle=-3)
    text(img, "COLLECT THEM!", 1330, 300, 116, WHITE, angle=-3)
    img.convert("RGB").save(OUT / "thumb_pets.png", optimize=True)
    print("ok")


if __name__ == "__main__":
    main()
