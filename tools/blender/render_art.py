"""Transparent cut-outs of our own models for the icon and thumbnails.

  .blendenv/Scripts/python tools/blender/render_art.py [name ...]

Writes build/art/<name>.png; tools/build_thumbs.py composes them.
"""

import json
import math
import sys
from pathlib import Path

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import build_models as bm  # noqa: E402

CONFIG = json.loads(bm.CONFIG.read_text())
PETS = {p["id"]: p for p in CONFIG["pets"]}
EGGS = {e["id"]: e for e in CONFIG["eggs"]}
BAGS = {b["tier"]: b for b in CONFIG["backpacks"]}
PICKS = {p["tier"]: p for p in CONFIG["pickaxes"]}
OUT = bm.ROOT / "build" / "art"

MINER = {
    "skin": ((255, 205, 160), False), "shirt": ((134, 84, 220), False), "strap": ((58, 62, 84), False),
    "pants": ((58, 62, 84), False), "boot": ((70, 46, 34), False), "helmet": ((255, 200, 40), False),
    "lamp": ((255, 250, 200), True), "ink": ((24, 20, 37), False), "white": ((255, 255, 255), False),
}


def miner(md: bm.Model, pose: str) -> None:
    """Our mascot: a blocky miner with a yellow helmet. Front is -Z."""
    md.box("shirt", (2, 2, 1), (0, 3, 0), r=0.14)
    md.box("strap", (2.06, 0.9, 1.06), (0, 2.35, 0), r=0.12)
    for x in (-0.62, 0.62):
        md.box("strap", (0.34, 1.9, 1.08), (x, 3.05, 0), r=0.06)
    md.box("skin", (1.25, 1.2, 1.2), (0, 4.62, 0), r=0.3)
    md.ball("helmet", (1.62, 1.3, 1.62), (0, 5.12, 0))
    md.cone("helmet", 0.98, 0.98, 0.14, (0, 5.0, 0), seg=24)
    md.box("ink", (0.5, 0.5, 0.2), (0, 5.42, -0.76), r=0.08)
    md.ball("lamp", (0.4, 0.4, 0.24), (0, 5.42, -0.88))
    for x in (-0.28, 0.28):
        md.ball("ink", (0.2, 0.34, 0.1), (x, 4.56, -0.6))
        md.ball("white", (0.08, 0.1, 0.06), (x + 0.04, 4.64, -0.65))
    md.ball("ink", (0.6, 0.34, 0.1), (0, 4.22, -0.59))
    md.box("white", (0.42, 0.11, 0.06), (0, 4.29, -0.64), r=0.03)
    arms = {"carry": (172, 172), "swing": (150, 128), "cheer": (165, 20)}[pose]
    for side, angle in zip((-1, 1), arms):
        m = bm.T(side * 1.5, 3.8, 0) @ bm.RZ(side * (6 if angle > 90 else 14)) @ bm.RX(angle)
        md.box("shirt", (0.96, 1.0, 0.96), (0, -0.4, 0), r=0.14, m=m)
        md.box("skin", (0.92, 1.1, 0.92), (0, -1.38, 0), r=0.14, m=m)
    legs = (42, -38) if pose != "cheer" else (4, -4)
    for side, angle in zip((-1, 1), legs):
        m = bm.T(side * 0.5, 2.05, 0) @ bm.RX(angle)
        md.box("pants", (0.96, 1.4, 0.96), (0, -0.65, 0), r=0.12, m=m)
        md.box("boot", (1.0, 0.66, 1.16), (0, -1.65, -0.08), r=0.14, m=m)


def add(build, colors: dict, at=(0, 0, 0), scale=1.0, yaw=0.0, roll=0.0, key="x") -> None:
    md = bm.Model(key)
    build(md)
    objects = bm.to_objects(md, bpy.context.scene.collection)
    bm.paint(objects, colors, f"{key}{len(bpy.data.objects)}")
    x, y, z = at
    m = (
        Matrix.Translation((x, -z, y)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
        @ Matrix.Rotation(math.radians(roll), 4, "Y") @ Matrix.Scale(scale, 4)
    )
    for obj in objects:
        obj.matrix_world = m @ obj.matrix_world


def pet(pet_id: str, **kw) -> None:
    p = PETS[pet_id]
    add(lambda md: bm.ARCHETYPES.get(p["look"]["archetype"], bm.blob)(md, p["look"]), bm.pet_colors(p), key=pet_id, **kw)


def egg(egg_id: str, **kw) -> None:
    add(lambda md: bm.egg(md, EGGS[egg_id]), bm.egg_colors(EGGS[egg_id]), key=egg_id, **kw)


def pick(tier: int, **kw) -> None:
    p = PICKS[tier]
    add(lambda md: bm.pickaxe(md, p["mesh"], p["glow"]), bm.pick_colors(p), key=f"pick{tier}", **kw)


def hero(pose: str, **kw) -> None:
    add(lambda md: miner(md, pose), MINER, key="miner", **kw)


def ore(at, scale, body, gem) -> None:
    def build(md: bm.Model) -> None:
        md.box("rock", (4, 4, 4), (0, 2, 0), r=0.25)
        for i, (x, y, z) in enumerate(((-1, 3.0, -2), (1.1, 1.5, -2), (0.1, 2.3, -2.05), (2, 2.6, -0.8), (2, 1.2, 0.8), (-0.6, 4, 0.2), (1, 4, -0.9))):
            md.box("gem", (0.95, 0.95, 0.95), (x, y, z), r=0.1, rot=bm.RZ(20 * i) @ bm.RX(25))
    add(build, {"rock": (body, False), "gem": (gem, True)}, at=at, scale=scale, yaw=18, key="ore")


def scene_carry() -> None:
    hero("carry", yaw=-24)
    egg("mythic_egg", at=(0, 6.15, 0), scale=1.75, yaw=-20, roll=5)


def scene_fox() -> None:
    pet("fox", yaw=-34, scale=1.0)


def scene_dragon() -> None:
    pet("galaxy_dragon", yaw=-30)


def scene_unique() -> None:
    pet("pneumo", yaw=-26)


def scene_swing() -> None:
    yaw = math.radians(-20)
    x, z = -1.72, -0.55  # the raised hand, before the miner is turned
    hero("cheer", yaw=-20)
    pick(5, at=(x * math.cos(yaw) + z * math.sin(yaw), 6.6, z * math.cos(yaw) - x * math.sin(yaw)), scale=1.7, yaw=62, roll=8)


def scene_ores() -> None:
    ore((0, 0, 0), 1.0, (112, 120, 112), (40, 230, 110))
    ore((-5.2, 0, 1.6), 0.8, (90, 80, 120), (255, 90, 220))
    ore((4.6, 0, 2.2), 0.72, (120, 116, 112), (255, 150, 50))


def scene_bunny() -> None:
    pet("bunny", yaw=26)


SCENES = {k[6:]: v for k, v in list(globals().items()) if k.startswith("scene_")}


def render(name: str) -> None:
    bm.reset_scene()
    SCENES[name]()
    scene = bpy.context.scene
    bpy.context.view_layer.update()
    pts = [o.matrix_world @ Vector(c) for o in scene.objects if o.type == "MESH" for c in o.bound_box]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    center, radius = (lo + hi) / 2, (hi - lo).length / 2
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 60
    cam = bpy.data.objects.new("Cam", cam_data)
    direction = Vector((0.0, 1.0, 0.16)).normalized()
    cam.location = center + direction * radius * 3.5
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam
    # zoom and shift so the subject fills the frame
    bpy.context.view_layer.update()
    seen = [world_to_camera_view(scene, cam, p) for p in pts]
    us, vs = [p.x for p in seen], [p.y for p in seen]
    zoom = 0.96 / max(max(us) - min(us), max(vs) - min(vs))
    cam_data.lens *= zoom
    cam_data.shift_x = ((max(us) + min(us)) / 2 - 0.5) * zoom
    cam_data.shift_y = ((max(vs) + min(vs)) / 2 - 0.5) * zoom
    for energy, rot in ((4.2, (48, 0, 150)), (1.6, (60, 0, 220)), (2.6, (-50, 0, 180))):
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.energy = energy
        sun.data.angle = math.radians(6)
        sun.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.7, 1, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.55
    scene.world = world
    scene.render.resolution_x = scene.render.resolution_y = 900
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 12
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = 900
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(OUT / f"{name}.png")
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for scene_name in sys.argv[1:] or SCENES:
        render(scene_name)
        print("ok", scene_name, flush=True)
