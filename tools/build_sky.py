#!/usr/bin/env python3
"""Procedural skyboxes for Pixel Mines (classic sunset look).

Writes six 512 px faces per sky to assets/skies/<sky>_<Face>.png:

  sunset  dark red zenith, orange/yellow horizon, dense reddish fbm clouds
  night   deep violet night with stars and a faint nebula (cosmic, apeiron)

Each pixel is computed from its 3D view direction, so the faces meet without
seams. The face orientation below was measured in Roblox Studio with labelled
test faces (camera looking down -Z sees SkyboxFt, +X sees SkyboxLf, the Up
face's top edge points to +X and the Dn face's top edge to -X).

Also writes docs/img/skies.png (each sky's horizon strip) for review.
Needs numpy and Pillow. Deterministic: same code, same bytes.

Usage: python3 tools/build_sky.py
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "skies"
SHEET = ROOT / "docs" / "img" / "skies.png"
SIZE = 512

# Sun at ClockTime 17.6 (Lighting:GetSunDirection() in Studio, default latitude).
SUN = np.array([-0.9446, 0.0993, 0.3129])


def face_directions(face: str) -> np.ndarray:
    """Unit view direction for every pixel of a face, shape (SIZE, SIZE, 3)."""
    t = (np.arange(SIZE) + 0.5) / SIZE * 2 - 1
    u, v = np.meshgrid(t, -t)  # u: image right, v: image up
    one = np.ones_like(u)
    x, y, z = {
        "Ft": (u, v, -one),
        "Bk": (-u, v, one),
        "Lf": (one, v, u),
        "Rt": (-one, v, -u),
        "Up": (v, one, -u),
        "Dn": (-v, -one, -u),
    }[face]
    d = np.stack([x, y, z], axis=-1)
    return d / np.linalg.norm(d, axis=-1, keepdims=True)


# ── noise ────────────────────────────────────────────────────────────────


def _hash(ix, iy, iz, seed: int) -> np.ndarray:
    h = (ix * 374761393 + iy * 668265263 + iz * 2147483647 + seed * 144665) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def value_noise(p: np.ndarray, seed: int) -> np.ndarray:
    f = np.floor(p)
    i = f.astype(np.int64)
    w = p - f
    w = w * w * (3 - 2 * w)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                corner = _hash(i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz, seed)
                wx = w[..., 0] if dx else 1 - w[..., 0]
                wy = w[..., 1] if dy else 1 - w[..., 1]
                wz = w[..., 2] if dz else 1 - w[..., 2]
                out = out + corner * wx * wy * wz
    return out


def fbm(p: np.ndarray, seed: int, octaves: int = 6) -> np.ndarray:
    total, amp, norm = 0.0, 0.5, 0.0
    for o in range(octaves):
        total = total + value_noise(p, seed + o * 17) * amp
        norm += amp
        p = p * 2.03 + 11.7
        amp *= 0.5
    return total / norm


def smoothstep(a: float, b: float, x: np.ndarray) -> np.ndarray:
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(e: np.ndarray, stops: list[tuple[float, tuple[int, int, int]]]) -> np.ndarray:
    keys = [s[0] for s in stops]
    cols = np.array([s[1] for s in stops], dtype=np.float64)
    return np.stack([np.interp(e, keys, cols[:, c]) for c in range(3)], axis=-1)


# ── skies ────────────────────────────────────────────────────────────────


def sunset(d: np.ndarray) -> np.ndarray:
    e = d[..., 1]  # sine of the elevation
    sky = ramp(
        e,
        [
            (-1.0, (34, 10, 10)),
            (-0.15, (70, 22, 16)),
            (0.0, (255, 186, 74)),
            (0.08, (246, 122, 42)),
            (0.25, (196, 58, 28)),
            (0.5, (122, 20, 18)),
            (1.0, (62, 6, 12)),
        ],
    )
    sun_dot = np.clip((d * SUN).sum(-1), -1, 1)
    glow = smoothstep(0.55, 1.0, sun_dot) ** 2 * smoothstep(-0.1, 0.05, e)
    sky += glow[..., None] * np.array([70, 55, 20])

    # dense, flattened cloud deck (noise sampled on a squashed sphere)
    p = d * np.array([2.6, 6.5, 2.6]) + np.array([0.0, 3.0, 0.0])
    cover = fbm(p, 46)
    detail = fbm(p * 2.2 + 5.0, 99, 4)
    band = smoothstep(-0.02, 0.06, e) * (1 - 0.45 * smoothstep(0.55, 1.0, e))
    cloud = smoothstep(0.38, 0.6, cover * 0.75 + detail * 0.25) * band
    under = ramp(e, [(0.0, (255, 168, 84)), (0.15, (238, 104, 56)), (0.45, (186, 52, 38)), (1.0, (128, 26, 28))])
    shadowed = under * np.array([0.7, 0.52, 0.5])
    lit = smoothstep(0.35, 0.75, detail)[..., None]
    cloud_col = shadowed + (under - shadowed) * lit
    cloud_col += glow[..., None] * np.array([60, 40, 10])
    sky = sky + (cloud_col - sky) * (cloud[..., None] * 0.95)
    return sky


def night(d: np.ndarray) -> np.ndarray:
    e = d[..., 1]
    sky = ramp(
        e,
        [(-1.0, (4, 2, 10)), (0.0, (40, 20, 64)), (0.2, (22, 12, 44)), (0.6, (10, 6, 26)), (1.0, (6, 4, 16))],
    )
    nebula = smoothstep(0.5, 0.8, fbm(d * 3.0 + 7.0, 777)) * smoothstep(-0.05, 0.2, e)
    sky += nebula[..., None] * np.array([70, 28, 96])
    # stars: hashed cells on the direction sphere
    cell = np.floor(d * 140)
    star = _hash(cell[..., 0].astype(np.int64), cell[..., 1].astype(np.int64), cell[..., 2].astype(np.int64), 46)
    bright = smoothstep(0.985, 1.0, star) * smoothstep(-0.05, 0.1, e)
    sky += bright[..., None] * np.array([230, 230, 255])
    return sky


SKIES = {"sunset": sunset, "night": night}
FACES = ("Bk", "Dn", "Ft", "Lf", "Rt", "Up")


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    strips = []
    for name, shader in SKIES.items():
        faces = {}
        for face in FACES:
            rgb = np.clip(shader(face_directions(face)), 0, 255).astype(np.uint8)
            img = Image.fromarray(rgb, "RGB")
            img.save(OUT / f"{name}_{face}.png", optimize=True)
            faces[face] = img
        # review strip: the four sides in viewing order around the horizon
        strip = Image.new("RGB", (SIZE * 4, SIZE))
        for i, face in enumerate(("Ft", "Lf", "Bk", "Rt")):
            strip.paste(faces[face], (i * SIZE, 0))
        strips.append(strip.resize((SIZE * 2, SIZE // 2)))
    sheet = Image.new("RGB", (SIZE * 2, (SIZE // 2) * len(strips)))
    for i, strip in enumerate(strips):
        sheet.paste(strip, (0, i * (SIZE // 2)))
    SHEET.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(SHEET, optimize=True)
    print(f"wrote {len(SKIES) * len(FACES)} sky faces to {OUT.relative_to(ROOT)} and {SHEET.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
