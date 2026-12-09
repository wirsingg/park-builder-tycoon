"""Fahrgeschäfte. Maße und Gruppen-Namen passen exakt zu den Platzhaltern in ModelFactory.lua."""

import math

from common import P, RAINBOW, bulb_ring, bulbs_line, entrance_post, fence_circle, lattice_column, m, railing, rocks_cluster, scallops
from lib import ANG, RX, RY, RZ, T, V, look_at


# ---------------------------------------------------------------------------
# Kinderkarussell (4 x 4 Felder = 16 x 16 Studs)
# ---------------------------------------------------------------------------
def horse(mb, cf, color, group):
    """Stilisiertes Karussellpferd. Lokal: Vorderseite = -Z, Körpermitte im Ursprung."""
    white = m("paint", "white")
    mane = m("paint", "gold")
    accent = m("paint", color)
    # Körper (gestrecktes Ellipsoid)
    mb.sphere(1.0, cf @ T(0, 0, 0.05) @ _scale(1.0, 1.15, 2.5), white, group, seg=14, rings=9)
    # Brust und Hinterteil etwas runder
    mb.sphere(1.05, cf @ T(0, 0.05, -0.75) @ _scale(1, 1.1, 1), white, group, seg=12, rings=8)
    mb.sphere(1.05, cf @ T(0, 0.05, 0.85) @ _scale(1, 1.1, 1), white, group, seg=12, rings=8)
    # Hals
    mb.sphere(0.62, cf @ T(0, 0.75, -1.25) @ RX(0.75) @ _scale(1, 2.0, 1.1), white, group, seg=12, rings=8)
    # Kopf
    mb.sphere(0.55, cf @ T(0, 1.5, -1.75) @ RX(-0.9) @ _scale(1, 1, 2.1), white, group, seg=12, rings=8)
    mb.sphere(0.45, cf @ T(0, 1.18, -2.25) @ _scale(1, 0.9, 1.1), white, group, seg=10, rings=6)
    # Ohren
    for sx in (-0.16, 0.16):
        mb.cyl(0.16, 0.35, cf @ T(sx, 1.95, -1.55) @ RX(-0.2), white, group, seg=6, bevel=0, d2=0.02)
    # Augen
    for sx in (-0.26, 0.26):
        mb.sphere(0.12, cf @ T(sx, 1.55, -1.95), m("paint", "black"), group, seg=6, rings=4)
    # Mähne (goldene Locken entlang des Halses)
    for k in range(6):
        t = k / 5
        mb.sphere(0.32, cf @ T(0, 1.75 - t * 1.05, -1.5 + t * 0.75), mane, group, seg=8, rings=5)
    # Beine im Galopp: vorne angewinkelt, hinten gestreckt
    for sx in (-0.28, 0.28):
        knee = V(sx, -0.75, -1.35)
        mb.tube([V(sx, -0.25, -0.85), knee, V(sx, -0.95, -1.05)], 0.13, white, group, seg=8, m=cf)
        mb.cyl(0.3, 0.2, cf @ T(sx, -1.0, -1.0) @ RX(0.6), mane, group, seg=8, bevel=0.03)
        mb.tube([V(sx, -0.25, 0.9), V(sx, -0.8, 1.25), V(sx, -1.3, 1.55)], 0.14, white, group, seg=8, m=cf)
        mb.cyl(0.3, 0.2, cf @ T(sx, -1.38, 1.6) @ RX(-0.3), mane, group, seg=8, bevel=0.03)
    # Schweif
    mb.tube([V(0, 0.25, 1.3), V(0, 0.2, 1.75), V(0, -0.3, 2.0), V(0, -0.85, 2.05)], 0.17, mane, group, seg=8, m=cf)
    # Sattel + Decke + Zaumzeug
    mb.box((1.18, 0.12, 1.2), cf @ T(0, 0.55, 0.15), accent, group, bevel=0.04)
    mb.box((0.95, 0.28, 0.9), cf @ T(0, 0.7, 0.15), m("rubber", "darkred"), group, bevel=0.1)
    mb.box((0.9, 0.3, 0.12), cf @ T(0, 0.85, 0.55), m("rubber", "darkred"), group, bevel=0.05)
    for sx in (-0.6, 0.6):
        mb.box((0.08, 0.5, 0.14), cf @ T(sx, 0.15, 0.1), m("metal", "brass"), group, bevel=0.02)
    mb.torus(0.32, 0.04, cf @ T(0, 1.35, -2.05) @ RZ(math.pi / 2), m("paint", color), group, seg=12, segr=5)


def half_disc(mb, mm, r, mat, group, thick=0.06):
    """Halbrunder Volant, hängt in der lokalen XY-Ebene nach unten."""
    poly = [(math.cos(math.pi * k / 10) * r, math.sin(math.pi * k / 10) * r) for k in range(11)]
    mb.prism(poly, thick, mm @ RX(math.pi / 2), mat, group, bevel=0.0)


def _scale(sx, sy, sz):
    from mathutils import Matrix
    mtx = Matrix.Identity(4)
    mtx[0][0], mtx[1][1], mtx[2][2] = sx, sy, sz
    return mtx


def build_Carousel(mb):
    # Fundament: Steinsockel mit Stufe
    mb.cyl(15.2, 0.4, T(0, 0.2, 0), m("cobble", "stone"), "Static", seg=40)
    mb.cyl(14.4, 0.25, T(0, 0.5, 0), m("stone", "stone"), "Static", seg=40)
    fence_circle(mb, (0, 0, 0), 7.5, 0.6, h=0.9, gap=(math.atan2(7.2, 6.6), 1.0), color="gold", kind="metal")
    # Drehende Plattform (Rotor)
    R = "Rotor"
    mb.cyl(13, 0.45, T(0, 0.85, 0), m("planks", "lightwood"), R, seg=40, bevel=0.06)
    mb.torus(6.5, 0.18, T(0, 0.92, 0), m("paint", "gold"), R, seg=48, segr=6)
    mb.cyl(13.2, 0.25, T(0, 0.55, 0), m("paint", "darkred"), R, seg=40, bevel=0.04)
    # Mittelsäule mit Spiegelpaneelen
    mb.cyl(2.2, 8.2, T(0, 5.1, 0), m("paint", "cream"), R, seg=16)
    for k in range(8):
        a = 2 * math.pi * k / 8
        pos = V(math.cos(a) * 1.12, 5.0, math.sin(a) * 1.12)
        mm = look_at(pos, V(0, 5.0, 0))
        mb.box((0.75, 5.6, 0.06), mm, m("glass", "cfe8ff"), R, bevel=0.0)
        mb.box((0.95, 5.9, 0.05), mm @ T(0, 0, 0.03), m("paint", "gold"), R, bevel=0.0)
    mb.cyl(2.8, 0.5, T(0, 1.35, 0), m("paint", "gold"), R, seg=16)
    mb.cyl(2.8, 0.5, T(0, 9.0, 0), m("paint", "gold"), R, seg=16)
    # Dachkranz (Rounding boards) mit Bildfeldern
    mb.cyl(14.2, 1.3, T(0, 9.6, 0), m("paint", "cream"), R, seg=48, bevel=0.05)
    for k in range(12):
        a = 2 * math.pi * (k + 0.5) / 12
        pos = V(math.cos(a) * 7.12, 9.6, math.sin(a) * 7.12)
        mm = look_at(pos, pos + V(math.cos(a), 0, math.sin(a)))
        mb.box((2.6, 0.85, 0.06), mm, m("paint", RAINBOW[k % 8]), R, bevel=0.02)
    mb.torus(7.1, 0.1, T(0, 10.25, 0), m("paint", "gold"), R, seg=48, segr=5)
    mb.torus(7.1, 0.1, T(0, 8.95, 0), m("paint", "gold"), R, seg=48, segr=5)
    bulb_ring(mb, (0, 0, 0), 7.18, 9.6, 36, R, d=0.22, colors=("ffe9a8",))
    # Zeltdach in abwechselnden Farben
    segs = 16
    for k in range(segs):
        col = "red" if k % 2 == 0 else "white"
        prof = [(7.25, 10.2), (5.0, 11.3), (2.0, 12.6), (0.01, 13.1)]
        mb.lathe(prof, RY(-2 * math.pi * k / segs), m("fabric", col), R, seg=3, arc=2 * math.pi / segs)
    # Volants am Dachrand
    for k in range(32):
        a = 2 * math.pi * (k + 0.5) / 32
        pos = V(math.cos(a) * 7.2, 8.75, math.sin(a) * 7.2)
        mm = look_at(pos, pos + V(math.cos(a), 0, math.sin(a)))
        half_disc(mb, mm, 0.62, m("fabric", "red" if k % 2 else "yellow"), R)
    # Spitze mit Fahne
    mb.cyl(0.9, 0.5, T(0, 13.2, 0), m("paint", "gold"), R, seg=12)
    mb.sphere(0.8, T(0, 13.8, 0), m("paint", "gold"), R, seg=12, rings=8)
    mb.cyl(0.08, 2.0, T(0, 15.0, 0), m("metal", "steel"), R, seg=6, bevel=0)
    mb.box((1.2, 0.7, 0.04), T(0.62, 15.6, 0), m("fabric", "pink"), R, bevel=0)
    # Messingstangen der Pferde (drehen mit, Pferde wippen daran)
    for i in range(8):
        a = i / 8 * math.pi * 2
        px, pz = math.cos(a) * 5, math.sin(a) * 5
        mb.cyl(0.24, 7.9, T(px, 5.05, pz), m("metal", "brass"), R, seg=10, bevel=0)
        mb.cyl(0.4, 0.25, T(px, 8.9, pz), m("metal", "brass"), R, seg=10)
        mb.cyl(0.4, 0.25, T(px, 1.2, pz), m("metal", "brass"), R, seg=10)
    # Pferde
    for i in range(1, 9):
        a = (i - 1) / 8 * math.pi * 2
        pos = V(math.cos(a) * 5, 0, math.sin(a) * 5)
        tangent = V(-math.sin(a), 0, math.cos(a))
        cf = look_at(pos + V(0, 3, 0), pos + V(0, 3, 0) + tangent)
        horse(mb, cf, RAINBOW[(i - 1) % 8], "Horse%d" % i)
    entrance_post(mb, 6.6, 7.2, "pink")


# ---------------------------------------------------------------------------
# Teetassen (5 x 5 = 20 x 20)
# ---------------------------------------------------------------------------
def teacup(mb, center, color, group):
    cx, cy, cz = center
    # Untertasse-Drehteller (Platzhalter: Scheibe d4.8 bei y+0.3)
    mb.lathe([(0, 0.0), (2.4, 0.05), (2.55, 0.35), (2.3, 0.45), (0, 0.42)], T(cx, cy, cz), m("paint", "white"), group, seg=32)
    mb.torus(2.42, 0.08, T(cx, cy + 0.4, cz), m("paint", "gold"), group, seg=32, segr=5)
    # Tasse (gerundeter Kelch, innen hohl)
    outer = [(0.0, 0.45), (1.3, 0.48), (1.9, 0.8), (2.3, 1.4), (2.5, 2.1), (2.55, 2.45)]
    inner = [(2.4, 2.45), (2.35, 2.1), (2.1, 1.45), (1.7, 0.95), (0.0, 0.85)]
    mb.lathe(outer + inner, T(cx, cy, cz), m("paint", color), group, seg=36)
    mb.torus(2.48, 0.09, T(cx, cy + 2.47, cz), m("paint", "gold"), group, seg=36, segr=6)
    # Punkte-Dekor
    for k in range(10):
        a = 2 * math.pi * k / 10
        pos = V(cx + math.cos(a) * 2.38, cy + 1.75, cz + math.sin(a) * 2.38)
        mb.sphere(0.36, T(pos) @ _scale(1, 1, 1), m("paint", "white"), group, seg=8, rings=5, squash=1.0)
    # Henkel
    mb.torus(0.55, 0.13, T(cx + 2.65, cy + 1.7, cz) @ RX(math.pi / 2), m("paint", color), group, seg=16, segr=6, arc=math.pi * 1.1)
    # Drehrad in der Mitte (Platzhalter: Zylinder d1 bei +1.6)
    mb.cyl(0.35, 1.3, T(cx, cy + 1.45, cz), m("metal", "chrome"), group, seg=10)
    mb.torus(0.55, 0.08, T(cx, cy + 2.15, cz), m("rubber", "black"), group, seg=20, segr=6)
    for k in range(3):
        a = 2 * math.pi * k / 3
        mb.rod((cx, cy + 2.15, cz), (cx + math.cos(a) * 0.55, cy + 2.15, cz + math.sin(a) * 0.55), 0.06, m("metal", "chrome"), group)
    # Rundbank innen
    mb.lathe([(1.05, 0.85), (2.05, 0.85), (2.1, 1.35), (1.05, 1.35)], T(cx, cy, cz), m("rubber", "darkred"), group, seg=28)


def build_Teacups(mb):
    mb.cyl(19.6, 0.4, T(0, 0.2, 0), m("tiles", "cream"), "Static", seg=48)
    mb.cyl(19.9, 0.3, T(0, 0.15, 0), m("stone", "stone"), "Static", seg=48)
    fence_circle(mb, (0, 0, 0), 9.6, 0.4, h=0.9, gap=(math.atan2(9.2, 8.6), 1.0), color="pink", kind="paint")
    P_ = "Platform"
    mb.cyl(17.5, 0.5, T(0, 0.85, 0), m("tiles", "7ec8e3"), P_, seg=48)
    mb.torus(8.75, 0.2, T(0, 1.05, 0), m("paint", "gold"), P_, seg=48, segr=6)
    bulb_ring(mb, (0, 0, 0), 8.75, 1.25, 30, P_, d=0.25, colors=("ffe9a8", "ff9ad0"))
    # Teekanne in der Mitte
    body = [(0, 1.1), (1.2, 1.15), (1.8, 1.6), (2.0, 2.6), (1.7, 3.5), (1.0, 3.9), (0.0, 3.95)]
    mb.lathe(body, T(0, 0, 0), m("paint", "pink"), P_, seg=28)
    mb.lathe([(0, 3.9), (0.9, 3.92), (0.75, 4.25), (0.2, 4.4), (0.0, 4.4)], T(0, 0, 0), m("paint", "white"), P_, seg=20)
    mb.sphere(0.4, T(0, 4.55, 0), m("paint", "gold"), P_, seg=10, rings=6)
    mb.tube([V(1.8, 2.3, 0), V(2.6, 2.6, 0), V(3.0, 3.4, 0), V(3.3, 3.9, 0)], 0.28, m("paint", "pink"), P_, seg=10)
    mb.torus(0.75, 0.18, T(-1.9, 2.6, 0) @ RX(math.pi / 2), m("paint", "pink"), P_, seg=16, segr=6, arc=math.pi * 1.2)
    for k in range(6):
        a = 2 * math.pi * k / 6
        mb.sphere(0.5, T(math.cos(a) * 1.85, 2.6, math.sin(a) * 1.85), m("paint", "white"), P_, seg=8, rings=5)
    cols = ["pink", "blue", "yellow", "purple"]
    for i in range(1, 5):
        a = (i - 1) / 4 * math.pi * 2
        center = (math.cos(a) * 5.4, 1.1, math.sin(a) * 5.4)
        teacup(mb, center, cols[i - 1], "Cup%d" % i)
    entrance_post(mb, 8.6, 9.2, "teal")


# ---------------------------------------------------------------------------
# Riesenrad (6 x 4 = 24 x 16), Nabe (0,14,0), Radius 10, 8 Gondeln
# ---------------------------------------------------------------------------
HUB = V(0, 14, 0)
FR = 10


def build_FerrisWheel(mb):
    S = "Static"
    mb.box((22.5, 0.5, 14.5), T(0, 0.25, 0), m("concrete", "c9c2b6"), S, bevel=0.1)
    mb.box((6, 0.9, 4), T(0, 0.55, 5.4), m("planks", "wood"), S, bevel=0.06)  # Einstiegsplattform
    railing(mb, [(-3, 1.0, 7.3), (3, 1.0, 7.3)], h=1.0, color="white")
    # A-Gestelle aus Stahlrohren mit Querstreben
    steel = m("metal", "white")
    for z in (-3.4, 3.4):
        for x in (-8, 8):
            mb.rod((x, 0.5, z * 1.4), (HUB.x, HUB.y, z * 0.9), 0.75, steel, S, seg=12)
            mb.cyl(1.4, 0.5, T(x, 0.6, z * 1.4), m("concrete", "9a948b"), S, seg=12)
        for h in (4.5, 9.0):
            t = (h - 0.5) / (HUB.y - 0.5)
            xa = -8 + 8 * t
            za = z * 1.4 + (z * 0.9 - z * 1.4) * t
            mb.rod((xa, h, za), (-xa, h, za), 0.35, steel, S, seg=8)
            mb.rod((xa, h, za), (0, h + 4.4, z * 0.95), 0.25, steel, S, seg=6) if h < 9 else None
    for z in (-3.4, 3.4):
        mb.rod((-8, 3.0, z * 1.4), (-8, 3.0, -z * 1.4), 0.3, steel, S, seg=6) if z > 0 else None
        mb.rod((8, 3.0, z * 1.4), (8, 3.0, -z * 1.4), 0.3, steel, S, seg=6) if z > 0 else None
    mb.cyl(1.6, 1.2, T(HUB) @ T(0, 0, 3.1) @ RX(math.pi / 2), m("metal", "darkgrey"), S, seg=16)
    mb.cyl(1.6, 1.2, T(HUB) @ T(0, 0, -3.1) @ RX(math.pi / 2), m("metal", "darkgrey"), S, seg=16)
    # Kassenhäuschen
    mb.box((3, 2.6, 2.4), T(-8.5, 1.8, 5.2), m("planksV", "cream"), S)
    mb.box((3.5, 0.3, 2.9), T(-8.5, 3.25, 5.2), m("shingles", "blue"), S)
    mb.box((1.6, 1.0, 0.05), T(-8.5, 2.2, 6.42), m("glass", "cfe8ff"), S, bevel=0)
    # Das Rad
    W = "Wheel"
    mb.cyl(1.9, 7.4, T(HUB) @ RX(math.pi / 2), m("metal", "gold"), W, seg=20)
    for z in (-2.0, 2.0):
        ring_out = [HUB + V(math.cos(a) * FR, math.sin(a) * FR, z) for a in [2 * math.pi * k / 48 for k in range(48)]]
        ring_in = [HUB + V(math.cos(a) * (FR - 1.2), math.sin(a) * (FR - 1.2), z) for a in [2 * math.pi * k / 48 for k in range(48)]]
        mb.tube(ring_out, 0.28, m("metal", "red"), W, seg=8, closed=True)
        mb.tube(ring_in, 0.2, m("metal", "red"), W, seg=8, closed=True)
        # Fachwerk zwischen innerem und äußerem Ring
        for k in range(24):
            a1 = 2 * math.pi * k / 24
            a2 = 2 * math.pi * (k + 1) / 24
            mb.rod(HUB + V(math.cos(a1) * FR, math.sin(a1) * FR, z), HUB + V(math.cos(a2) * (FR - 1.2), math.sin(a2) * (FR - 1.2), z), 0.12, m("metal", "white"), W)
        # Speichen
        for k in range(16):
            a = 2 * math.pi * k / 16
            mb.rod(HUB + V(0, 0, z * 0.9), HUB + V(math.cos(a) * (FR - 1.2), math.sin(a) * (FR - 1.2), z), 0.16, m("metal", "white"), W)
        # Lichterkette am Außenring
        for k in range(48):
            a = 2 * math.pi * (k + 0.5) / 48
            col = ["ffe9a8", "ff9ad0", "9ad8ff"][k % 3]
            mb.sphere(0.32, T(HUB + V(math.cos(a) * (FR + 0.25), math.sin(a) * (FR + 0.25), z)), m("neon", col), W, seg=8, rings=5)
    # Gondel-Achsen zwischen den Ringen
    for i in range(8):
        a = i / 8 * math.pi * 2
        hang = HUB + V(math.cos(a) * FR, math.sin(a) * FR, 0)
        mb.rod(hang + V(0, 0, -2.1), hang + V(0, 0, 2.1), 0.26, m("metal", "darkgrey"), W)
    # Gondeln (Platzhalter: Boden bei hang-4.2, Dach bei hang-1.2, Sitze bei hang-3.7)
    for i in range(1, 9):
        a = (i - 1) / 8 * math.pi * 2
        hang = HUB + V(math.cos(a) * FR, math.sin(a) * FR, 0)
        g = "Gondola%d" % i
        col = RAINBOW[(i - 1) % 8]
        mb.cyl(0.5, 0.5, T(hang + V(0, -0.25, 0)), m("metal", "darkgrey"), g, seg=8)
        mb.rod(hang + V(0, -0.3, 0), hang + V(0, -1.3, 0), 0.18, m("metal", "darkgrey"), g)
        # Dach (Kuppel)
        mb.lathe([(0, -1.05), (1.0, -1.15), (1.85, -1.55), (1.95, -1.75), (0, -1.75)], T(hang) @ _scale(1, 1, 0.85), m("paint", col), g, seg=20)
        bulb_ring(mb, (hang.x, 0, hang.z), 1.95, hang.y - 1.7, 10, g, d=0.18, colors=("ffe9a8",))
        # Wanne
        mb.lathe([(0, -4.45), (1.5, -4.45), (1.85, -4.2), (1.95, -3.2), (1.75, -3.2), (1.6, -4.1), (0, -4.1)], T(hang) @ _scale(1, 1, 0.85), m("paint", col), g, seg=24)
        mb.torus(1.88, 0.07, T(hang + V(0, -3.2, 0)) @ _scale(1, 1, 0.85), m("metal", "chrome"), g, seg=24, segr=5)
        # Eckstreben Dach-Wanne
        for k in range(4):
            ang = math.pi / 4 + k * math.pi / 2
            px, pz = math.cos(ang) * 1.55, math.sin(ang) * 1.55 * 0.85
            mb.rod(hang + V(px, -3.25, pz), hang + V(px, -1.6, pz), 0.1, m("metal", "chrome"), g)
        # Sitzbänke (Platzhalter-Sitze bei x ±1.02, y -3.7)
        for sx in (-1, 1):
            mb.box((0.7, 0.3, 2.0), T(hang + V(sx * 1.05, -3.75, 0)), m("rubber", "white"), g, bevel=0.08)
            mb.box((0.18, 0.9, 2.0), T(hang + V(sx * 1.45, -3.3, 0)), m("rubber", "white"), g, bevel=0.06)
    entrance_post(mb, 9.6, 6.6, "blue")


# ---------------------------------------------------------------------------
# Autoscooter (8 x 6 = 32 x 24)
# ---------------------------------------------------------------------------
def bumper_car(mb, carCF, color, group):
    # Platzhalter: Chassis 3x1x4 bei carCF, Bumper 3.6x0.6x4.6 bei -0.1, Sitz bei (0,0.75,0.4), Stange bei (0,3,1.6)
    mb.lathe([(0, -0.45), (1.0, -0.45), (1.0, -0.05), (0, -0.05)], carCF @ _scale(1.9, 1, 2.35), m("rubber", "black"), group, seg=28)
    mb.torus(1.0, 0.24, carCF @ T(0, -0.15, 0) @ _scale(1.85, 1, 2.3), m("rubber", "black"), group, seg=28, segr=8)
    # Karosserie: geschwungene Wanne, vorne höher
    body = [(0, -0.05), (1.0, -0.05), (0.98, 0.45), (0.85, 0.75), (0, 0.75)]
    mb.lathe(body, carCF @ T(0, 0, -0.1) @ _scale(1.55, 1, 2.0), m("paint", color), group, seg=28)
    mb.box((2.6, 0.55, 1.2), carCF @ T(0, 0.95, -1.15) @ RX(0.25), m("paint", color), group, bevel=0.25)
    mb.box((0.8, 0.12, 0.5), carCF @ T(0, 1.28, -1.45) @ RX(0.25), m("paint", "white"), group, bevel=0.05)
    # Sitz
    mb.box((1.9, 0.35, 1.2), carCF @ T(0, 0.85, 0.5), m("rubber", "black"), group, bevel=0.12)
    mb.box((1.9, 1.0, 0.35), carCF @ T(0, 1.35, 1.15) @ RX(-0.15), m("rubber", "black"), group, bevel=0.12)
    # Lenkrad
    mb.rod(tuple(carCF @ V(0, 0.9, -0.75)), tuple(carCF @ V(0, 1.55, -0.45)), 0.1, m("metal", "darkgrey"), group)
    mb.torus(0.38, 0.06, carCF @ T(0, 1.58, -0.43) @ RX(-1.0), m("rubber", "black"), group, seg=16, segr=5)
    # Stromabnehmer-Stange mit Fahne
    mb.cyl(0.12, 5.0, carCF @ T(0, 3.0, 1.6), m("metal", "steel"), group, seg=8, bevel=0)
    mb.box((0.3, 0.25, 0.3), carCF @ T(0, 5.55, 1.6), m("metal", "darkgrey"), group, bevel=0.03)
    mb.box((0.9, 0.5, 0.04), carCF @ T(0.5, 4.3, 1.6), m("fabric", color), group, bevel=0)
    # Scheinwerfer
    for sx in (-0.7, 0.7):
        mb.sphere(0.28, carCF @ T(sx, 0.55, -1.95), m("neon", "fff3c4"), group, seg=8, rings=5)


def build_BumperCars(mb):
    S = "Static"
    w, d = 32, 24
    floorW, floorD = w - 2, d - 3
    fz = -0.5
    # Fahrbahn: Stahlplatten
    mb.box((floorW, 0.4, floorD), T(0, 0.2, fz), m("metal", "6b7178"), S, bevel=0.02)
    mb.box((w, 0.2, d), T(0, 0.1, 0), m("concrete", "bdb6aa"), S, bevel=0.05)
    # Gummibanden mit Warnstreifen
    sides = [
        ((floorW + 1, 2.2, 1), (0, 1.1, fz - floorD / 2 - 0.5)),
        ((floorW + 1, 2.2, 1), (0, 1.1, fz + floorD / 2 + 0.5)),
        ((1, 2.2, floorD), (-floorW / 2 - 0.5, 1.1, fz)),
        ((1, 2.2, floorD), (floorW / 2 + 0.5, 1.1, fz)),
    ]
    for size, pos in sides:
        mb.box(size, T(pos), m("paint", "yellow"), S, bevel=0.2)
        big = (size[0] + 0.15 if size[0] > 1 else 1.15, 0.6, size[2] + 0.15 if size[2] > 1 else 1.15)
        mb.box(big, T(pos[0], 0.65, pos[2]), m("rubber", "black"), S, bevel=0.25)
        mb.box((big[0], 0.25, big[2]), T(pos[0], 2.05, pos[2]), m("paint", "black"), S, bevel=0.08)
    # Stützen und Stahldach mit Fachwerk
    xs = (-floorW / 2, 0, floorW / 2)
    zs = (fz - floorD / 2, fz + floorD / 2)
    for x in xs:
        for z in zs:
            mb.cyl(0.8, 11, T(x, 5.5, z), m("metal", "white"), S, seg=12)
            mb.cyl(1.4, 0.4, T(x, 0.2, z), m("metal", "darkgrey"), S, seg=12)
    for z in zs:
        mb.beam((-floorW / 2 - 1, 10.6, z), (floorW / 2 + 1, 10.6, z), 0.6, 0.9, m("metal", "red"), S)
        for k in range(10):
            x1 = -floorW / 2 + floorW * k / 10
            x2 = -floorW / 2 + floorW * (k + 1) / 10
            mb.rod((x1, 10.15, z), (x2, 11.4, z), 0.15, m("metal", "white"), S)
    # Stromnetz unter dem Dach
    for k in range(9):
        x = -floorW / 2 + floorW * k / 8
        mb.rod((x, 10.3, zs[0]), (x, 10.3, zs[1]), 0.08, m("metal", "darkgrey"), S, seg=5)
    for k in range(7):
        z = zs[0] + (zs[1] - zs[0]) * k / 6
        mb.rod((-floorW / 2, 10.3, z), (floorW / 2, 10.3, z), 0.08, m("metal", "darkgrey"), S, seg=5)
    # Dach: gewellte Streifen rot/weiß, leicht geneigt
    for i in range(8):
        col = "red" if i % 2 == 0 else "white"
        sw = (floorW + 2) / 8
        x = -floorW / 2 - 1 + sw * (i + 0.5)
        mb.box((sw, 0.3, floorD + 2.4), T(x, 11.7, fz) @ RX(0.0), m("metal", col), S, bevel=0.05)
    # Blende rundum mit Lichterkette
    for z in (zs[0] - 1.2, zs[1] + 1.2):
        mb.box((floorW + 2.4, 1.4, 0.2), T(0, 11.3, z), m("paint", "navy"), S, bevel=0.04)
        bulbs_line(mb, (-floorW / 2 - 1, 10.9, z + (0.12 if z > 0 else -0.12)), (floorW / 2 + 1, 10.9, z + (0.12 if z > 0 else -0.12)), 28, S, d=0.3, colors=("ffe9a8", "ff7a7a", "9ad8ff"))
        bulbs_line(mb, (-floorW / 2 - 1, 11.7, z + (0.12 if z > 0 else -0.12)), (floorW / 2 + 1, 11.7, z + (0.12 if z > 0 else -0.12)), 28, S, d=0.3, colors=("9ad8ff", "ffe9a8", "ff7a7a"))
    for x in (-floorW / 2 - 1.2, floorW / 2 + 1.2):
        mb.box((0.2, 1.4, floorD + 2.4), T(x, 11.3, fz), m("paint", "navy"), S, bevel=0.04)
    # Wagen (Physik-Wagen, Meshes werden im Spiel an das Chassis geschweißt)
    colors = ["red", "blue", "lime", "orange", "purple", "teal"]
    idx = 1
    for row in range(2):
        for col in range(3):
            x = (col - 1) * 8
            z = -0.5 + (row - 0.5) * 9
            carCF = T(x, 0.9, z) @ RY(0 if row == 0 else math.pi)
            bumper_car(mb, carCF, colors[idx - 1], "Car%d" % idx)
            idx += 1
    entrance_post(mb, w / 2 - 1.2, d / 2 - 0.8, "orange")


# ---------------------------------------------------------------------------
# Holzachterbahn (14 x 10 = 56 x 40)
# ---------------------------------------------------------------------------
POINTS = [
    (-18, 2, 14), (-6, 2, 14), (6, 2, 14), (16, 8, 13), (22, 18, 9), (24, 21, 0),
    (19, 6, -10), (8, 2.5, -15), (-4, 11, -15), (-14, 4, -14), (-23, 8, -5), (-24, 4, 6),
]


def catmull(p0, p1, p2, p3, t):
    t2, t3 = t * t, t * t * t
    return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)


def coaster_samples(sub=8):
    pts = [V(p) for p in POINTS]
    n = len(pts)
    out = []
    for i in range(n):
        p0, p1, p2, p3 = pts[(i - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        for s in range(sub):
            out.append(catmull(p0, p1, p2, p3, s / sub))
    return out


def coaster_car(mb, group, color, front=False):
    # Lokal: Fahrtrichtung -Z, Ursprung = Platzhalter-Pivot (Wagenmitte, Sitze bei y 0.6)
    mb.box((2.7, 0.35, 3.8), T(0, -0.45, 0), m("metal", "darkgrey"), group, bevel=0.06)
    for z in (-1.2, 1.2):
        for x in (-1.1, 1.1):
            mb.cyl(0.55, 0.3, T(x, -0.65, z) @ RZ(math.pi / 2), m("rubber", "black"), group, seg=12)
    # Wanne mit runder Front
    mb.lathe([(0, -0.3), (1.0, -0.3), (1.05, 0.5), (0.95, 0.75), (0, 0.75)], T(0, 0, 0) @ _scale(1.32, 1, 1.85), m("paint", color), group, seg=24)
    mb.torus(1.0, 0.08, T(0, 0.75, 0) @ _scale(1.32, 1, 1.85), m("metal", "chrome"), group, seg=24, segr=5)
    if front:
        mb.box((2.5, 1.0, 0.6), T(0, 0.95, -1.75) @ RX(0.3), m("paint", color), group, bevel=0.25)
        for sx in (-0.75, 0.75):
            mb.sphere(0.32, T(sx, 0.85, -2.05), m("neon", "fff3c4"), group, seg=8, rings=5)
    # Zwei Sitzreihen (Sitze bei z -0.8 und 0.9) mit Lehnen und Bügeln
    for z in (-0.8, 0.9):
        mb.box((2.2, 0.3, 1.0), T(0, 0.45, z + 0.05), m("rubber", "black"), group, bevel=0.1)
        mb.box((2.2, 1.0, 0.3), T(0, 1.0, z + 0.62) @ RX(-0.12), m("rubber", "black"), group, bevel=0.1)
        mb.tube([V(-0.9, 0.75, z - 0.6), V(-0.9, 1.35, z - 0.45), V(0.9, 1.35, z - 0.45), V(0.9, 0.75, z - 0.6)], 0.07, m("metal", "chrome"), group, seg=6)


def build_WoodenCoaster(mb):
    S = "Static"
    samples = coaster_samples()
    n = len(samples)
    wood = m("wood", "b88a58")
    # Schienenbett (Holz-Laufbahn) + Stahlschienen
    left, right, bed_l, bed_r = [], [], [], []
    for i in range(n):
        p = samples[i]
        q = samples[(i + 1) % n]
        o = samples[(i - 1) % n]
        tdir = (q - o).normalized()
        side = tdir.cross(V(0, 1, 0)).normalized()
        left.append(p - side * 1.1 + V(0, 0.38, 0))
        right.append(p + side * 1.1 + V(0, 0.38, 0))
        bed_l.append(p - side * 1.5)
        bed_r.append(p + side * 1.5)
    mb.tube(left, 0.17, m("metal", "chrome"), S, seg=6, closed=True)
    mb.tube(right, 0.17, m("metal", "chrome"), S, seg=6, closed=True)
    # Laufbahn-Bohlen als Balken zwischen den Samples
    for i in range(n):
        a = samples[i]
        b = samples[(i + 1) % n]
        tdir = (b - a).normalized()
        side = tdir.cross(V(0, 1, 0)).normalized()
        up = side.cross(tdir).normalized()
        for off in (-1.1, 1.1):
            mb.beam(a + side * off + V(0, 0.08, 0), b + side * off + V(0, 0.08, 0), 0.45, 0.5, wood, S, up=tuple(up), bevel=0.03)
        # Querschwellen
        for k in range(2):
            c = a + (b - a) * (k / 2)
            mb.beam(c - side * 1.6, c + side * 1.6, 0.3, 0.25, m("wood", "8a6038"), S, up=(0, 1, 0), bevel=0.02)
        # Kette im Lift
    # Stützen: Holz-Fachwerk-Bents
    for i in range(0, n, 2):
        p = samples[i]
        if p.y < 2.7:
            continue
        a = samples[(i + 1) % n]
        tdir = (a - p).normalized()
        side = tdir.cross(V(0, 1, 0)).normalized()
        top = p.y - 0.25
        spread = 1.2 + top * 0.12
        for s in (-1, 1):
            base = p + side * s * spread
            mb.beam((base.x, 0.0, base.z), (p.x + side.x * s * 1.0, top, p.z + side.z * s * 1.0), 0.32, 0.32, wood, S, bevel=0.02)
            mb.box((0.7, 0.3, 0.7), T(base.x, 0.15, base.z), m("concrete", "a8a196"), S, bevel=0.04)
        levels = max(1, int(top / 3.5))
        for k in range(1, levels + 1):
            y = top * k / (levels + 1)
            w = spread - (spread - 1.0) * (y / top)
            a1 = p + side * -w
            b1 = p + side * w
            mb.beam((a1.x, y, a1.z), (b1.x, y, b1.z), 0.22, 0.28, wood, S, bevel=0.02)
            y2 = top * (k + 1) / (levels + 1)
            w2 = spread - (spread - 1.0) * (y2 / top)
            mb.beam((a1.x, y, a1.z), (p.x + side.x * w2, y2, p.z + side.z * w2), 0.16, 0.2, wood, S, bevel=0.01)
    # Liftkette und Laufsteg
    for i in range(16, 40):
        a = samples[i]
        b = samples[(i + 1) % n]
        mb.beam(a + V(0, 0.42, 0), b + V(0, 0.42, 0), 0.25, 0.12, m("metal", "darkgrey"), S, bevel=0.0)
    # Station (Platzhalter: Bahnsteig 28x1.8x4 bei (-6,0.9,17.4); Dach bei y 10)
    mb.box((28, 1.8, 4), T(-6, 0.9, 17.4), m("planks", "wood"), S, bevel=0.06)
    mb.box((28.4, 0.3, 4.4), T(-6, 0.15, 17.4), m("stone", "stone"), S, bevel=0.05)
    railing(mb, [(-20, 1.8, 19.3), (8, 1.8, 19.3)], h=1.0, color="white", kind="paint")
    for x in (-19, -12.5, -6, 0.5, 7):
        for z in (19, 11.6):
            mb.box((0.6, 8, 0.6), T(x, 5.8, z), m("wood", "darkwood"), S, bevel=0.06)
            mb.box((0.6, 1.4, 1.4), T(x, 9.2, z + (-0.5 if z > 15 else 0.5)) @ RX(0.785), m("wood", "darkwood"), S, bevel=0.04)
    # Satteldach mit Ziegeln
    for side in (-1, 1):
        mb.box((29, 0.3, 5.4), T(-6, 10.6, 15.3 + side * 2.35) @ RX(side * 0.32), m("rooftiles", "red"), S, bevel=0.04)
    mb.box((29.2, 0.5, 0.5), T(-6, 11.45, 15.3), m("paint", "white"), S, bevel=0.1)
    mb.box((10, 2, 0.3), T(-6, 12.6, 15.3), m("paint", "darkred"), S, bevel=0.08)
    bulbs_line(mb, (-20.5, 9.6, 19.6), (8.5, 9.6, 19.6), 30, S, d=0.3, colors=("ffe9a8",))
    # Zug: 4 Wagen am Ursprung (das Spiel setzt sie auf die Strecke)
    cols = ["red", "yellow", "blue", "lime"]
    for i in range(1, 5):
        coaster_car(mb, "Car%d" % i, cols[i - 1], front=(i == 1))
    entrance_post(mb, -6, 19.4, "red")


# ---------------------------------------------------------------------------
# Inferno Drop (4 x 4 = 16 x 16), Turm 40 hoch, Gondelring bei y 1.6
# ---------------------------------------------------------------------------
def build_InfernoDrop(mb):
    S = "Static"
    mb.cyl(15.6, 0.6, T(0, 0.3, 0), m("lavarock", "3a2a26"), S, seg=40)
    mb.cyl(11, 0.12, T(0, 0.64, 0), m("neon", "ff5a14"), S, seg=40, bevel=0)
    # Lavasee-Ring mit Felsen
    for i in range(14):
        a = 2 * math.pi * i / 14
        r = 6.6 + (i % 2) * 0.4
        h = 3 + (i % 3) * 1.8
        mb.blob(3.2, T(math.cos(a) * r, h * 0.35, math.sin(a) * r) @ RY(a) @ _scale(1, h / 3.2, 0.8), m("lavarock", "4a332c"), S, subdiv=2, noise=0.25, seed=40 + i)
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        mb.blob(1.3, T(math.cos(a) * 7.4, 3.6 + (i % 3), math.sin(a) * 7.4), m("neon", "ff7a1a"), S, subdiv=1, noise=0.2, seed=90 + i)
    # Turm: Stahlrohr mit Lavaringen und Führungsschienen
    mb.cyl(2.6, 40, T(0, 20, 0), m("metal", "3d4047"), S, seg=24, bevel=0)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        mb.box((0.35, 39, 0.35), T(math.cos(a) * 1.45, 20.3, math.sin(a) * 1.45), m("metal", "chrome"), S, bevel=0.04)
    for y in range(5, 38, 4):
        mb.torus(1.38, 0.16, T(0, y, 0), m("neon", "ff5a14"), S, seg=24, segr=6)
    # Sockel-Vulkan
    mb.lathe([(4.2, 0.6), (3.2, 2.5), (2.0, 4.5), (1.4, 5.0), (0, 5.0)], T(0, 0, 0), m("lavarock", "3a2a26"), S, seg=24)
    mb.lathe([(1.6, 4.6), (1.4, 5.05), (0, 5.05)], T(0, 0, 0), m("neon", "ff5a14"), S, seg=24)
    # Spitze
    mb.cyl(4.2, 1.4, T(0, 40.6, 0), m("metal", "darkred"), S, seg=24)
    mb.cyl(3.2, 0.5, T(0, 41.5, 0), m("neon", "ff3010"), S, seg=24)
    mb.cyl(0.25, 3, T(0, 43.2, 0), m("metal", "steel"), S, seg=8, bevel=0)
    mb.sphere(0.6, T(0, 44.8, 0), m("neon", "ff2020"), S, seg=10, rings=6)
    # Gondelring: 8 Sitze außen, Schulterbügel, Fußstützen
    C = "Car"
    mb.torus(2.6, 0.35, T(0, 1.6, 0), m("metal", "darkgrey"), C, seg=32, segr=8)
    mb.cyl(3.4, 0.5, T(0, 1.3, 0), m("metal", "3d4047"), C, seg=24)
    mb.torus(3.3, 0.2, T(0, 3.8, 0), m("paint", "orange"), C, seg=32, segr=6)
    for i in range(8):
        a = i / 8 * math.pi * 2
        d = V(math.cos(a), 0, math.sin(a))
        pos = V(0, 1.6, 0) + d * 2.6
        cf = look_at(pos, pos + d)
        mb.box((1.5, 0.35, 1.3), cf @ T(0, 0.0, 0.0), m("rubber", "black"), C, bevel=0.12)
        mb.box((1.5, 2.4, 0.35), cf @ T(0, 1.15, 0.65), m("paint", "orange"), C, bevel=0.12)
        mb.box((1.3, 1.8, 0.25), cf @ T(0, 1.15, 0.45), m("rubber", "black"), C, bevel=0.1)
        # Schulterbügel
        mb.tube([cf @ V(-0.55, 2.1, 0.3), cf @ V(-0.5, 2.25, -0.35), cf @ V(-0.4, 1.0, -0.75), cf @ V(0.4, 1.0, -0.75), cf @ V(0.5, 2.25, -0.35), cf @ V(0.55, 2.1, 0.3)], 0.1, m("metal", "chrome"), C, seg=6)
        mb.box((1.2, 0.15, 0.6), cf @ T(0, -1.0, -0.6), m("metal", "chrome"), C, bevel=0.03)
    entrance_post(mb, 6.6, 7.2, "ff5a14", roof_color="darkgrey")


def preview_coaster(objs):
    """Nur für das Vorschaubild: Zug auf die Strecke setzen (FBX bleibt unverändert)."""
    samples = coaster_samples()
    for ob in objs:
        name = ob.name.split("__")[0]
        if not name.startswith("Car"):
            continue
        idx = int(name[3:])
        k = 6 - (idx - 1) * 1
        pos = samples[k]
        nxt = samples[k + 1]
        cf = look_at(pos, pos + (nxt - pos)) @ T(0, 1.2, 0)
        ob.matrix_world = RX(math.pi / 2) @ cf @ RX(-math.pi / 2)


RIDES = {
    "Carousel": (build_Carousel, {"yaw": 30, "pitch": 22}),
    "Teacups": (build_Teacups, {"yaw": 30, "pitch": 30}),
    "FerrisWheel": (build_FerrisWheel, {"yaw": 28, "pitch": 12}),
    "BumperCars": (build_BumperCars, {"yaw": 30, "pitch": 30}),
    "WoodenCoaster": (build_WoodenCoaster, {"yaw": 25, "pitch": 30, "preview": preview_coaster}),
    "InfernoDrop": (build_InfernoDrop, {"yaw": 30, "pitch": 10, "dist": 1.1}),
}
