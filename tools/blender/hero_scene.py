"""
Rendert eine Beispiel-Szene mit vielen Modellen zusammen (nur Vorschau, kein Export).
Aufruf: python tools/blender/hero_scene.py [ausgabe.png]
"""

import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

import build_all  # noqa: E402
import lib  # noqa: E402
from lib import RX, RY, T  # noqa: E402


def place(item_id, x, z, yaw=0.0, opts=None):
    fn, _ = build_all.REGISTRY[item_id]
    mb = lib.ModelBuilder(item_id)
    fn(mb)
    objs = mb.finalize(markers=False)
    lib.to_blender_space(objs)
    world = RX(math.pi / 2) @ T(x, 0, z) @ RY(yaw) @ RX(-math.pi / 2)
    for ob in objs:
        ob.matrix_world = world @ ob.matrix_world
    return objs


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "out", "previews", "_Park.png")
    build_all.load_registry()
    lib.reset()
    allobjs = []
    # Wege: Hauptweg vom Eingang nach hinten, Querweg
    for z in range(-44, 36, 4):
        for x in (-2, 2):
            allobjs += place("PathCobble" if abs(z + 6) > 6 else "PathMarble", x, z)
    for x in range(-26, 30, 4):
        if abs(x) > 4:
            for z in (-8, -4):
                allobjs += place("PathBrick", x, z)
    allobjs += place("Entrance", 0, 40)
    allobjs += place("Carousel", -16, 14)
    allobjs += place("Teacups", 17, 16)
    allobjs += place("Burger", -9, 28, math.pi / 2)
    allobjs += place("IceCream", 9, 28, -math.pi / 2)
    allobjs += place("Popcorn", -9, -18, math.pi / 2)
    allobjs += place("Toilet", 9, -18, -math.pi / 2)
    allobjs += place("FerrisWheel", -20, -30, 0.25)
    allobjs += place("InfernoDrop", 30, -24)
    allobjs += place("PondLarge", -36, 2)
    allobjs += place("BridgeStone", -36, 2, math.pi / 2)
    allobjs += place("Fountain", 0, -6)
    for z in (-36, -20, 4, 20, 32):
        allobjs += place("Lamp", -5, z)
        allobjs += place("Lamp", 5, z)
    for (x, z) in ((-6, 22), (6, 6), (-6, -28)):
        allobjs += place("Bench", x, z, math.pi / 2 if x < 0 else -math.pi / 2)
    allobjs += place("Bin", 6, 22)
    trees = [("TreeOak", -26, 32), ("TreePine", 26, 34), ("TreeCherry", -30, 22), ("TreeGiant", 30, 2), ("TreePalm", 22, 30),
             ("TreeOak", -44, -16), ("TreePine", 40, -44), ("TreeCherry", 14, -2), ("TreeOak", -12, 0), ("TreePine", -44, 22)]
    for (t, x, z) in trees:
        allobjs += place(t, x, z, (x * 13 % 7) / 7 * math.pi)
    for (x, z) in ((-24, 30), (24, 22), (-6, 34), (6, 34)):
        allobjs += place("FlowerBed", x, z)
    for x in (-14, -10, 10, 14):
        allobjs += place("Hedge", x, 38)
    scene = bpy.context.scene
    lib.render_preview(allobjs, out, size=(1600, 900), samples=48, yaw=24, pitch=30, dist_scale=1.05, focus=None)


if __name__ == "__main__":
    main()
