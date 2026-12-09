"""
Rendert Vorschaubilder der ganzen Parkwelt (Blender, Cycles) aus denselben Daten wie das Spiel
(tools/world/build_layout.py) und mit den echten Blender-Modellen (tools/blender/*.py).

Aufruf (Blender-Python):  python tools/world/render_world.py [samples]
Ausgabe: tools/world/out/Welt_Uebersicht.png, Welt_Grundstueck.png, Welt_Platz.png
"""

import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
BLENDER_DIR = os.path.join(os.path.dirname(HERE), "blender")
sys.path.insert(0, BLENDER_DIR)
sys.path.insert(0, HERE)

import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import build_all  # noqa: E402
import build_layout as BL  # noqa: E402
import lib  # noqa: E402
from common import m  # noqa: E402
from lib import RX, RY, T  # noqa: E402

TO_BL = RX(math.pi / 2)
templates = {}
count = [0]


def template(item_id):
    if item_id in templates:
        return templates[item_id]
    fn, _ = build_all.REGISTRY[item_id]
    mb = lib.ModelBuilder(item_id)
    fn(mb)
    objs = mb.finalize(markers=False)
    lib.to_blender_space(objs)
    for ob in objs:
        ob.hide_render = True
        ob.hide_viewport = True
    templates[item_id] = objs
    return objs


def place(item_id, x, y, z, yaw=0.0, scale=1.0, sx=1.0):
    """Modell in Roblox-Koordinaten aufstellen (yaw wie CFrame.Angles(0, yaw, 0))."""
    mat = TO_BL @ T(x, y, z) @ RY(yaw) @ Matrix.Diagonal((sx * scale, scale, scale, 1.0)) @ RX(-math.pi / 2)
    for src in template(item_id):
        ob = src.copy()
        ob.hide_render = False
        ob.hide_viewport = False
        ob.matrix_world = mat
        bpy.context.scene.collection.objects.link(ob)
        count[0] += 1


def facing(q):
    return (q + 2) * math.pi / 2


def build_scene(mb):
    """Boden, Straßen, Platz, Parkplätze, Seen, Grundstücksböden (ein großes Szenen-Mesh)."""
    asphalt = m("concrete", "4a4b52")
    walk = m("concrete", "cdc8c0")
    mark = m("paint", "f3f1ea")
    grass_plot = m("grass", "86cf63")
    mb.box((2900, 1, 2900), T(0, -0.7, 0), m("grass", "6eb553"), bevel=0)
    W, AW = BL.ROAD_W, BL.ASPHALT_W
    SW = (W - AW) / 2
    straights, junctions, arcs = BL.build_roads()

    def road(a, b):
        a, b = Vector(a), Vector(b)
        L = (b - a).length
        mm = lib.look_at((a + b) / 2, b)
        mb.box((AW, 1, L), mm @ T(0, -0.45, 0), asphalt, bevel=0)
        for side in (-1, 1):
            mb.box((SW, 1, L), mm @ T(side * (AW / 2 + SW / 2), -0.05, 0), walk, bevel=0)
        n = int(L // 14)
        for i in range(n):
            t = -L / 2 + (i + 0.5) * L / n
            mb.box((0.5, 0.05, 6), mm @ T(0, 0.08, t), mark, bevel=0)

    for (x1, z1, x2, z2, _) in straights:
        road((x1, 0, z1), (x2, 0, z2))
    for (x, z) in junctions:
        mb.box((W, 1, W), T(x, -0.45, z), asphalt, bevel=0)
    for (cx, cz, r, a0, a1) in arcs:
        steps = 12
        for i in range(steps):
            t0 = math.radians(a0 + (a1 - a0) * i / steps)
            t1 = math.radians(a0 + (a1 - a0) * (i + 1) / steps)
            tm = (t0 + t1) / 2
            d = Vector((math.cos(tm), 0, math.sin(tm)))
            tan = Vector((-math.sin(tm), 0, math.cos(tm)))
            for (rr, w, y, mat) in ((r, AW, -0.45, asphalt), (r - AW / 2 - SW / 2, SW, -0.05, walk), (r + AW / 2 + SW / 2, SW, -0.05, walk)):
                pos = Vector((cx, 0, cz)) + d * rr
                chord = 2 * (rr + w / 2) * math.sin(abs(t1 - t0) / 2) + 0.3
                mb.box((w, 1, chord), lib.look_at(pos, pos + tan) @ T(0, y, 0), mat, bevel=0)
    P = BL.PLAZA
    mb.box((2 * P, 1, 2 * P), T(0, -0.3, 0), m("cobble", "e6d8c4"), bevel=0)
    for i, (r, col) in enumerate(((84, "f5c63c"), (64, "ef7fb4"), (44, "2fb3a8"))):
        mb.cyl(2 * r, 0.1, T(0, 0.21 + i * 0.01, 0), m("paint", col), seg=64, bevel=0)
        mb.cyl(2 * r - 8, 0.1, T(0, 0.215 + i * 0.01, 0), m("cobble", "e6d8c4"), seg=64, bevel=0)
    return asphalt, mark, grass_plot


def main():
    samples = int(sys.argv[1]) if len(sys.argv) > 1 else 24
    rng = random.Random(20261209)
    build_all.load_registry()
    lib.reset()
    plots, lots, lakes = BL.build_layout()
    straights, junctions, arcs = BL.build_roads()
    grid = BL.Grid()
    mb = lib.ModelBuilder("Scene")
    asphalt, mark, grass_plot = build_scene(mb)
    # Parkplätze
    lot_rng = random.Random(20261209)
    lots_out = []
    for lot in lots:
        spots, lines, cars = BL.lot_spots(lot, lot_rng)
        x1, z1, x2, z2 = lot["rect"]
        mb.box((x2 - x1, 1, z2 - z1), T((x1 + x2) / 2, -0.45, (z1 + z2) / 2), m("concrete", "55565d"), bevel=0)
        for ln in lines:
            a, b = Vector((ln[0], 0, ln[1])), Vector((ln[2], 0, ln[3]))
            mb.box((0.35, 0.05, (b - a).length), lib.look_at((a + b) / 2, b) @ T(0, 0.08, 0), mark, bevel=0)
        lots_out.append(cars)
    # Seen
    for (x, z, r) in lakes:
        mb.cyl(2 * r + 7, 0.6, T(x, -0.4, z), m("sand", "e6d2a0"), seg=48, bevel=0)
        mb.cyl(2 * r, 0.6, T(x, -0.1, z), m("water", "3fa0dc"), seg=48, bevel=0)
    # Grundstücke: Boden als Prisma aus der Umrisslinie
    CELL = BL.CELL
    for p in plots:
        s = BL.SHAPES[p["tier"]]
        poly = []
        for (cx, cz) in s["outline"]:
            wx, wz = BL.plot_local_to_world(p, cx * CELL, cz * CELL)
            poly.append((wx, wz))
        mb.prism(poly, 1.0, T(0, -0.49, 0), grass_plot, bevel=0)
    objs = mb.finalize(markers=False)
    lib.to_blender_space(objs)

    # Zäune und Tore
    for p in plots:
        s = BL.SHAPES[p["tier"]]
        poly = [(x * CELL, z * CELL) for x, z in s["outline"]]
        area = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly))) / 2
        outward = -1 if area > 0 else 1
        D = s["d"] * CELL
        ex = (s["core"][0] + BL.ENTRANCE_CORE[0]) * CELL
        g1, g2 = ex, ex + BL.ENTRANCE_CORE[2] * CELL

        def run(a, b):
            a, b = Vector(a), Vector(b)
            L = (b - a).length
            if L < 0.5:
                return
            d = (b - a).normalized()
            n = max(1, int(L / 16 + 0.5))
            seg = L / n
            for i in range(n):
                c = a + d * (seg * (i + 0.5))
                wx, wz = BL.plot_local_to_world(p, c.x, c.y)
                ang = math.atan2(-d.y, d.x)  # Richtung im Grundstück -> Drehung
                yaw = ang + p["q"] * math.pi / 2
                place("MetalFence", wx, 0, wz, yaw, sx=seg / 16)

        for i in range(len(poly)):
            a, b = Vector(poly[i]), Vector(poly[(i + 1) % len(poly)])
            d = (b - a).normalized()
            nrm = Vector((-d.y, d.x)) * outward * 0.4
            a, b = a + nrm, b + nrm
            if abs(a.y - D - 0.4 * outward * 0) < 1 and abs(poly[i][1] - D) < 0.01 and abs(poly[(i + 1) % len(poly)][1] - D) < 0.01:
                lo, hi = (a, b) if a.x < b.x else (b, a)
                run((lo.x, lo.y), (g1, lo.y))
                run((g2, lo.y), (hi.x, hi.y))
            else:
                run(a, b)
        # Eingangsportal
        gx, gz = BL.plot_local_to_world(p, (g1 + g2) / 2, D - 4)
        place("Entrance", gx, 0, gz, p["q"] * math.pi / 2)
        # Freie Grundstücke: Schild; ein paar Grundstücke mit Park
        sx_, sz_ = BL.plot_local_to_world(p, (g1 + g2) / 2 + 14, D + 2.5)
        place("ForSaleSign", sx_, 0.45, sz_, p["q"] * math.pi / 2 + math.pi)

    # Beispielparks auf zwei Grundstücken (damit man sieht, wie es bebaut aussieht)
    demo = {1: [("Carousel", 20, 20), ("Teacups", 8, 26), ("SnackStall", 30, 30), ("TreeCherry", 4, 6), ("TreeOak", 34, 6)],
            2: [("FerrisWheel", 50, 30), ("WoodenCoaster", 40, 50), ("Carousel", 30, 58), ("IceCream", 58, 60), ("TreeOak", 70, 40), ("TreeCherry", 14, 50)]}
    for p in plots:
        for (iid, cx, cz) in demo.get(p["index"], []):
            wx, wz = BL.plot_local_to_world(p, cx * CELL, cz * CELL)
            place(iid, wx, 0, wz, p["q"] * math.pi / 2)
    # Autos
    car_ids = ["CarHatch", "CarSedan", "CarVan", "CarSUV", "CarSedan", "CarHatch"]
    for cars in lots_out:
        for (cx, cz, q, c) in cars:
            place(car_ids[c % 6], cx, 0.05, cz, facing(q) + rng.uniform(-0.04, 0.04))
    # Laternen
    for (x, z, q) in BL.lamps_along(straights, junctions, arcs, plots, grid):
        place("StreetLamp", x, 0.45, z, facing(q))
    # Natur: Bäume wie im Spiel (gleicher Zufall wie build_layout)
    grid2 = BL.Grid()
    for r in BL.road_rects(straights, junctions, arcs):
        grid2.mark_rect(r, "road", check=False)
    for (cx, cz, r, a0, a1) in arcs:
        grid2.mark_points(BL.arc_points(cx, cz, r, a0, a1, BL.ROAD_W), "road", check=False)
    grid2.mark_rect((-BL.PLAZA, -BL.PLAZA, BL.PLAZA, BL.PLAZA), "plaza", check=False)
    for p in plots:
        grid2.mark_points(BL.plot_cells_world(p), "plot%d" % p["index"], check=False)
    rng_l = random.Random(20261209)
    for lot in lots:
        grid2.mark_rect(lot["rect"], "lot", check=False)
        BL.lot_spots(lot, rng_l)
    for (x, z, r) in lakes:
        grid2.mark_rect((x - r - 4, z - r - 4, x + r + 4, z + r + 4), "lake", check=False)
    grid2.mark_rect((20, -176, 48, -140), "busstop", check=False)
    BL.lamps_along(straights, junctions, arcs, plots, grid2)
    trees, rocks = BL.build_nature(grid2, rng_l, plots, lots, lakes)
    for (x, z, kind, s, yaw) in trees:
        place(kind, x, -0.2, z, yaw, scale=s)
    mountains, tunnels = BL.build_mountains(rng_l)
    for (x, z, s, yaw, v) in mountains:
        place(["MountainA", "MountainB", "MountainC"][v % 3], x, -2, z, yaw, scale=s)
    for (x, z, q) in tunnels:
        f = Vector((math.sin(facing(q)) * -1, 0, math.cos(facing(q)) * -1))
        place("TunnelPortal", x - f.x * 15, 0, z - f.z * 15, facing(q))
    # Platz
    L = {"spawn": (0, 70), "visitorCenter": (0, 100, 2), "tourStop": (30, -150, 3), "mapBoard": (-40, 44, 0)}
    place("Fountain", 0, 0.2, 0, 0, scale=2.5)
    place("VisitorCenter", 0, 0.2, 100, facing(2))
    place("BusStop", 30, 0.05, -150, facing(3))
    place("MapBoard", -40, 0.2, 44, facing(0))
    for x in (-100, 100):
        for z in (-100, 100):
            place("TreeCherry", x, 0.2, z, rng.uniform(0, 6), scale=2.6)
    # Tour-Bus auf der Ringstraße
    tour = BL.build_tour()
    i = 200
    a, b = Vector((tour[i][0], 0, tour[i][1])), Vector((tour[i + 2][0], 0, tour[i + 2][1]))
    d = (b - a).normalized()
    place("TourBus", a.x, 0.05, a.z, math.atan2(-d.x, -d.z))
    print("Objekte:", count[0])

    out = os.path.join(HERE, "out")
    shots = [
        ("Welt_Uebersicht.png", Vector((700, 820, 900)), Vector((0, 0, -40)), 28),
        ("Welt_Grundstueck.png", Vector((120, 95, -330)), Vector((360, 0, -500)), 30),
        ("Welt_Platz.png", Vector((-150, 110, -260)), Vector((10, 0, -40)), 30),
    ]
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x, scene.render.resolution_y = 1600, 900
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Punchy"
    world = bpy.data.worlds.new("W")
    scene.world = world
    bg = world.node_tree.nodes["Background"]
    sky = world.node_tree.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "MULTIPLE_SCATTERING"
        sky.sun_elevation = math.radians(40)
        sky.sun_disc = False
    except Exception:
        pass
    world.node_tree.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.9
    try:
        sky.sun_rotation = math.radians(200)
    except Exception:
        pass
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 2.8
    sun.angle = math.radians(3)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(45), math.radians(10), math.radians(200))
    scene.collection.objects.link(so)
    cam = bpy.data.cameras.new("Cam")
    cam.clip_end = 8000
    co = bpy.data.objects.new("Cam", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    only = sys.argv[2:] if len(sys.argv) > 2 else None
    for name, eye_rb, target_rb, lens in shots:
        if only and name not in only:
            continue
        cam.lens = lens
        eye = TO_BL @ eye_rb
        tgt = TO_BL @ target_rb
        co.location = eye
        co.rotation_euler = (tgt - eye).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out, name)
        bpy.ops.render.render(write_still=True)
        print("Gerendert:", name)


if __name__ == "__main__":
    main()
