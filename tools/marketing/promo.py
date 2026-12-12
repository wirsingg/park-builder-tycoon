"""
Promo-Video + Thumbnail fuer Park Builder Tycoon (Blender, Cycles CPU).

Leeres Grundstueck -> Kameraflug auf den Spieler-Avatar -> hinter ihm ploppen Wege,
Fahrgeschaefte, Buden, Deko und Gaeste auf, alles faehrt -> Schwenk ueber den Park ->
Avatar springt, Schrift (wird spaeter per overlay.py auf die Bilder gelegt).

Aufruf:
  python tools/marketing/promo.py --out DIR --start 0 --end 869 [--scale 50] [--samples 16]
  python tools/marketing/promo.py --still THUMB.png --time 24.0 --samples 64
Alle Positionen in Roblox-Koordinaten (Y oben, Front -Z), Umrechnung nach Blender ueber conj().
"""

import argparse
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "blender"))

import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import build_all  # noqa: E402
import lib  # noqa: E402
from lib import RX, RY, RZ, T, V  # noqa: E402
from common import m  # noqa: E402

FPS = 30
DURATION = 29.0
B2R = RX(math.pi / 2)
R2B = RX(-math.pi / 2)


def conj(M):
    """Roblox-Raum-Matrix -> Blender-Raum-Matrix."""
    return B2R @ M @ R2B


def S(s, sy=None):
    sy = s if sy is None else sy
    return Matrix.Diagonal((s, sy, s, 1.0))


def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def smooth(x):
    x = clamp(x)
    return x * x * (3 - 2 * x)


def pop_curve(u):
    """0..1 Zeit seit Pop (0.45 s) -> Skalierung mit Ueberschwingen."""
    if u <= 0:
        return 0.0
    if u >= 1:
        return 1.0
    c1, c3 = 2.2, 3.2
    x = u - 1
    return 1 + c3 * x * x * x + c1 * x * x


POPS = []      # (zeit, art) fuer den Ton
ANIMS = []     # Funktionen f(t)


# ---------------------------------------------------------------------------
# Bauteile
# ---------------------------------------------------------------------------
_templates = {}


def template(item_id):
    """Baut ein Modell einmal und gibt [(gruppe, mesh)] zurueck (Meshes werden geteilt)."""
    if item_id in _templates:
        return _templates[item_id]
    fn, _ = build_all.REGISTRY[item_id]
    mb = lib.ModelBuilder(item_id)
    fn(mb)
    objs = mb.finalize(markers=False)
    lib.to_blender_space(objs)
    parts = []
    for ob in objs:
        parts.append((ob.name.split("__")[0], ob.data))
        bpy.data.objects.remove(ob)
    _templates[item_id] = parts
    return parts


def new_empty(name, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    if parent is not None:
        e.parent = parent
    return e


class Item:
    """Ein platziertes Objekt mit Wurzel (Position/Drehung/Pop) und optionalen Drehpunkten je Gruppe."""

    def __init__(self, parts, x, z, yaw=0.0, pop=None, y=0.0, pivots=None, name="Item", kind="small"):
        self.x, self.y, self.z, self.yaw = x, y, z, yaw
        self.pop = pop
        self.scale = 1.0
        self.root = new_empty(name)
        self.pivots = {}
        self.objs = []
        pivots = pivots or {}
        for pname, (pos, parent) in pivots.items():
            par = self.pivots[parent][0] if parent else self.root
            ppos = V(pos)
            base = ppos - (V(pivots[parent][0]) if parent else V(0, 0, 0))
            e = new_empty(name + "_" + pname, par)
            self.pivots[pname] = (e, ppos, base)
            e.matrix_basis = conj(T(base))
        for group, mesh in parts:
            ob = bpy.data.objects.new(name + "_" + group, mesh)
            bpy.context.scene.collection.objects.link(ob)
            key = None
            for pname in pivots:
                if group == pname or group.startswith(pname + ":") or _match(group, pname):
                    key = pname
                    break
            if key:
                e, ppos, _ = self.pivots[key]
                ob.parent = e
                ob.matrix_parent_inverse = conj(T(ppos)).inverted()
            else:
                ob.parent = self.root
            self.objs.append(ob)
        if pop is not None:
            POPS.append((pop, kind))
        self.set_root(1.0 if pop is None else 0.0)

    def set_root(self, s, extra=None, sy=None):
        M = T(self.x, self.y, self.z) @ RY(self.yaw)
        if extra is not None:
            M = M @ extra
        M = M @ S(max(s, 1e-4), sy if sy is not None else max(s, 1e-4))
        self.root.matrix_world = conj(M)
        hide = s < 0.01
        for ob in self.objs:
            ob.hide_render = hide

    def pose(self, pname, M):
        e, _, base = self.pivots[pname]
        e.matrix_basis = conj(T(base) @ M)

    def update_pop(self, t):
        if self.pop is None:
            return 1.0
        u = (t - self.pop) / 0.45
        s = pop_curve(u)
        # leichtes Quetschen beim Landen
        sy = s * (1 + 0.12 * math.sin(clamp(u) * math.pi * 2) * (1 - clamp(u))) if 0 < u < 1 else s
        self.set_root(s, sy=sy)
        return s


def _match(group, pname):
    # "Gondola3" -> Pivot "Gondola3"; Pivot "Swing*" passt auf Swing1..12
    if pname.endswith("*"):
        return group.startswith(pname[:-1])
    return False


def place(item_id, x, z, yaw=0.0, pop=None, kind="small", pivots=None):
    it = Item(template(item_id), x, z, yaw, pop, pivots=pivots, name=item_id, kind=kind)
    ANIMS.append(it.update_pop)
    return it


# ---------------------------------------------------------------------------
# Figuren (eigener Block-Avatar, R15-aehnliche Proportionen, Front -Z)
# ---------------------------------------------------------------------------
STAR = [(math.cos(math.pi / 2 + k * math.pi / 5) * (0.42 if k % 2 == 0 else 0.18),
         math.sin(math.pi / 2 + k * math.pi / 5) * (0.42 if k % 2 == 0 else 0.18)) for k in range(10)]


def build_figure(c, hero=False):
    mb = lib.ModelBuilder("Fig")
    mb.all_smooth = False
    skin, shirt, pants, shoe, hair = c["skin"], c["shirt"], c["pants"], c["shoe"], c["hair"]
    for sx, g in ((-1, "LegL"), (1, "LegR")):
        mb.box((0.96, 1.7, 0.98), T(sx * 0.5, 1.15, 0), m("fabric", pants), g, bevel=0.12)
        mb.box((1.0, 0.42, 1.15), T(sx * 0.5, 0.21, -0.06), m("rubber", shoe), g, bevel=0.14)
        mb.box((1.02, 0.1, 1.17), T(sx * 0.5, 0.05, -0.06), m("rubber", "f3f1ea"), g, bevel=0.03)
    g = "Torso"
    mb.box((2.0, 2.0, 1.0), T(0, 3.0, 0), m("fabric", shirt), g, bevel=0.18)
    if hero:
        mb.box((2.06, 0.36, 1.06), T(0, 2.2, 0), m("fabric", "7a4f30"), g, bevel=0.06)  # Werkzeuggurt
        mb.box((0.5, 0.36, 0.1), T(0, 2.2, -0.55), m("metal", "d4a93c"), g, bevel=0.03)
        mb.box((0.5, 0.55, 0.4), T(0.75, 1.95, -0.45), m("fabric", "a0673a"), g, bevel=0.08)
        mb.box((0.18, 0.7, 0.18), T(-0.85, 1.9, -0.55), m("metal", "a9b2bb"), g, bevel=0.04)  # Schraubenschluessel-Stiel
        mb.prism(STAR, 0.08, T(0, 3.35, -0.5) @ RX(math.pi / 2), m("paint", "f5c63c"), g)
    else:
        mb.box((2.02, 0.5, 1.02), T(0, 2.25, 0), m("fabric", pants), g, bevel=0.1)
    for sx, g in ((-1, "ArmL"), (1, "ArmR")):
        mb.box((0.94, 1.1, 0.94), T(sx * 1.5, 3.42, 0), m("fabric", shirt), g, bevel=0.14)
        mb.box((0.86, 1.0, 0.86), T(sx * 1.5, 2.42, 0), m("skin", skin), g, bevel=0.2)
    g = "Head"
    mb.box((0.6, 0.35, 0.6), T(0, 4.12, 0), m("skin", skin), g, bevel=0.1)
    mb.box((1.35, 1.25, 1.2), T(0, 4.85, 0), m("skin", skin), g, bevel=0.32, segments=3)
    zf = -0.61
    for sx in (-1, 1):
        mb.box((0.17, 0.3, 0.06), T(sx * 0.27, 4.98, zf), m("paint", "232428"), g, bevel=0.07)
        mb.box((0.06, 0.08, 0.03), T(sx * 0.27 + 0.03, 5.06, zf - 0.03), m("paint", "ffffff"), g, bevel=0.0)
        mb.box((0.22, 0.12, 0.03), T(sx * 0.45, 4.68, zf + 0.01), m("paint", "ff9aa8"), g, bevel=0.04)
    mb.torus(0.22, 0.045, T(0, 4.72, zf - 0.01) @ RX(math.pi / 2), m("paint", "232428"), g, seg=16, segr=4, arc=math.pi)
    if hero:
        # gelber Bauhelm mit Krempe
        mb.lathe([(0.0, 5.95), (0.45, 5.92), (0.7, 5.75), (0.78, 5.45), (0.8, 5.35), (0.0, 5.35)], T(0, 0, 0), m("paint", "f5c63c"), g, seg=24)
        mb.cyl(1.75, 0.09, T(0, 5.36, -0.08), m("paint", "f5c63c"), g, seg=24)
        mb.box((0.18, 0.12, 1.3), T(0, 5.9, 0), m("paint", "f08a2c"), g, bevel=0.04)
        mb.box((1.45, 0.3, 1.0), T(0, 5.3, 0.2), m("fabric", hair), g, bevel=0.12)
    else:
        style = c.get("style", 0)
        if style == 0:      # kurze Haare
            mb.box((1.45, 0.42, 1.3), T(0, 5.45, 0.06), m("fabric", hair), g, bevel=0.18)
            mb.box((1.45, 0.8, 0.3), T(0, 5.0, 0.55), m("fabric", hair), g, bevel=0.1)
        elif style == 1:    # Kappe
            mb.box((1.42, 0.45, 1.28), T(0, 5.45, 0.04), m("fabric", hair), g, bevel=0.2)
            mb.box((1.2, 0.08, 0.6), T(0, 5.3, -0.75), m("fabric", hair), g, bevel=0.03)
        else:               # lange Haare / Zopf
            mb.box((1.48, 0.45, 1.32), T(0, 5.45, 0.06), m("fabric", hair), g, bevel=0.18)
            mb.box((1.48, 1.3, 0.35), T(0, 4.75, 0.55), m("fabric", hair), g, bevel=0.14)
            mb.sphere(0.5, T(0, 5.6, 0.75), m("fabric", c.get("acc", "ef7fb4")), g, seg=10, rings=6)
    objs = mb.finalize(markers=False)
    lib.to_blender_space(objs)
    parts = [(ob.name.split("__")[0], ob.data) for ob in objs]
    for ob in objs:
        bpy.data.objects.remove(ob)
    return parts


FIG_PIVOTS = {
    "Torso": ((0, 2.0, 0), None),
    "Head": ((0, 4.0, 0), "Torso"),
    "ArmL": ((-1.5, 3.9, 0), "Torso"),
    "ArmR": ((1.5, 3.9, 0), "Torso"),
    "LegL": ((-0.5, 2.0, 0), None),
    "LegR": ((0.5, 2.0, 0), None),
}


class Figure(Item):
    def __init__(self, parts, x, z, yaw, pop, scale=1.0, name="Fig"):
        super().__init__(parts, x, z, yaw, pop, pivots=FIG_PIVOTS, name=name, kind="guest")
        self.base_scale = scale

    def limbs(self, armL=(0, 0), armR=(0, 0), legL=0.0, legR=0.0, torso=Matrix.Identity(4), head=Matrix.Identity(4)):
        """arm = (vorwaerts, seitwaerts) in Radiant; Bein = vorwaerts."""
        self.pose("ArmL", RX(armL[0]) @ RZ(-armL[1]))
        self.pose("ArmR", RX(armR[0]) @ RZ(armR[1]))
        self.pose("LegL", RX(legL))
        self.pose("LegR", RX(legR))
        self.pose("Torso", torso)
        self.pose("Head", head)

    def place_at(self, x, y, z, yaw, s):
        self.x, self.y, self.z, self.yaw = x, y, z, yaw
        self.set_root(s * self.base_scale)


# ---------------------------------------------------------------------------
# Szene
# ---------------------------------------------------------------------------
def setup_render(samples, scale):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = samples
    sc.cycles.use_adaptive_sampling = True
    sc.cycles.adaptive_threshold = 0.03
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.diffuse_bounces = 2
    sc.cycles.glossy_bounces = 2
    sc.cycles.transmission_bounces = 4
    sc.cycles.transparent_max_bounces = 4
    sc.render.use_persistent_data = True
    sc.render.resolution_x, sc.render.resolution_y = 1920, 1080
    sc.render.resolution_percentage = scale
    sc.render.film_transparent = False
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Punchy"
    sc.render.image_settings.file_format = "PNG"
    world = bpy.data.worlds.new("W")
    sc.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    sky = world.node_tree.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "MULTIPLE_SCATTERING"
        sky.sun_elevation = math.radians(40)
        sky.sun_rotation = math.radians(200)
        sky.sun_disc = False
    except Exception:
        pass
    world.node_tree.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.32
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 2.8
    sun.angle = math.radians(4)
    sun.color = (1.0, 0.94, 0.86)
    so = bpy.data.objects.new("Sun", sun)
    # Sonne von vorne-rechts-oben, damit der Avatar (blickt +Z) gut beleuchtet ist
    so.rotation_euler = (math.radians(46), 0, math.radians(200))
    sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("Cam")
    cam.clip_end = 6000
    cam.clip_start = 0.3
    co = bpy.data.objects.new("Cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    return co


def ground():
    def plane(size, z, mat, cx=0.0, cy=0.0, uvs=6.0):
        me = bpy.data.meshes.new("G")
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=size)
        uvl = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            for loop in f.loops:
                loop[uvl].uv = (loop.vert.co.x / uvs, loop.vert.co.y / uvs)
        bm.to_mesh(me)
        bm.free()
        me.materials.append(lib.get_material(mat))
        ob = bpy.data.objects.new("G", me)
        ob.location = (cx, cy, z)
        bpy.context.scene.collection.objects.link(ob)
    plane(2500, -0.05, m("grass", "6fb34f"), uvs=8)
    plane(48, 0.0, m("grass", "86cc5a"), uvs=6)   # Grundstueck (96 x 96), etwas heller


# Wegenetz (Mittelpunkte der 4er-Wegplatten)
def path_cells():
    cells = set()
    for z in range(46, -42, -4):
        for x in (-2, 2):
            cells.add((x, z))
    for zc in (10, -16):
        for x in range(-38, 39, 4):
            for dz in (-2, 2):
                cells.add((x, zc + dz))
    for xc in (-36, 36):
        for z in range(-18, 13, 4):
            for dx in (-2, 2):
                cells.add((xc + dx, z))
    return sorted(cells)


HERO_POS = (0.0, 30.0)

# Gaeste-Routen (geschlossene Polylinien, Wegmitte)
LOOP = [(0, 10), (36, 10), (36, -16), (0, -16), (-36, -16), (-36, 10), (0, 10)]
MAIN = [(0, 22), (0, -38)]


def polyline_pos(pts, d, closed):
    segs = []
    total = 0.0
    P = pts if not closed else pts
    for i in range(len(P) - 1):
        a, b = P[i], P[i + 1]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        segs.append((a, b, L))
        total += L
    if closed:
        d = d % total
        direction = 1
    else:
        period = 2 * total
        d = d % period
        direction = 1
        if d > total:
            d = period - d
            direction = -1
    for a, b, L in segs:
        if d <= L:
            u = d / L if L > 0 else 0
            x = a[0] + (b[0] - a[0]) * u
            z = a[1] + (b[1] - a[1]) * u
            dx, dz = (b[0] - a[0]) / L * direction, (b[1] - a[1]) / L * direction
            return x, z, dx, dz
        d -= L
    a, b, L = segs[-1]
    return b[0], b[1], 0, 1


def build_scene():
    rnd = random.Random(7)
    ground()
    # --- Zaun + Eingang (von Anfang an da) ---
    fence = template("MetalFence")
    for side in range(4):
        for k in range(6):
            c = -40 + k * 16
            if side == 0 and abs(c) < 16:
                continue
            if side == 0:
                Item(fence, c, 48, 0, None, name="Fence")
            elif side == 1:
                Item(fence, c, -48, 0, None, name="Fence")
            elif side == 2:
                Item(fence, 48, c, math.pi / 2, None, name="Fence")
            else:
                Item(fence, -48, c, math.pi / 2, None, name="Fence")
    for sx in (-1, 1):
        it = Item(fence, sx * 12, 48, 0, None, name="FenceS")
        it.set_root(1.0, extra=S(1.0, 1.0) @ Matrix.Diagonal((0.5, 1, 1, 1)))
    place("Entrance", 0, 50, 0)
    # --- Umgebung: Baeume ausserhalb, Berge ---
    for i in range(46):
        a = rnd.uniform(0, 2 * math.pi)
        r = rnd.uniform(62, 170)
        x, z = math.cos(a) * r, math.sin(a) * r
        if z > 40 and abs(x) < 30:
            continue
        place(rnd.choice(["TreeOak", "TreePine", "TreePine", "TreeGiant", "TreeCherry"]), x, z, rnd.uniform(0, 6.28))
    place("MountainA", -260, -520, 0.4)
    place("MountainB", 180, -600, 1.3)
    place("MountainC", 520, -380, 2.0)
    place("MountainB", -620, -260, 0.7)

    # --- Wege: Welle vom Avatar aus ---
    hx, hz = HERO_POS
    for (x, z) in path_cells():
        d = math.hypot(x - hx, z - hz)
        kind = "PathMarble" if (abs(x) <= 2 and 6 <= z <= 14) else ("PathCobble" if abs(x) <= 2 else "PathBrick")
        place(kind, x, z, 0, pop=6.0 + d * 0.016, kind="tile")

    # --- Fahrgeschaefte ---
    rides = {}
    rides["Carousel"] = place("Carousel", -22, -2, 0.3, pop=7.6, kind="big", pivots={"Rotor": ((0, 0, 0), None)})
    rides["Teacups"] = place("Teacups", 24, 25, 0, pop=8.2, kind="big",
                             pivots=dict({"Platform": ((0, 0, 0), None)},
                                         **{"Cup%d" % i: ((math.cos((i - 1) / 4 * math.pi * 2) * 5.4, 1.1, math.sin((i - 1) / 4 * math.pi * 2) * 5.4), "Platform") for i in range(1, 5)}))
    fw_piv = {"Wheel": ((0, 14, 0), None)}
    for i in range(1, 9):
        a = (i - 1) / 8 * math.pi * 2
        fw_piv["Gondola%d" % i] = ((math.cos(a) * 10, 14 + math.sin(a) * 10, 0), "Wheel")
    rides["FerrisWheel"] = place("FerrisWheel", -22, -34, 0, pop=8.8, kind="big", pivots=fw_piv)
    rides["InfernoDrop"] = place("InfernoDrop", 27, -34, 0.4, pop=9.4, kind="big", pivots={"Car": ((0, 0, 0), None)})
    rides["ChainTower"] = place("ChainTower", 21, -3, 0, pop=10.0, kind="big", pivots={"Carrier": ((0, 8, 0), None), "Swing*": ((0, 8, 0), None)})
    rides["SwingShip"] = place("SwingShip", -25, 27, math.pi / 2, pop=10.6, kind="big", pivots={"Boat": ((0, 14, 0), None)})

    # --- Buden ---
    place("Burger", -8, -25, 0, pop=11.0, kind="mid")
    place("IceCream", 8, -25, 0, pop=11.2, kind="mid")
    place("Popcorn", -13, 17, 0, pop=11.4, kind="mid")
    place("BalloonStall", 13, 17, 0, pop=11.6, kind="mid")
    place("Fountain", 0, 10, 0, pop=7.2, kind="mid")

    # --- Deko ---
    deco = []
    for z in (24, 4, -10, -22, -34):
        deco += [("Lamp", -5, z, 0), ("Lamp", 5, z, 0)]
    deco += [("FlowerBed", -8, 34, 0), ("FlowerBed", 8, 34, 0), ("FlowerBed", -8, 42, 0), ("FlowerBed", 8, 42, 0)]
    deco += [("Bench", -6, 2, math.pi / 2), ("Bench", 6, 2, -math.pi / 2), ("Bench", -6, -30, math.pi / 2)]
    deco += [("TreeCherry", -42, 42, 0), ("TreeOak", 42, 42, 1), ("TreePalm", 14, 40, 2), ("TreeCherry", -16, 40, 3),
             ("TreeOak", -42, -42, 1), ("TreePine", 42, -44, 0), ("TreeGiant", 0, -44, 2), ("TreeOak", 42, 10, 1),
             ("TreePine", -44, 0, 2), ("TreeCherry", 10, -6, 0.5), ("TreeOak", -10, -8, 1.5), ("Hedge", -14, 46, 0), ("Hedge", 14, 46, 0),
             ("Bin", 5, 18, 0), ("Bin", -5, -18, 0)]
    for (kid, x, z, yaw) in deco:
        place(kid, x, z, yaw, pop=11.9 + rnd.uniform(0, 1.0), kind="small")

    # --- Held ---
    hero_c = {"skin": "f2c9a0", "shirt": "2fb3a8", "pants": "1f3c78", "shoe": "d8343a", "hair": "6e4528"}
    hero = Figure(build_figure(hero_c, hero=True), HERO_POS[0], HERO_POS[1], math.pi, None, name="Hero")

    # --- Gaeste ---
    shirts = ["d8343a", "f08a2c", "f5c63c", "8fcf4a", "2f7fd8", "8a52c8", "ef7fb4", "f3f1ea", "3f9b46"]
    pantss = ["1f3c78", "232428", "4d535b", "7a4f30", "2f7fd8", "efe3c6"]
    skins = ["f2c9a0", "e0ac7e", "c68a5e", "8d5a3b", "ffdcb8"]
    hairs = ["232428", "6e4528", "d4a93c", "b0502a", "efe3c6", "2f7fd8", "ef7fb4"]
    guests = []
    for i in range(22):
        c = {"skin": rnd.choice(skins), "shirt": rnd.choice(shirts), "pants": rnd.choice(pantss), "shoe": rnd.choice(["232428", "f3f1ea", "2f7fd8", "d8343a"]),
             "hair": rnd.choice(hairs), "style": rnd.randint(0, 2), "acc": rnd.choice(shirts)}
        f = Figure(build_figure(c), 0, 0, 0, 12.8 + i * 0.04, scale=rnd.choice([0.8, 0.9, 1.0, 1.0]), name="Guest%d" % i)
        route = LOOP if i % 3 else MAIN
        guests.append((f, route, rnd.uniform(0, 300), rnd.uniform(5.0, 7.0), i % 2 == 0, rnd.random() < 0.3))
    balloon = template("ItemBalloon")
    for gi in range(len(guests)):
        f, route, off, speed, ccw, has_b = guests[gi]
        if has_b:
            b = Item(balloon, 0, 0, 0, None, name="Balloon")
            b.root.parent = f.pivots["ArmR"][0]
            b.root.matrix_parent_inverse = Matrix.Identity(4)
            b.root.matrix_basis = conj(T(0, -1.9 - 2.0, 0) @ T(0, 0, 0))
            # Ballon schwebt ueber der Hand
            b.root.matrix_basis = conj(T(0, -2.0, -0.3))
            guests[gi] = (f, route, off, speed, ccw, b)
    mascots = []
    for j, mid in enumerate(["MascotSunny", "MascotBruno", "MascotCloudy"]):
        mp = {"Torso": ((0, 2.2, 0), None), "Head": ((0, 5.4, 0), "Torso"), "ArmL": ((-1.6, 4.6, 0), "Torso"), "ArmR": ((1.6, 4.6, 0), "Torso"),
              "LegL": ((-0.8, 2.2, 0), None), "LegR": ((0.8, 2.2, 0), None)}
        it = Item(template(mid), 0, 0, 0, 13.0 + j * 0.25, pivots=mp, name=mid, kind="guest")
        mascots.append((it, LOOP, 40 + j * 70, 4.0))

    # ------------------------------------------------------------------
    # Animation
    # ------------------------------------------------------------------
    def ride_time(name, t):
        """Laufzeit seit Start (0.6 s nach dem Pop), mit sanftem Anlauf (integrierte Rampe)."""
        it = rides[name]
        t0 = it.pop + 0.6
        if t < t0:
            return 0.0
        ramp = 1.5
        x = t - t0
        return x - ramp / 2 if x > ramp else x * x / (2 * ramp)

    def anim_rides(t):
        u = ride_time("Carousel", t)
        rides["Carousel"].pose("Rotor", RY(-u * 1.1))
        u = ride_time("Teacups", t)
        rides["Teacups"].pose("Platform", RY(u * 0.8))
        for i in range(1, 5):
            rides["Teacups"].pose("Cup%d" % i, RY(-u * (2.2 + 0.4 * i)))
        u = ride_time("FerrisWheel", t)
        ang = u * 0.35
        rides["FerrisWheel"].pose("Wheel", RZ(ang))
        for i in range(1, 9):
            rides["FerrisWheel"].pose("Gondola%d" % i, RZ(-ang))
        u = ride_time("InfernoDrop", t)
        # hochfahren (4 s), kurz warten, fallen (0.8 s), unten warten
        cyc = u % 7.0
        if cyc < 4.0:
            h = 33 * smooth(cyc / 4.0)
        elif cyc < 5.0:
            h = 33
        elif cyc < 5.8:
            k = (cyc - 5.0) / 0.8
            h = 33 * (1 - k * k)
        else:
            h = 0
        rides["InfernoDrop"].pose("Car", T(0, h, 0) @ RY(u * 0.3))
        u = ride_time("ChainTower", t)
        lift = 12 * smooth(u / 3.0)
        rides["ChainTower"].pose("Carrier", T(0, lift, 0) @ RY(u * 1.3))
        rides["ChainTower"].pose("Swing*", T(0, lift, 0) @ RY(u * 1.3))
        u = ride_time("SwingShip", t)
        amp = min(1.0, u / 5.0) * 0.9
        rides["SwingShip"].pose("Boat", RX(amp * math.sin(u * 1.9)))

    ANIMS.append(anim_rides)

    def walk_pose(fig, phase, amp=0.7):
        s = math.sin(phase)
        fig.limbs(armL=(-s * amp, 0.05), armR=(s * amp, 0.05), legL=s * amp, legR=-s * amp)

    def anim_people(t):
        for (f, route, off, speed, ccw, b) in guests:
            s = f.update_pop(t)
            closed = route is LOOP
            pts = route if (not closed or ccw) else list(reversed(route))
            d = off + speed * max(0.0, t - 12.0)
            x, z, dx, dz = polyline_pos(pts, d, closed)
            # Rechtsverkehr: seitlich versetzen
            lane = 1.3
            x += -dz * lane
            z += dx * lane
            yaw = math.atan2(-dx, -dz)
            phase = d / 1.1 * math.pi
            bob = abs(math.sin(phase)) * 0.12
            f.place_at(x, bob, z, yaw, s)
            walk_pose(f, phase)
            if b:
                f.pose("ArmR", RX(math.pi * 0.55 + 0.05 * math.sin(t * 2)))
        for (it, route, off, speed) in mascots:
            s = it.update_pop(t)
            d = off + speed * max(0.0, t - 12.0)
            x, z, dx, dz = polyline_pos(list(reversed(route)), d, True)
            x += -dz * 1.6
            z += dx * 1.6
            it.x, it.z, it.yaw = x, z, math.atan2(-dx, -dz)
            phase = d / 1.6 * math.pi
            it.y = abs(math.sin(phase)) * 0.2
            it.set_root(s)
            sn = math.sin(phase)
            it.pose("ArmL", RX(-sn * 0.5))
            it.pose("ArmR", RX(sn * 0.5))
            it.pose("LegL", RX(sn * 0.5))
            it.pose("LegR", RX(-sn * 0.5))

    ANIMS.append(anim_people)

    def anim_hero(t):
        y = 0.0
        breathe = math.sin(t * 2.4) * 0.03
        torso = RX(breathe)
        head = RY(0.0)
        aL, aR = (0.05, 0.08), (0.05, 0.08)
        lL = lR = 0.0
        if 4.6 < t < 6.2:  # winken
            k = smooth((t - 4.6) / 0.3) * smooth((6.2 - t) / 0.3)
            aR = (0.2 * k, 0.08 + 2.6 * k + math.sin(t * 14) * 0.35 * k)
        if 6.2 <= t < 12.6:  # "baut": Arme schwingen im Takt der Pops nach hinten/oben
            k = smooth((t - 6.2) / 0.4) * smooth((12.6 - t) / 0.4)
            w = math.sin((t - 6.2) * 5.5)
            aL = (k * (2.4 + 0.5 * w), 0.4 * k)
            aR = (k * (2.4 - 0.5 * w), 0.4 * k)
            head = RX(-0.12 * k)
        if 12.6 <= t < 22.0:  # freut sich, Daumen-hoch-Pose locker
            k = smooth((t - 12.6) / 0.5)
            aR = (0.1, 0.08 + 0.4 * k)
            aL = (0.1, 0.08 + 0.4 * k)
            torso = RY(math.sin(t * 1.5) * 0.08 * k) @ RX(breathe)
        if t >= 22.0:
            # Ducken, Sprung, Landung, Jubel
            tc, tj, tl = 22.35, 22.65, 23.75
            if t < tc:
                k = smooth((t - 22.0) / 0.35)
                y = -0.35 * k
                lL = lR = 0.5 * k
                aL = aR = (-0.6 * k, 0.2)
                torso = RX(0.25 * k)
            elif t < tj:
                k = smooth((t - tc) / 0.3)
                y = -0.35 + 0.6 * k
                lL = lR = 0.5 * (1 - k)
                aL = aR = (-0.6 + 3.4 * k, 0.2 + 0.2 * k)
                torso = RX(0.25 * (1 - k))
            elif t < tl:
                u = (t - tj) / (tl - tj)
                y = 0.25 + 5.5 * 4 * u * (1 - u)
                tuck = math.sin(u * math.pi)
                lL = 0.9 * tuck
                lR = -0.2 * tuck + 0.6 * tuck
                aL = (2.9, 0.5)
                aR = (2.9, 0.5)
                torso = RX(-0.15 * tuck)
                head = RX(-0.2 * tuck)
            else:
                u = t - tl
                land = math.exp(-u * 6) * math.cos(u * 14)
                y = -0.3 * max(0.0, land)
                lL = lR = 0.35 * max(0.0, land)
                wave = math.sin(u * 9) * 0.25
                aL = (2.6 + wave, 0.6)
                aR = (2.6 - wave, 0.6)
        hero.y = y
        hero.set_root(1.0)
        hero.limbs(armL=aL, armR=aR, legL=lL, legR=lR, torso=torso, head=head)

    ANIMS.append(anim_hero)
    return hero


# ---------------------------------------------------------------------------
# Kamera
# ---------------------------------------------------------------------------
SHOTS = [
    # (start, ende, [(t, pos, ziel, linse)])
    (0.0, 13.4, [
        (0.0, (-150, 75, 235), (0, 0, -10), 30),
        (1.8, (-80, 52, 160), (0, 0, 8), 30),
        (3.4, (-24, 26, 92), (0, 3, 28), 29),
        (4.6, (-3, 17.5, 57), (0, 4, 30), 28),
        (5.9, (3.8, 3.6, 41.5), (-1.2, 6.0, 22), 26),
        (7.4, (-2.5, 7.5, 44.0), (0, 8.0, 0), 18),
        (10.5, (0.0, 6.8, 43.5), (0, 8.0, 0), 18),
        (13.4, (2.5, 6.0, 42.0), (0, 8.0, 2), 19),
    ]),
    (13.4, 20.0, [
        (13.4, (-74, 28, 50), (-14, 6, -4), 30),
        (16.7, (0, 32, 60), (0, 6, -10), 30),
        (20.0, (66, 24, 40), (14, 6, -4), 30),
    ]),
    (20.0, DURATION, [
        (20.0, (3.0, 2.6, 41.5), (0, 5.5, 26), 25),
        (22.4, (2.4, 2.8, 40.2), (0, 5.5, 26), 25),
        (23.2, (2.2, 3.2, 40.0), (0, 8.5, 26), 25),
        (24.6, (2.2, 3.2, 40.0), (0, 6.5, 26), 25),
        (DURATION, (4.0, 6.0, 47.0), (0, 8.0, 20), 25),
    ]),
]


def catmull(p0, p1, p2, p3, u):
    u2, u3 = u * u, u * u * u
    return 0.5 * ((2 * p1) + (-p0 + p2) * u + (2 * p0 - 5 * p1 + 4 * p2 - p3) * u2 + (-p0 + 3 * p1 - 3 * p2 + p3) * u3)


def cam_at(t):
    for (a, b, keys) in SHOTS:
        if a <= t < b or (b == DURATION and t >= b):
            break
    ts = [k[0] for k in keys]
    i = 0
    while i < len(keys) - 2 and t > ts[i + 1]:
        i += 1
    u = clamp((t - ts[i]) / (ts[i + 1] - ts[i]))
    # sanft anfahren/abbremsen nur am Anfang/Ende des Shots
    if i == 0 and len(keys) > 2:
        pass
    def get(j, idx):
        j = max(0, min(len(keys) - 1, j))
        v = keys[j][idx]
        return Vector(v) if isinstance(v, tuple) else v
    pos = catmull(get(i - 1, 1), get(i, 1), get(i + 1, 1), get(i + 2, 1), u)
    tgt = catmull(get(i - 1, 2), get(i, 2), get(i + 1, 2), get(i + 2, 2), u)
    lens = keys[i][3] + (keys[min(i + 1, len(keys) - 1)][3] - keys[i][3]) * u
    return pos, tgt, lens


def set_camera(co, t):
    pos, tgt, lens = cam_at(t)
    co.data.lens = lens
    M = lib.look_at(pos, tgt)  # Roblox-CFrame, Blick -Z
    co.matrix_world = B2R @ M


def apply(t):
    for f in ANIMS:
        f(t)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default="/home/claude/promo/frames")
    ap.add_argument("--start", type=int, default=0)
    ap.add_argument("--end", type=int, default=int(DURATION * FPS) - 1)
    ap.add_argument("--step", type=int, default=1)
    ap.add_argument("--scale", type=int, default=100)
    ap.add_argument("--res", default="1920x1080")
    ap.add_argument("--samples", type=int, default=16)
    ap.add_argument("--still", default=None)
    ap.add_argument("--time", type=float, default=24.0)
    ap.add_argument("--cam", default=None, help="Standbild-Kamera: x,y,z,tx,ty,tz,lens")
    ap.add_argument("--pops", default=None)
    args = ap.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:])

    build_all.load_registry()
    lib.reset()
    co = setup_render(args.samples, args.scale)
    rw, rh = [int(v) for v in args.res.split("x")]
    bpy.context.scene.render.resolution_x, bpy.context.scene.render.resolution_y = rw, rh
    build_scene()
    if args.pops:
        with open(args.pops, "w") as fh:
            json.dump(sorted(POPS), fh)
    sc = bpy.context.scene
    if args.still and "," in args.still:
        for spec in args.still.split(";"):
            path, tm = spec.split(",")
            apply(float(tm))
            set_camera(co, float(tm))
            sc.render.filepath = path
            bpy.ops.render.render(write_still=True)
        return
    if args.still:
        apply(args.time)
        if args.cam:
            v = [float(x) for x in args.cam.split(",")]
            co.data.lens = v[6]
            co.matrix_world = B2R @ lib.look_at(Vector(v[0:3]), Vector(v[3:6]))
        else:
            set_camera(co, args.time)
        sc.render.filepath = args.still
        bpy.ops.render.render(write_still=True)
        return
    os.makedirs(args.out, exist_ok=True)
    for f in range(args.start, args.end + 1, args.step):
        path = os.path.join(args.out, "f_%04d.png" % f)
        if os.path.exists(path):
            continue
        t = f / FPS
        apply(t)
        set_camera(co, t)
        sc.frame_set(f)
        sc.render.filepath = path
        bpy.ops.render.render(write_still=True)
        print("FRAME", f, flush=True)


if __name__ == "__main__":
    main()
