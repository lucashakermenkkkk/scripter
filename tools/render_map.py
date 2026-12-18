"""Top-down render of the procedural map (build/map.json -> docs/img/*.png).

Run `lune run tools/dump_map` first. Painter's algorithm by part top height,
with light height shading so terraces and props read in the image.
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent


def render(parts, center, half, size, out, runes=None):
    scale = size / (half * 2)
    img = Image.new("RGB", (size, size), (16, 14, 30))
    draw = ImageDraw.Draw(img)
    cx, cz = center
    for p in sorted(parts, key=lambda q: q["top"]):
        pts = [((x - cx) * scale + size / 2, (z - cz) * scale + size / 2) for x, z in p["corners"]]
        if all(px < 0 or px > size for px, _ in pts) or all(py < 0 or py > size for _, py in pts):
            continue
        shade = 0.75 + min(max((p["top"] - (-20)) / 260, 0), 1) * 0.35
        r, g, b = (min(255, int(c * shade)) for c in p["color"])
        draw.polygon(pts, fill=(r, g, b), outline=None if p["neon"] else (max(r - 30, 0), max(g - 30, 0), max(b - 30, 0)))
    if runes:
        for x, z, _ in runes:
            px, py = (x - cx) * scale + size / 2, (z - cz) * scale + size / 2
            draw.rectangle([px - 4, py - 4, px + 4, py + 4], outline=(255, 60, 255), width=2)
    img.save(out)
    print("wrote", out)


def main():
    data = json.loads((ROOT / "build" / "map.json").read_text())
    out = ROOT / "docs" / "img"
    out.mkdir(parents=True, exist_ok=True)
    parts = data["parts"]
    show_runes = "--runes" in sys.argv
    runes = data["runes"] if show_runes else None
    render(parts, (0, 0), 700, 1400, out / "map_overview.png", runes)
    render(parts, (0, 0), 125, 1000, out / "map_hub.png", runes)
    render(parts, (0, -520), 150, 1000, out / "map_meadow.png", runes)


if __name__ == "__main__":
    main()
