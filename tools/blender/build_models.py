"""Pixel Mines 3D models, built procedurally with Blender (bpy).

Generates a polished "toy" version of every pet (89), pickaxe shape (13), backpack (40) and egg
(14) from the same config the game uses (build/config.json, written by
`lune run tools/dump_config`). The proportions follow the voxel builders in
src/shared/Models, so meshes and voxel fallbacks are interchangeable.

Every model is split into one mesh object per colour ROLE (primary,
secondary, accent, eye, ...). The game paints each MeshPart from its role at
runtime, which keeps Golden / Rainbow tiers and per-pet colours working with
a single mesh per pet.

Outputs
  assets/models/pet_<id>.fbx, pick_<tier>.fbx, egg_<id>.fbx
  src/shared/Config/MeshInfo.luau   size + centre of each model (studs)
  docs/img/models_pets.jpg, docs/img/models_items.jpg   preview renders

Run (Blender as a Python module, Python 3.13):
  uv venv -p python3.13 .blendenv && uv pip install --python .blendenv bpy==5.3.1 pillow
  lune run tools/dump_config
  .blendenv/bin/python tools/blender/build_models.py [--no-render] [--only pet_fox,...]

Coordinates: everything is modelled in Roblox space (Y up, front = -Z,
1 unit = 1 stud) and mapped to Blender (Z up) only at the end, so the FBX
exporter's default axis conversion hands Roblox the same coordinates back.
"""

from __future__ import annotations

import argparse
import json
import math
import re
import shutil
import subprocess
import sys
from pathlib import Path

import bpy  # noqa: I001 (bpy must come first: it makes bmesh/mathutils importable)
import bmesh
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
CONFIG = ROOT / "build" / "config.json"
OUT = ROOT / "assets" / "models"
INFO = ROOT / "src" / "shared" / "Config" / "MeshInfo.luau"
DOCS = ROOT / "docs" / "img"

INK = (24, 20, 37)
WHITE = (255, 255, 255)
GOLD = (255, 200, 40)
HALO = (255, 240, 120)
SILVER = (200, 202, 214)
PPU = 40  # preview pixels per stud

# Roblox (x, y, z) -> Blender (x, -z, y): a rotation, so nothing is mirrored.
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

Vec = tuple[float, float, float]


# ── geometry kit (Roblox space) ─────────────────────────────────────────────


def T(x: float = 0, y: float = 0, z: float = 0) -> Matrix:
    return Matrix.Translation((x, y, z))


def S(x: float, y: float, z: float) -> Matrix:
    return Matrix.Diagonal((x, y, z, 1.0))


def RX(deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 4, "X")


def RY(deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 4, "Y")


def RZ(deg: float) -> Matrix:
    return Matrix.Rotation(math.radians(deg), 4, "Z")


UP = RX(-90)  # bmesh cones/cylinders grow along +Z; this turns them to +Y


class Model:
    """One bmesh per colour role; primitives append into them."""

    def __init__(self, key: str) -> None:
        self.key = key
        self.roles: dict[str, bmesh.types.BMesh] = {}

    def bm(self, role: str) -> bmesh.types.BMesh:
        if role not in self.roles:
            self.roles[role] = bmesh.new()
        return self.roles[role]

    # rounded box: size in studs, bevel radius r (clamped to the thinnest side)
    def box(self, role: str, size: Vec, at: Vec = (0, 0, 0), r: float = 0.14, m: Matrix | None = None, seg: int = 2, rot: Matrix | None = None) -> None:
        bm = self.bm(role)
        sx, sy, sz = size
        mat = (m or Matrix.Identity(4)) @ T(*at) @ (rot or Matrix.Identity(4)) @ S(sx, sy, sz)
        verts = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)["verts"]
        radius = min(r, 0.42 * min(size))
        if radius > 0.005:
            edges = list({e for v in verts for e in v.link_edges})
            bmesh.ops.bevel(
                bm, geom=edges, offset=radius, offset_type="OFFSET", segments=max(seg, 3), profile=0.5,
                affect="EDGES", clamp_overlap=True,
            )

    def ball(self, role: str, size: Vec, at: Vec = (0, 0, 0), m: Matrix | None = None, seg: int = 18, rings: int = 11, rot: Matrix | None = None) -> None:
        bm = self.bm(role)
        mat = (m or Matrix.Identity(4)) @ T(*at) @ (rot or Matrix.Identity(4)) @ S(*size)
        result = bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=rings, radius=0.5, matrix=mat)
        smooth(result["verts"])

    # cylinder/cone along +Y from `at` (base) with height h
    def cone(self, role: str, r1: float, r2: float, h: float, at: Vec = (0, 0, 0), m: Matrix | None = None, seg: int = 12, flat: Vec = (1, 1, 1), rot: Matrix | None = None) -> None:
        bm = self.bm(role)
        mat = (m or Matrix.Identity(4)) @ T(*at) @ (rot or Matrix.Identity(4)) @ S(*flat) @ UP @ T(0, 0, h / 2)
        result = bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r1, radius2=max(r2, 0.001), depth=h, matrix=mat
        )
        smooth(result["verts"])

    # tapered tube following a list of points (horns, tails, antennae)
    def tube(self, role: str, points: list[Vec], r1: float, r2: float, m: Matrix | None = None, seg: int = 10, cap: bool = True) -> None:
        base = m or Matrix.Identity(4)
        count = len(points) - 1
        for i in range(count):
            a, b = Vector(points[i]), Vector(points[i + 1])
            d = b - a
            length = d.length
            if length < 1e-4:
                continue
            ra = r1 + (r2 - r1) * (i / count)
            rb = r1 + (r2 - r1) * ((i + 1) / count)
            rot = Vector((0, 1, 0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
            self.cone(role, ra, rb, length, m=base @ T(*a) @ rot, seg=seg)
            if i < count - 1 or cap:
                self.ball(role, (rb * 2, rb * 2, rb * 2), m=base @ T(*b), seg=seg, rings=max(6, seg // 2))

    def ring(self, role: str, radius: float, thick: float, at: Vec = (0, 0, 0), m: Matrix | None = None, seg: int = 28, sides: int = 8, rot: Matrix | None = None) -> None:
        bm = self.bm(role)
        mat = (m or Matrix.Identity(4)) @ T(*at) @ (rot or Matrix.Identity(4))
        grid = []
        for i in range(seg):
            a = i / seg * math.tau
            row = []
            for j in range(sides):
                b = j / sides * math.tau
                x = (radius + thick * math.cos(b)) * math.cos(a)
                z = (radius + thick * math.cos(b)) * math.sin(a)
                y = thick * math.sin(b)
                row.append(bm.verts.new(mat @ Vector((x, y, z))))
            grid.append(row)
        for i in range(seg):
            for j in range(sides):
                f = bm.faces.new((grid[i][j], grid[(i + 1) % seg][j], grid[(i + 1) % seg][(j + 1) % sides], grid[i][(j + 1) % sides]))
                f.smooth = True

    # flat polygon (in the local XY plane) extruded to `thickness` along Z
    def plate(self, role: str, outline: list[tuple[float, float]], thickness: float, m: Matrix) -> None:
        bm = self.bm(role)
        verts = [bm.verts.new(m @ Vector((x, y, -thickness / 2))) for x, y in outline]
        face = bm.faces.new(verts)
        ext = bmesh.ops.extrude_face_region(bm, geom=[face])
        moved = [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]
        offset = (m.to_3x3() @ Vector((0, 0, thickness)))
        bmesh.ops.translate(bm, vec=offset, verts=moved)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    def bounds(self) -> tuple[Vector, Vector]:
        lo = Vector((1e9, 1e9, 1e9))
        hi = Vector((-1e9, -1e9, -1e9))
        for bm in self.roles.values():
            for v in bm.verts:
                for k in range(3):
                    lo[k] = min(lo[k], v.co[k])
                    hi[k] = max(hi[k], v.co[k])
        return lo, hi


def smooth(verts) -> None:
    for v in verts:
        for f in v.link_faces:
            f.smooth = True


# ── shared pet parts ────────────────────────────────────────────────────────


def eyes(md: Model, y: float, z: float, spacing: float, size: float) -> None:
    for side in (-1, 1):
        x = side * spacing
        md.ball("eye", (size * 1.05, size * 1.25, size * 0.7), (x, y, z - 0.02))
        md.ball("white", (size * 0.42, size * 0.42, size * 0.3), (x + size * 0.17, y + size * 0.27, z - size * 0.3))
        md.ball("white", (size * 0.18, size * 0.18, size * 0.14), (x - size * 0.16, y - size * 0.22, z - size * 0.3))


def ears(md: Model, kind: str | None, top: float, z: float, spread: float) -> None:
    if not kind:
        return
    for side in (-1, 1):
        x = side * spread
        if kind == "pointy":
            md.cone("primary", 0.3, 0.02, 0.85, (x, top - 0.12, z), rot=RZ(-side * 12), seg=4, flat=(1, 1, 0.55))
            md.cone("secondary", 0.17, 0.02, 0.55, (x, top - 0.02, z - 0.1), rot=RZ(-side * 12), seg=4, flat=(1, 1, 0.3))
        elif kind == "long":
            m = T(x, top, z) @ RZ(-side * 8)
            md.ball("primary", (0.42, 1.6, 0.26), (0, 0.7, 0), m=m)
            md.ball("secondary", (0.24, 1.15, 0.12), (0, 0.72, -0.1), m=m)
        elif kind == "floppy":
            m = T(x * 1.2, top - 0.1, z) @ RZ(side * 35)
            md.ball("secondary", (0.38, 1.1, 0.5), (0, -0.4, 0), m=m)
        elif kind == "big":
            m = T(x * 1.15, top + 0.35, z) @ RZ(-side * 18)
            md.ball("primary", (0.95, 1.05, 0.22), (0, 0, 0), m=m)
            md.ball("secondary", (0.6, 0.68, 0.1), (0, 0, -0.09), m=m)
        elif kind == "tufts":
            md.cone("primary", 0.2, 0.02, 0.55, (x, top - 0.1, z), rot=RZ(-side * 20), seg=6)


def tail(md: Model, kind: str | None, y: float, z: float) -> None:
    if not kind:
        return
    if kind == "thin":
        md.tube("primary", [(0, y, z - 0.1), (0, y + 0.25, z + 0.55), (0, y + 0.75, z + 0.85), (0, y + 1.05, z + 0.7)], 0.13, 0.08)
    elif kind == "fluffy":
        md.ball("primary", (0.75, 0.75, 1.15), (0, y + 0.35, z + 0.5), rot=RX(-25))
        md.ball("secondary", (0.55, 0.55, 0.55), (0, y + 0.75, z + 1.0))
    elif kind == "puff":
        md.ball("secondary", (0.7, 0.7, 0.7), (0, y + 0.15, z + 0.25))
    elif kind == "flame":
        md.tube("primary", [(0, y, z - 0.1), (0, y + 0.2, z + 0.5), (0, y + 0.45, z + 0.85)], 0.15, 0.1)
        md.ball("glowAccent", (0.55, 0.7, 0.55), (0, y + 0.75, z + 0.95))
        md.cone("glowAccent", 0.22, 0.0, 0.6, (0, y + 0.95, z + 0.95), seg=8)
    elif kind == "stinger":
        md.tube("primary", [(0, y, z - 0.1), (0, y + 0.3, z + 0.6), (0, y + 1.0, z + 0.8), (0, y + 1.35, z + 0.45)], 0.19, 0.12)
        md.cone("accent", 0.12, 0.0, 0.45, (0, y + 1.3, z + 0.4), seg=8)


def wing_shape(kind: str) -> list[tuple[float, float]]:
    if kind == "bat":
        # scalloped membrane: shoulder at (0, 0), tips out along +x
        return [(0, 0.15), (0.6, 0.55), (1.3, 0.75), (1.9, 0.45), (1.55, 0.05), (1.25, -0.25), (0.85, -0.05), (0.5, -0.35), (0.15, -0.15)]
    return []


def wings(md: Model, kind: str | None, y: float, z: float, spread: float, rainbow: bool = False) -> None:
    if not kind:
        return
    for side in (-1, 1):
        x = side * spread
        if kind == "feather":
            for k, (length, tilt) in enumerate(((1.35, 10), (1.05, -5), (0.8, -20))):
                m = T(x + side * 0.05, y + 0.1 - k * 0.22, z + 0.05 + k * 0.12) @ RX(tilt) @ RZ(side * 8)
                md.ball("secondary" if k == 0 else "primary", (0.24, 0.55, length), (0, 0, 0.35), m=m)
        elif kind == "bat":
            m = T(x, y + 0.25, z) @ RY(side * 15) @ RZ(side * 18)
            outline = wing_shape("bat")
            if side < 0:
                outline = [(-px, py) for px, py in reversed(outline)]
            md.plate("secondary", outline, 0.08, m)
            for tip in ((1.3, 0.75), (1.9, 0.45), (1.25, -0.25)):
                tx = tip[0] * side
                md.tube("accent", [(0, 0.15, 0), (tx * 0.55, 0.15 + tip[1] * 0.55, 0), (tx, tip[1], 0)], 0.07, 0.035, m=m, seg=6)
        elif kind == "angel":
            role = "secondary" if rainbow else "white"
            shoulder = T(x, y + 0.35, z + 0.25) @ RX(-28)
            for k, (length, fan) in enumerate(((1.7, 18), (1.5, 42), (1.25, 66), (0.95, 88))):
                m = shoulder @ RZ(-side * fan)
                md.ball(role, (0.42, length, 0.16), (0, length * 0.45, 0.05 * k), m=m, seg=14, rings=8)


def headwear(md: Model, look: dict, top: float, z: float, width: float) -> None:
    if look.get("horn"):
        md.tube("accent", [(0, top - 0.1, z - 0.3), (0, top + 0.35, z - 0.45), (0, top + 0.75, z - 0.6)], 0.17, 0.03, seg=10)
    if look.get("horns"):
        for side in (-1, 1):
            x = side * width * 0.33
            md.tube(
                "accent",
                [(x, top - 0.1, z + 0.15), (x + side * 0.12, top + 0.3, z + 0.22), (x + side * 0.3, top + 0.55, z + 0.4), (x + side * 0.38, top + 0.7, z + 0.62)],
                0.14, 0.025, seg=8,
            )
    if look.get("antenna"):
        for side in (-1, 1):
            x = side * width * 0.25
            md.tube("ink", [(x, top - 0.1, z), (x + side * 0.1, top + 0.4, z), (x + side * 0.18, top + 0.65, z - 0.05)], 0.045, 0.035, seg=6, cap=False)
            md.ball("glowAccent", (0.3, 0.3, 0.3), (x + side * 0.18, top + 0.72, z - 0.05))
    if look.get("crown"):
        md.cone("gold", width * 0.36, width * 0.38, 0.22, (0, top - 0.02, z), seg=16)
        for i in range(5):
            a = i / 5 * math.tau
            px, pz = math.cos(a) * width * 0.33, math.sin(a) * width * 0.33
            md.cone("gold", 0.09, 0.0, 0.32, (px, top + 0.18, z + pz), seg=6)
            md.ball("accent", (0.09, 0.09, 0.09), (px, top + 0.5, z + pz))
    if look.get("helmet"):
        md.ball("secondary", (width * 1.06, 0.95, width * 1.06), (0, top - 0.1, z), m=None)
        md.box("accent", (0.18, 0.55, width * 0.85), (0, top + 0.45, z + 0.05), r=0.08)
    if look.get("halo"):
        md.ring("halo", width * 0.42, 0.06, (0, top + 0.95, z))
    if look.get("mane"):
        for k in range(4):
            md.ball("secondary", (width * 0.5, 0.45, 0.5), (0, top + 0.05 - k * 0.32, z + 0.15 + k * 0.32))


# ── pet archetypes (layout mirrors src/shared/Models/PetModels.luau) ────────


def quad(md: Model, look: dict) -> None:
    md.box("primary", (1.8, 1.4, 2.2), (0, 0, 0.2), r=0.42)
    md.box("secondary", (1.35, 0.6, 1.55), (0, -0.42, 0.15), r=0.25)
    md.box("primary", (1.6, 1.5, 1.5), (0, 0.8, -1.2), r=0.5)
    md.box("secondary", (0.85, 0.55, 0.45), (0, 0.45, -2.0), r=0.2)
    md.ball("ink", (0.32, 0.22, 0.15), (0, 0.66, -2.22))
    eyes(md, 0.98, -1.96, 0.42, 0.34)
    for x in (-0.55, 0.55):
        for z in (-0.5, 0.9):
            md.cone("primary", 0.21, 0.24, 0.75, (x, -1.35, z), seg=10)
            md.ball("secondary", (0.5, 0.25, 0.55), (x, -1.32, z - 0.04))
    if look.get("hump"):
        md.ball("secondary", (1.0, 0.75, 1.05), (0, 0.85, 0.4))
    ears(md, look.get("ears"), 1.55, -1.1, 0.5)
    tail(md, look.get("tail"), 0.2, 1.3)
    wings(md, look.get("wings"), 0.7, 0.2, 1.0, look.get("rainbow", False))
    headwear(md, look, 1.55, -1.2, 1.6)


def bird(md: Model, look: dict) -> None:
    md.ball("primary", (1.85, 1.95, 1.75), (0, 0.2, 0), seg=22, rings=14)
    md.ball("secondary", (1.25, 1.3, 0.4), (0, -0.05, -0.72))
    md.cone("accent", 0.2, 0.0, 0.5, (0, 0.45, -0.82), rot=RX(-90), seg=8, flat=(1, 0.75, 1))
    eyes(md, 0.78, -0.82, 0.42, 0.34)
    for x in (-0.4, 0.4):
        md.box("accent", (0.32, 0.3, 0.5), (x, -0.85, -0.15), r=0.1)
    ears(md, look.get("ears"), 1.15, -0.2, 0.55)
    wings(md, look.get("wings") or "feather", 0.2, 0.1, 1.0, look.get("rainbow", False))
    tail(md, look.get("tail"), -0.2, 0.75)
    headwear(md, look, 1.15, 0, 1.8)


def blob(md: Model, look: dict) -> None:
    md.ball("primary", (2.35, 1.85, 2.35), (0, 0, 0), seg=24, rings=14)
    md.ball("secondary", (1.75, 0.55, 1.75), (0, 0.72, 0), seg=20, rings=10)
    for k in range(6):  # drips running down from the cap
        a = k / 6 * math.tau + 0.3
        md.ball("secondary", (0.36, 0.55 + 0.14 * (k % 3), 0.3), (math.cos(a) * 0.97, 0.42 - 0.1 * (k % 3), math.sin(a) * 0.97))
    md.ball("secondary", (2.0, 0.3, 2.0), (0, -0.85, 0), seg=20, rings=8)
    eyes(md, 0.18, -1.08, 0.5, 0.46)
    md.ball("ink", (0.5, 0.16, 0.12), (0, -0.32, -1.1))
    ears(md, look.get("ears"), 1.15, 0, 0.6)
    wings(md, look.get("wings"), 0.2, 0.2, 1.1, look.get("rainbow", False))
    headwear(md, look, 1.15, 0, 2.2)


def dragon(md: Model, look: dict) -> None:
    md.box("primary", (1.8, 1.4, 2.6), (0, 0, 0.3), r=0.45)
    md.box("secondary", (1.25, 0.5, 2.0), (0, -0.48, 0.3), r=0.2)
    md.box("primary", (1.5, 1.3, 1.6), (0, 0.9, -1.3), r=0.42)
    md.box("primary", (1.1, 0.62, 0.85), (0, 0.6, -2.3), r=0.24)
    md.box("ink", (0.85, 0.1, 0.5), (0, 0.32, -2.42), r=0.04)
    for side in (-1, 1):
        md.ball("ink", (0.12, 0.1, 0.08), (side * 0.25, 0.75, -2.74))
    eyes(md, 1.15, -2.1, 0.45, 0.3)
    for x in (-0.6, 0.6):
        for z in (-0.5, 1.1):
            md.cone("primary", 0.22, 0.26, 0.75, (x, -1.35, z), seg=10)
            for k in (-1, 0, 1):
                md.cone("ink", 0.05, 0.0, 0.18, m=T(x + k * 0.13, -1.32, z - 0.25) @ RX(-90), seg=5)
    for i in range(3):
        md.cone("accent", 0.2, 0.0, 0.45, (0, 0.62, -0.4 + i * 0.7), seg=4, flat=(0.5, 1, 1))
    md.tube("primary", [(0, 0.1, 1.5), (0, 0.15, 2.3), (0, 0.4, 3.05), (0, 0.55, 3.45)], 0.34, 0.15)
    md.cone("accent", 0.28, 0.0, 0.5, m=T(0, 0.55, 3.45) @ RX(90), seg=4, flat=(1, 0.4, 1))
    wings(md, look.get("wings") or "bat", 0.7, 0.2, 1.0, look.get("rainbow", False))
    headwear(md, look, 1.55, -1.3, 1.5)


def golem(md: Model, look: dict) -> None:
    md.box("primary", (2.2, 1.9, 1.6), (0, 0.2, 0), r=0.3)
    md.box("primary", (1.4, 1.2, 1.2), (0, 1.75, -0.05), r=0.3)
    for side in (-1, 1):
        md.box("glowAccent", (0.36, 0.22, 0.12), (side * 0.32, 1.85, -0.67), r=0.05)
        md.box("secondary", (0.75, 1.7, 0.75), (side * 1.5, 0.1, 0), r=0.25)
        md.box("primary", (0.85, 0.55, 0.85), (side * 1.5, -0.92, 0), r=0.22)
        md.box("primary", (0.82, 0.72, 0.82), (side * 0.55, -1.1, 0), r=0.2)
    # glowing cracks
    md.box("accent", (0.14, 1.0, 0.1), (0.3, 0.3, -0.82), r=0.03, m=None)
    md.box("accent", (0.6, 0.13, 0.1), (-0.15, 0.6, -0.82), r=0.03, m=None)
    for k in range(3):
        md.box("secondary", (0.45, 0.32, 0.3), (-0.6 + k * 0.6, 1.2, 0.55), r=0.1, rot=RX(-15))
    headwear(md, look, 2.35, -0.05, 1.4)
    wings(md, look.get("wings"), 0.7, 0.6, 1.2, look.get("rainbow", False))


def bug(md: Model, look: dict) -> None:
    md.ball("primary", (2.0, 1.0, 2.4), (0, 0, 0.25), seg=20, rings=12)
    md.ball("secondary", (1.75, 0.55, 2.15), (0, 0.32, 0.3))
    md.box("ink", (0.08, 0.2, 2.0), (0, 0.6, 0.3), r=0.03)
    md.ball("primary", (1.2, 0.85, 0.95), (0, 0.1, -1.3))
    eyes(md, 0.25, -1.72, 0.33, 0.27)
    for side in (-1, 1):
        for i in (-1, 0, 1):
            zz = 0.2 + i * 0.7
            md.tube("ink", [(side * 0.8, -0.1, zz), (side * 1.35, -0.15, zz), (side * 1.6, -0.7, zz + 0.05)], 0.08, 0.05, seg=6)
        if look.get("pincers"):
            md.tube("primary", [(side * 0.35, 0, -1.6), (side * 0.6, 0, -2.1), (side * 0.45, 0, -2.6)], 0.18, 0.12)
            md.cone("accent", 0.22, 0.0, 0.5, m=T(side * 0.45, 0, -2.55) @ RZ(side * 30) @ RX(-90), seg=6)
    headwear(md, look, 0.5, -1.35, 1.2)
    wings(md, look.get("wings"), 0.6, 0.4, 0.8, look.get("rainbow", False))
    tail(md, look.get("tail"), 0.1, 1.4)


def fish(md: Model, look: dict) -> None:
    md.ball("primary", (1.75, 1.55, 2.9), (0, 0, 0), seg=22, rings=14)
    md.ball("secondary", (1.3, 0.7, 2.4), (0, -0.48, -0.15))
    eyes(md, 0.25, -1.3, 0.48, 0.34)
    md.ball("ink", (0.35, 0.14, 0.12), (0, -0.2, -1.43))
    tailfin = [(0, 0), (0.75, 0.75), (0.95, 0.65), (0.6, 0), (0.95, -0.65), (0.75, -0.75)]
    md.plate("accent", tailfin, 0.12, T(0, 0, 1.25) @ RY(-90))
    md.plate("accent", [(-0.6, 0), (0.4, 0), (0.1, 0.7), (-0.4, 0.45)], 0.12, T(0, 0.65, 0.1) @ RY(90))
    for side in (-1, 1):
        md.ball("accent", (0.6, 0.12, 0.55), (side * 0.95, -0.35, -0.45), rot=RZ(side * 20))
    headwear(md, look, 0.75, -0.5, 1.6)
    wings(md, look.get("wings"), 0.4, 0.2, 0.9, look.get("rainbow", False))


def humanoid(md: Model, look: dict) -> None:
    md.box("primary", (1.5, 1.4, 0.95), (0, 0, 0), r=0.3)
    md.box("secondary", (1.12, 0.32, 1.05), (0, -0.35, 0), r=0.1)
    md.box("primary", (1.45, 1.35, 1.25), (0, 1.35, 0), r=0.45)
    md.box("secondary", (1.05, 0.72, 0.15), (0, 1.25, -0.6), r=0.12)
    eyes(md, 1.38, -0.7, 0.3, 0.28)
    for side in (-1, 1):
        md.tube("primary", [(side * 0.92, 0.5, 0), (side * 1.05, -0.05, 0), (side * 1.02, -0.5, -0.05)], 0.2, 0.18)
        md.box("secondary", (0.55, 0.8, 0.58), (side * 0.4, -1.08, 0), r=0.18)
    headwear(md, look, 2.0, 0, 1.4)
    wings(md, look.get("wings"), 0.3, 0.5, 0.8, look.get("rainbow", False))
    ears(md, look.get("ears"), 2.0, 0, 0.5)


def bat(md: Model, look: dict) -> None:
    md.ball("primary", (1.45, 1.45, 1.35), (0, 0, 0), seg=20, rings=12)
    md.ball("secondary", (0.95, 0.75, 0.3), (0, -0.15, -0.55))
    eyes(md, 0.25, -0.62, 0.3, 0.27)
    ears(md, look.get("ears") or "pointy", 0.7, 0, 0.4)
    wings(md, "bat", 0.0, 0.0, 0.7, look.get("rainbow", False))
    for x in (-0.22, 0.22):
        md.cone("white", 0.06, 0.0, 0.2, m=T(x, -0.42, -0.68) @ RX(180), seg=5)
    headwear(md, look, 0.7, 0, 1.4)


ARCHETYPES = {
    "quad": quad, "bird": bird, "blob": blob, "dragon": dragon, "golem": golem,
    "bug": bug, "fish": fish, "humanoid": humanoid, "bat": bat,
}


# ── pickaxes ────────────────────────────────────────────────────────────────


def pickaxe(md: Model, tier: int, glow: bool) -> None:
    """Handle along +Y (Tool Handle space), head arms along Z, like the voxel tool."""
    tip = "glow" if glow else "head"
    md.cone("handle", 0.17, 0.15, 3.3, (0, -1.7, 0), seg=10)
    for k in range(4):
        md.cone("grip", 0.2, 0.2, 0.18, (0, -1.55 + k * 0.26, 0), seg=10)
    md.ball("grip", (0.42, 0.34, 0.42), (0, -1.78, 0))
    md.cone("metal", 0.26, 0.26, 0.5, (0, 1.3, 0), seg=10)
    y = 1.55
    if tier in (1, 2):  # wooden / stone: thick curved arms with blunt rounded tips
        for side in (-1, 1):
            pts = [(0, y + 0.05, 0), (0, y + 0.12, side * 0.7), (0, y - 0.15, side * 1.25), (0, y - 0.5, side * 1.5)]
            md.tube("head", pts, 0.32, 0.2, seg=8)
            if tier == 2:  # chipped stone lumps
                md.box("headDark", (0.5, 0.42, 0.5), (0.06, y + 0.15, side * 0.75), r=0.14, rot=RX(side * 20) @ RY(25))
        md.box("headDark" if tier == 1 else "head", (0.66, 0.66, 0.7), (0, y + 0.05, 0), r=0.2)
        md.cone("grip", 0.37, 0.37, 0.16, (0, y - 0.12, 0), seg=10)  # lashing
    elif tier == 13:  # apeiron: shattered glitch cubes in a pick silhouette
        for i in range(-4, 5):
            zz = i * 0.36
            yy = y + 0.25 - (abs(i) / 4) ** 2 * 0.75
            md.box(tip if abs(i) > 2 else "head", (0.34, 0.34, 0.34), (0.05 * ((i * 7) % 3 - 1), yy, zz), r=0.03, rot=RZ(i * 11) @ RY(i * 17))
        md.box("gem", (0.42, 0.42, 0.42), (0, y + 0.3, 0), r=0.05, rot=RX(45) @ RZ(45))
    else:
        # classic curved pick: tapered arms bending down to sharp tips
        curve = 0.55 + 0.04 * tier
        for side in (-1, 1):
            pts = [(0, y + 0.05, 0), (0, y + 0.15, side * 0.65), (0, y - 0.05, side * 1.15), (0, y - curve, side * 1.5)]
            md.tube("head", pts[:3], 0.3, 0.2, seg=8)
            md.cone(tip, 0.2, 0.0, 0.6 + 0.02 * tier, m=T(0, y - 0.05, side * 1.15) @ RX(side * 125), seg=6, flat=(0.9, 1, 1))
        md.box("headDark", (0.62, 0.62, 0.62), (0, y + 0.05, 0), r=0.16)
        if tier >= 5:
            md.ball("gem", (0.32, 0.38, 0.32), (0.3, y + 0.08, 0))
            md.ball("gem", (0.32, 0.38, 0.32), (-0.3, y + 0.08, 0))
        if tier in (7, 11):  # frost / prism: crystal shards on top
            for k, zz in enumerate((-0.45, 0, 0.45)):
                md.cone("glow", 0.12, 0.0, 0.45 + 0.15 * (k == 1), (0, y + 0.3, zz), seg=6)
        if tier == 8:  # magma: glowing cracks band
            md.cone("glow", 0.34, 0.34, 0.08, (0, y - 0.05, 0), seg=10)
        if tier == 9:  # cosmic: orbit ring
            md.ring("glow", 0.62, 0.035, (0, y + 0.05, 0), rot=RX(70))
        if tier in (10, 12):  # mythic / olympian: feathered wings fanning out sideways
            for side in (-1, 1):
                for k, (length, fan) in enumerate(((0.8, 25), (0.65, 50), (0.5, 75))):
                    m = T(side * 0.3, y + 0.1, 0.04 * k) @ RZ(-side * fan)
                    md.ball("gem" if tier == 10 else "metal", (0.24, length, 0.08), (0, length * 0.45, 0), m=m, seg=12, rings=8)


# ── backpacks ───────────────────────────────────────────────────────────────


def backpack(md: Model, tier: int) -> None:
    """Worn on the back: the wearer is at z < 0, the visible side faces +Z.

    The world picks the silhouette (rounded pack, barrel, dome, volcano,
    planet, crystal, temple, cube) and the slot 1-5 the gear hanging on it.
    """
    world, slot = (tier - 1) // 5 + 1, (tier - 1) % 5 + 1
    k = (0.74, 0.88, 1.0, 1.1, 1.2)[slot - 1]
    w, h, d = 1.45 * k, 1.6 * k, 0.86 * k
    zc = d / 2
    front = d  # z of the visible face at mid height
    top = h / 2

    # body
    if world == 1:
        md.box("body", (w, h, d), (0, 0, zc), r=0.3, seg=4)
        md.box("flap", (w * 1.04, h * 0.2, d * 1.05), (0, -h * 0.42, zc), r=0.12)
    elif world == 2:  # barrel with hoops
        for y0, y1, r1, r2 in ((-0.5, -0.17, 0.42, 0.52), (-0.17, 0.17, 0.52, 0.52), (0.17, 0.5, 0.52, 0.42)):
            md.cone("body", r1 * w, r2 * w, (y1 - y0) * h, (0, y0 * h, zc), seg=14, flat=(1, 1, 0.78))
        for y in (-0.3, 0.3):
            md.ring("metal", 0.49 * w, 0.05, (0, y * h, zc), rot=S(1, 1, 0.8))
        front = zc + 0.52 * w * 0.78
    elif world == 3:  # igloo dome on a snow base
        md.ball("body", (w * 1.04, h * 1.2, d * 1.3), (0, -h * 0.1, zc), seg=20, rings=12)
        md.box("flap", (w * 1.12, h * 0.2, d * 1.2), (0, -h * 0.46, zc), r=0.14)
        front = zc + d * 0.62
    elif world == 4:  # six-sided volcano
        md.cone("body", 0.62 * w, 0.36 * w, h, (0, -top, zc), seg=6, flat=(1, 1, 0.8))
        md.cone("flap", 0.68 * w, 0.62 * w, h * 0.16, (0, -top, zc), seg=6, flat=(1, 1, 0.8))
        front = zc + 0.42 * w * 0.8
    elif world == 5:  # little planet
        md.ball("body", (w * 1.08, w * 1.08, w * 0.96), (0, 0, zc), seg=22, rings=14)
        md.ring("flap", 0.5 * w, 0.06, (0, 0, zc), rot=S(1.04, 1, 0.94))
        front = zc + w * 0.47
    elif world == 6:  # faceted gem
        md.cone("body", 0.52 * w, 0.52 * w, h * 0.56, (0, -h * 0.28, zc), seg=6, flat=(1, 1, 0.82))
        md.cone("flap", 0.52 * w, 0.16 * w, h * 0.26, (0, h * 0.28, zc), seg=6, flat=(1, 1, 0.82))
        md.cone("flap", 0.2 * w, 0.52 * w, h * 0.24, (0, -h * 0.52, zc), seg=6, flat=(1, 1, 0.82))
        front = zc + 0.45 * w * 0.82
    elif world == 7:  # small temple
        md.box("body", (w * 0.94, h * 0.86, d), (0, 0, zc), r=0.06)
        for side in (-1, 1):
            for zz in (0.12, d - 0.02):
                md.cone("flap", 0.1, 0.09, h * 0.8, (side * w * 0.47, -h * 0.4, zz), seg=10)
        md.box("metal", (w * 1.14, 0.12, d * 1.12), (0, -h * 0.45, zc), r=0.03)
        md.box("metal", (w * 1.14, 0.12, d * 1.12), (0, h * 0.43, zc), r=0.03)
        md.plate("flap", [(-w * 0.56, h * 0.47), (w * 0.56, h * 0.47), (0, h * 0.47 + 0.34 * k)], d * 0.9, T(0, 0, zc))
        top = h * 0.47 + 0.3 * k
    else:  # apeiron: a cube breaking into smaller cubes
        md.box("body", (w * 0.98, h * 0.82, d), (0, -0.04, zc), r=0.05)
        for i in range(3 + slot):
            a = i * 2.4
            s = 0.2 + 0.05 * (i % 3)
            md.box("flap" if i % 2 else "body", (s, s, s), (math.cos(a) * w * 0.56, math.sin(a) * h * 0.46, zc + 0.12 * (i % 3)), r=0.03, rot=RZ(i * 23) @ RY(i * 31))

    # straps against the wearer's back
    for side in ((-1, 1) if slot > 1 else (1,)):
        x = side * w * 0.27
        md.tube("strap", [(x, h * 0.36, 0.06), (x, h * 0.3, -0.12), (x, -h * 0.05, -0.16), (x, -h * 0.38, 0.05)], 0.07, 0.07, seg=8)

    # slot gear
    if slot == 1:  # drawstring neck
        md.cone("strap", 0.17 * w, 0.17 * w, 0.1, (0, top - 0.03, zc), seg=12)
        md.cone("flap", 0.15 * w, 0.27 * w, 0.24, (0, top + 0.04, zc), seg=12)
        for side in (-1, 1):
            md.tube("accent", [(side * 0.08, top + 0.02, zc + 0.16 * w), (side * 0.2, top - 0.22, front * 0.96), (side * 0.22, top - 0.42, front + 0.02)], 0.035, 0.035, seg=6)
            md.ball("accent", (0.13, 0.13, 0.13), (side * 0.22, top - 0.46, front + 0.02))
    else:  # front flap with a buckle
        md.box("flap", (w * 0.74, h * 0.34, 0.14), (0, h * 0.17, front - 0.01), r=0.07)
        md.box("strap", (0.17, h * 0.36, 0.08), (0, h * 0.06, front + 0.08), r=0.03)
        md.box("metal", (0.27, 0.22, 0.09), (0, -h * 0.06, front + 0.09), r=0.04)
    if slot >= 3:  # pocket and carry handle
        md.box("flap", (w * 0.6, h * 0.28, 0.24), (0, -h * 0.27, front + 0.02), r=0.09)
        md.box("accent", (w * 0.62, 0.09, 0.27), (0, -h * 0.17, front + 0.02), r=0.03)
        md.tube("strap", [(-0.2, top - 0.05, 0.16), (-0.16, top + 0.2, 0.14), (0.16, top + 0.2, 0.14), (0.2, top - 0.05, 0.16)], 0.05, 0.05, seg=8)
    if slot >= 4:  # bedroll on top, tanks on the sides
        roll = T(-w * 0.52, top + 0.13, zc + 0.05) @ RZ(-90)
        md.cone("accent", 0.21, 0.21, w * 1.04, m=roll, seg=14)
        for t in (0.2, 0.76):
            md.cone("strap", 0.23, 0.23, 0.09, (0, w * 1.04 * t, 0), m=roll, seg=14)
        for side in (-1, 1):
            x = side * (w * 0.5 + 0.12)
            md.cone("metal", 0.14, 0.14, h * 0.42, (x, -h * 0.34, zc), seg=10)
            md.ball("glow", (0.27, 0.2, 0.27), (x, h * 0.09, zc))

    # world emblem on the flap (slot 2 and up)
    if slot >= 2:
        ey, ez = h * 0.22, front + 0.08
        if world == 1:
            for i in range(5):
                a = i / 5 * math.tau
                md.ball("accent", (0.15, 0.15, 0.08), (w * 0.24 + math.cos(a) * 0.1, ey + math.sin(a) * 0.1, ez))
            md.ball("metal", (0.12, 0.12, 0.1), (w * 0.24, ey, ez + 0.03))
        elif world == 2:
            md.cone("accent", 0.17, 0.0, 0.26, (w * 0.24, ey - 0.13, ez), seg=4, flat=(1, 1, 0.5))
        elif world == 3:
            for i in range(3):
                md.box("accent", (0.05, 0.32, 0.05), (w * 0.24, ey, ez), r=0.01, rot=RZ(i * 60))
        elif world == 4:
            md.cone("glow", 0.12, 0.0, 0.32, (w * 0.24, ey - 0.12, ez), seg=8, flat=(1, 1, 0.6))
        elif world == 5:
            star = [(math.cos(math.pi / 2 + i * math.pi / 5) * (0.17 if i % 2 == 0 else 0.075), math.sin(math.pi / 2 + i * math.pi / 5) * (0.17 if i % 2 == 0 else 0.075)) for i in range(10)]
            md.plate("glow", star, 0.07, T(w * 0.24, ey, ez))
        elif world == 6:
            md.cone("glow", 0.11, 0.0, 0.18, (w * 0.24, ey, ez), seg=4)
            md.cone("glow", 0.0, 0.11, 0.14, (w * 0.24, ey - 0.14, ez), seg=4)
        elif world == 7:
            for side in (-1, 1):
                for i in range(3):
                    md.ball("accent", (0.07, 0.15, 0.05), (w * 0.24 + side * (0.12 - i * 0.02), ey - 0.1 + i * 0.1, ez), rot=RZ(-side * 25))
        else:
            md.box("glow", (0.18, 0.18, 0.18), (w * 0.24, ey, ez), r=0.02, rot=RZ(45) @ RX(35))

    # slot 5: the world's crown piece
    if slot == 5:
        crown = top + 0.32
        if world == 1:  # sunflower
            for i in range(10):
                a = i / 10 * math.tau
                md.ball("glow", (0.17, 0.4, 0.09), m=T(0, crown + 0.36, zc) @ RZ(math.degrees(a)) @ T(0, 0.32, 0), seg=10, rings=7)
            md.ball("strap", (0.42, 0.42, 0.2), (0, crown + 0.36, zc))
        elif world == 2:  # winged sun disc
            md.cone("glow", 0.26, 0.26, 0.12, m=T(0, crown + 0.26, zc + 0.05) @ RX(90), seg=18)
            for side in (-1, 1):
                for i in range(3):
                    md.ball("accent", (0.2, 0.86 - i * 0.16, 0.08), m=T(side * 0.24, crown + 0.26 - i * 0.12, zc) @ RZ(-side * (72 + i * 8)) @ T(0, 0.42 - i * 0.07, 0), seg=10, rings=7)
        elif world == 3:  # ice spikes
            for i in range(-2, 3):
                md.cone("glow", 0.15, 0.0, 0.95 - abs(i) * 0.2, m=T(i * 0.25, crown - 0.1, zc) @ RZ(-i * 13), seg=6)
        elif world == 4:  # erupting crater
            md.cone("flap", 0.36, 0.28, 0.32, (0, crown - 0.1, zc), seg=6)
            for i in range(5):
                a = i / 5 * math.tau
                md.cone("glow", 0.12, 0.0, 0.62 + 0.14 * (i % 2), m=T(math.cos(a) * 0.12, crown + 0.16, zc + math.sin(a) * 0.12) @ RZ(-math.cos(a) * 22) @ RX(math.sin(a) * 22), seg=7)
        elif world == 5:  # accretion ring and moons
            md.ring("glow", w * 0.86, 0.06, (0, 0.05, zc), rot=RZ(18) @ RX(12))
            md.ball("accent", (0.28, 0.28, 0.28), (w * 0.82, 0.36, zc))
            md.ball("accent", (0.18, 0.18, 0.18), (-w * 0.84, -0.2, zc + 0.16))
        elif world == 6:  # crystal cluster
            for i, (x, tall, lean) in enumerate(((0, 1.0, 0), (-0.3, 0.72, 20), (0.3, 0.78, -18), (-0.52, 0.45, 38), (0.52, 0.5, -36))):
                md.cone("glow" if i % 2 == 0 else "accent", 0.16, 0.13, tall * 0.7, m=T(x, crown - 0.12, zc) @ RZ(lean), seg=6)
                md.cone("glow" if i % 2 == 0 else "accent", 0.13, 0.0, tall * 0.3, m=T(x, crown - 0.12, zc) @ RZ(lean) @ T(0, tall * 0.7, 0), seg=6)
        elif world == 7:  # golden wings and a bolt
            for side in (-1, 1):
                for i in range(4):
                    md.ball("metal", (0.24, 1.15 - i * 0.2, 0.09), m=T(side * w * 0.42, h * 0.2 - i * 0.1, 0.12) @ RZ(-side * (38 + i * 18)) @ T(0, 0.55 - i * 0.08, 0), seg=12, rings=8)
            md.plate("glow", [(0.08, 0.6), (-0.2, 0.18), (-0.02, 0.18), (-0.1, -0.16), (0.2, 0.3), (0.02, 0.3)], 0.1, T(0, crown + 0.12, zc))
        else:  # halo with orbiting cubes
            md.ring("glow", 0.62, 0.05, (0, crown + 0.36, zc))
            for i in range(6):
                a = i / 6 * math.tau
                md.box("glow" if i % 2 else "accent", (0.17, 0.17, 0.17), (math.cos(a) * 0.62, crown + 0.36, zc + math.sin(a) * 0.62), r=0.02, rot=RX(35) @ RZ(45))


# ── eggs ────────────────────────────────────────────────────────────────────


def egg_profile(t: float) -> float:
    """Radius (fraction of the half-width) at height fraction t (0 bottom .. 1 top):
    an ellipse with round ends, fuller below the middle and narrower on top."""
    u = 2 * t - 1
    return math.sqrt(max(0.0, 1 - u * u)) * (1 - 0.16 * u) / 1.04


def egg_shell(md: Model, role: str, height: float, width: float, base_y: float, seg: int = 28, rings: int = 20) -> None:
    bm = md.bm(role)
    rows = []
    for i in range(1, rings):
        t = (1 - math.cos(math.pi * i / rings)) / 2  # denser rings near the round ends
        r = egg_profile(t) * width / 2
        y = base_y + t * height
        rows.append([bm.verts.new((r * math.cos(a), y, r * math.sin(a))) for a in (j / seg * math.tau for j in range(seg))])
    bottom = bm.verts.new((0, base_y, 0))
    top = bm.verts.new((0, base_y + height, 0))
    for i in range(len(rows) - 1):
        for j in range(seg):
            f = bm.faces.new((rows[i][j], rows[i][(j + 1) % seg], rows[i + 1][(j + 1) % seg], rows[i + 1][j]))
            f.smooth = True
    for j in range(seg):
        bm.faces.new((bottom, rows[0][(j + 1) % seg], rows[0][j])).smooth = True
        bm.faces.new((top, rows[-1][j], rows[-1][(j + 1) % seg])).smooth = True
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def on_shell(height: float, width: float, base_y: float, t: float, angle: float, lift: float = 0.0) -> tuple[Vector, Matrix]:
    r = egg_profile(t) * width / 2 + lift
    p = Vector((r * math.cos(angle), base_y + t * height, r * math.sin(angle)))
    normal = Vector((math.cos(angle), 0.35 * (0.5 - t) * -1.2, math.sin(angle))).normalized()
    rot = Vector((0, 1, 0)).rotation_difference(normal).to_matrix().to_4x4()
    return p, rot


def egg(md: Model, e: dict) -> None:
    H, W, B = 4.8, 3.0, -0.2  # voxel egg spans y 0..4.8 around root at 2.2
    egg_shell(md, "shell", H, W, B)
    kind = e["world"] if e["world"] not in ("temple", "hub") else e["id"].split("_")[0]
    spot_role = "glow" if e["minRebirths"] > 0 or e["paidRandom"] else "spots"
    if kind in ("meadow", "ascended"):
        for k in range(9):
            t = 0.25 + 0.55 * ((k * 0.37) % 1)
            p, rot = on_shell(H, W, B, t, k * 2.4, -0.03)
            md.ball(spot_role, (0.62, 0.62, 0.62), m=T(*p) @ rot @ S(1, 0.35, 1))
    elif kind in ("canyon", "heroic"):
        for t in (0.35, 0.6):
            r = egg_profile(t) * W / 2
            md.cone(spot_role, r + 0.04, r + 0.04, 0.28, (0, B + t * H - 0.14, 0), seg=24)
    elif kind in ("frost", "crystal", "prism"):
        for k in range(7):
            t = 0.55 + 0.3 * ((k * 0.61) % 1)
            p, rot = on_shell(H, W, B, t, k * 0.9, -0.1)
            md.cone(spot_role, 0.22, 0.0, 0.75, m=T(*p) @ rot, seg=6)
    elif kind in ("magma", "chaos"):
        for k in range(6):
            a = k / 6 * math.tau
            pts = []
            for i in range(5):
                t = 0.15 + i * 0.17
                ang = a + (0.18 if i % 2 else -0.18)
                p, _ = on_shell(H, W, B, t, ang, 0.0)
                pts.append(tuple(p))
            md.tube("glow", pts, 0.08, 0.05, seg=6)
    elif kind in ("cosmic", "omega"):
        md.ring("glow", W * 0.62, 0.07, (0, B + H * 0.45, 0), rot=RX(18) @ RZ(10))
        for k in range(8):
            t = 0.2 + 0.7 * ((k * 0.43) % 1)
            p, rot = on_shell(H, W, B, t, k * 2.1, -0.02)
            for a in range(0, 180, 60):
                md.box(spot_role, (0.42, 0.08, 0.1), m=T(*p) @ rot @ RY(a), r=0.02)
    elif kind in ("olympus", "titan"):
        r = egg_profile(0.4) * W / 2
        md.cone("gold", r + 0.05, r + 0.05, 0.3, (0, B + 0.4 * H - 0.15, 0), seg=24)
        for k in range(14):
            a = k / 14 * math.tau
            p, rot = on_shell(H, W, B, 0.47, a, 0.02)
            md.ball(spot_role, (0.3, 0.12, 0.5), m=T(*p) @ rot @ RY(40))
    elif kind == "apeiron":
        for k in range(14):
            t = 0.1 + 0.8 * ((k * 0.53) % 1)
            p, rot = on_shell(H, W, B, t, k * 1.7, 0.02)
            md.box("glow" if k % 2 else spot_role, (0.32, 0.32, 0.32), m=T(*p) @ rot @ RY(k * 23), r=0.02)
    else:  # mythic (gems) and anything new
        r = egg_profile(0.5) * W / 2
        md.cone("gold", r + 0.05, r + 0.05, 0.26, (0, B + 0.5 * H - 0.13, 0), seg=24)
        for k in range(4):
            p, rot = on_shell(H, W, B, 0.5, k / 4 * math.tau, 0.1)
            md.ball(spot_role, (0.42, 0.42, 0.42), m=T(*p) @ rot @ S(1, 0.6, 1), seg=6, rings=4)


# ── Blender scene, export, previews ─────────────────────────────────────────


def reset_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def to_objects(md: Model, collection) -> list:
    objects = []
    for role, bm in md.roles.items():
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bm.normal_update()
        for face in bm.faces:
            face.smooth = True
        for edge in bm.edges:
            if len(edge.link_faces) == 2 and edge.calc_face_angle(0.0) > math.radians(40):
                edge.smooth = False
        bm.transform(TO_BLENDER)
        mesh = bpy.data.meshes.new(f"{md.key}.{role}")
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(role, mesh)
        obj["role"] = role
        collection.objects.link(obj)
        objects.append(obj)
    return objects


def export_fbx(objects: list, path: Path) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.fbx(
        filepath=str(path),
        use_selection=True,
        object_types={"MESH"},
        axis_forward="-Z",
        axis_up="Y",
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_NONE",
        mesh_smooth_type="OFF",  # export split normals (sharp edges stay crisp)
        use_mesh_modifiers=True,
        add_leaf_bones=False,
        bake_anim=False,
        path_mode="STRIP",
    )


def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(name: str, rgb: tuple[int, int, int], glow: bool) -> bpy.types.Material:
    mat = bpy.data.materials.get(name)
    if mat:
        return mat
    mat = bpy.data.materials.new(name)
    if not mat.node_tree:  # Blender < 5 needs this; 5.x always has nodes
        mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    color = tuple(srgb_to_linear(c / 255) for c in rgb) + (1.0,)
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = 0.42
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.25
    if glow:
        bsdf.inputs["Emission Color"].default_value = color
        bsdf.inputs["Emission Strength"].default_value = 2.2
    return mat


def shade(rgb, k: float):
    return tuple(max(0, min(255, int(c * k))) for c in rgb)


def pet_colors(pet: dict) -> dict:
    look = pet["look"]
    glow = bool(look.get("glow"))
    return {
        "primary": (pet["primary"], False), "secondary": (pet["secondary"], False),
        "accent": (pet["accent"], glow), "glowAccent": (pet["accent"], True),
        "eye": (look.get("eye", INK), False), "white": (WHITE, False), "ink": (INK, False),
        "gold": (GOLD, True), "halo": (HALO, True),
    }


def pick_colors(p: dict) -> dict:
    return {
        "handle": (p["handle"], False), "grip": (shade(p["handle"], 0.7), False),
        "head": (p["head"], False), "headDark": (shade(p["head"], 0.78), False),
        "glow": (p["head"], True), "gem": ((255, 255, 255) if p["tier"] < 5 else shade(p["head"], 1.25), p["glow"]),
        "metal": (SILVER, False),
    }


def bag_colors(b: dict) -> dict:
    return {
        "body": (b["color"], False), "flap": (shade(b["color"], 0.72), False), "strap": ((74, 50, 34), False),
        "accent": (b["accent"], False), "glow": (b["accent"], True), "metal": ((236, 190, 80) if (b["tier"] - 1) // 5 == 6 else SILVER, False),
    }


def egg_colors(e: dict) -> dict:
    return {"shell": (e["shell"], False), "spots": (e["spots"], False), "glow": (e["spots"], True), "gold": (GOLD, True)}


def paint(objects: list, colors: dict, key: str) -> None:
    for obj in objects:
        rgb, glow = colors.get(obj["role"], ((255, 0, 255), False))
        obj.data.materials.append(material(f"{key}.{obj['role']}", rgb, glow))


def place(objects: list, x: float, z: float, center: Vector, yaw: float = 32, pitch: float = -14) -> None:
    """Centre the model (Roblox-space bounds centre) in its preview cell."""
    offset = TO_BLENDER @ center
    m = (
        Matrix.Translation((x, 0, z))
        @ Matrix.Rotation(math.radians(pitch), 4, "X")
        @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        @ Matrix.Translation(-offset)
    )
    for obj in objects:
        obj.matrix_world = m @ obj.matrix_world


def render(path: Path, cells: list[tuple[str, float, float]], width_units: float, height_units: float, center: tuple[float, float], px_per_unit: int = PPU) -> None:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = True
    scene.render.resolution_x = int(width_units * px_per_unit)
    scene.render.resolution_y = int(height_units * px_per_unit)
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("World")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.055, 0.045, 0.1, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 1.0
    scene.world = world

    cam_data = bpy.data.cameras.new("Camera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = max(width_units, height_units)
    cam = bpy.data.objects.new("Camera", cam_data)
    cam.location = (center[0], 60, center[1])
    cam.rotation_euler = (math.radians(90), 0, math.radians(180))
    scene.collection.objects.link(cam)
    scene.camera = cam

    for energy, rot in ((3.2, (50, 10, -35)), (1.0, (65, 0, 150))):
        sun_data = bpy.data.lights.new("Sun", "SUN")
        sun_data.energy = energy
        sun_data.angle = math.radians(8)
        sun = bpy.data.objects.new("Sun", sun_data)
        sun.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(sun)
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)


def label(path: Path, cells: list[tuple[str, float, float]], width_units: float, height_units: float, center: tuple[float, float], px_per_unit: int = PPU) -> None:
    try:
        from PIL import Image, ImageDraw, ImageFont
    except ImportError:
        return
    img = Image.open(path).convert("RGB")
    draw = ImageDraw.Draw(img)
    font_path = ROOT / "build" / "PressStart2P-Regular.ttf"
    font = ImageFont.truetype(str(font_path), 11) if font_path.exists() else ImageFont.load_default()
    for text, x, z in cells:
        px = (center[0] - x + width_units / 2) * px_per_unit  # camera looks along -Y
        py = (center[1] - z + height_units / 2) * px_per_unit
        w = draw.textlength(text, font=font)
        draw.text((px - w / 2, py + 2.45 * px_per_unit), text, font=font, fill=(235, 230, 255))
    img.save(path.with_suffix(".jpg"), quality=86, optimize=True)
    path.unlink()


def write_info(info: dict[str, dict]) -> None:
    lines = [
        "--!strict",
        "-- @generated by tools/blender/build_models.py: size and centre (studs, at",
        "-- scale 1, in the model's own space) of every mesh model. The game uses them",
        "-- to fit an imported mesh exactly where the voxel version would be.",
        "",
        "export type Info = { size: Vector3, center: Vector3 }",
        "",
        "local info: { [string]: Info } = {",
    ]
    def v3(values) -> str:
        clean = [0.0 if abs(x) < 0.0005 else x for x in values]  # no "-0.000"
        return "Vector3.new(" + ", ".join(f"{x:.3f}" for x in clean) + ")"

    for key in sorted(info):
        lines.append(f'\t["{key}"] = {{ size = {v3(info[key]["size"])}, center = {v3(info[key]["center"])} }},')
    lines += ["}", "", "return table.freeze(info)", ""]
    INFO.write_text("\n".join(lines))
    stylua = shutil.which("stylua")
    if stylua:  # keep the generated file identical to what CI's formatter expects
        subprocess.run([stylua, str(INFO)], check=False, cwd=ROOT)


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else sys.argv[1:]
    parser = argparse.ArgumentParser()
    parser.add_argument("--no-render", action="store_true")
    parser.add_argument("--only", default="")
    args = parser.parse_args(argv)
    only = {k for k in args.only.split(",") if k}

    config = json.loads(CONFIG.read_text())
    OUT.mkdir(parents=True, exist_ok=True)
    DOCS.mkdir(parents=True, exist_ok=True)

    jobs = []  # (key, builder, colors, label, group)
    for pet in config["pets"]:
        build = ARCHETYPES.get(pet["look"]["archetype"], blob)
        jobs.append((f"pet_{pet['id']}", lambda md, p=pet, b=build: b(md, p["look"]), pet_colors(pet), pet["name"], "pets"))
    shapes: set[int] = set()  # several pickaxe tiers share one shape
    for p in config["pickaxes"]:
        if p["mesh"] in shapes:
            continue
        shapes.add(p["mesh"])
        jobs.append((f"pick_{p['mesh']}", lambda md, p=p: pickaxe(md, p["mesh"], p["glow"]), pick_colors(p), p["name"].replace(" Pickaxe", ""), "items"))
    for b in config["backpacks"]:
        jobs.append((f"bag_{b['tier']}", lambda md, b=b: backpack(md, b["tier"]), bag_colors(b), b["name"], "bags"))
    for e in config["eggs"]:
        jobs.append((f"egg_{e['id']}", lambda md, e=e: egg(md, e), egg_colors(e), e["name"].replace(" Egg", ""), "items"))
    if only:  # a key (pet_fox) or a whole family (bag)
        jobs = [j for j in jobs if j[0] in only or j[0].split("_")[0] in only]

    info: dict[str, dict] = {}
    if INFO.exists() and only:  # partial runs update their own entries
        number = r"(-?[\d.]+)"
        vector = rf"Vector3\.new\({number}, {number}, {number}\)"
        for m in re.finditer(rf'\["(\w+)"\] = \{{\s*size = {vector},\s*center = {vector}', INFO.read_text(encoding="utf-8")):
            values = [float(m.group(i)) for i in range(2, 8)]
            info[m.group(1)] = {"size": tuple(values[:3]), "center": tuple(values[3:])}

    for group, cols, spacing in (("pets", 10, 6.2), ("items", 9, 6.0), ("bags", 5, 4.4)):
        group_jobs = [j for j in jobs if j[4] == group]
        if not group_jobs:
            continue
        reset_scene()
        collection = bpy.context.scene.collection
        cells = []
        for i, (key, build, colors, name, _) in enumerate(group_jobs):
            md = Model(key)
            build(md)
            lo, hi = md.bounds()
            info[key] = {"size": tuple(hi - lo), "center": tuple((hi + lo) / 2)}
            objects = to_objects(md, collection)
            export_fbx(objects, OUT / f"{key}.fbx")
            paint(objects, colors, key)
            col, row = i % cols, i // cols
            x, z = -col * spacing, -row * spacing
            center = (hi + lo) / 2
            if key.startswith("pick_"):
                place(objects, x, z, center, yaw=75, pitch=-8)
            elif group == "bags":
                place(objects, x, z, center, yaw=212)
            else:
                place(objects, x, z, center)
            cells.append((name[:12], x, z))
        print(f"{group}: exported {len(group_jobs)} models")
        if not args.no_render:
            rows = (len(group_jobs) + cols - 1) // cols
            width, height = cols * spacing, rows * spacing
            center = (-(cols - 1) * spacing / 2, -(rows - 1) * spacing / 2 - 0.3)
            path = DOCS / f"models_{group}.png"
            render(path, cells, width, height + 0.8, center)
            label(path, cells, width, height + 0.8, center)
            print(f"rendered {path.with_suffix('.jpg').relative_to(ROOT)}")

    write_info(info)
    print(f"wrote {INFO.relative_to(ROOT)} ({len(info)} models)")


if __name__ == "__main__":
    main()
