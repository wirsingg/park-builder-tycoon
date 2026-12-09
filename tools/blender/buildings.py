"""Stände, Toilettenhaus, Aussichtsturm und Eingangsportal (Maße wie die Platzhalter in ModelFactory.lua)."""

import math
import random

from common import P, RAINBOW, bulb_ring, bulbs_line, bush, flower, m, railing
from lib import ANG, RX, RY, RZ, T, V, look_at
from rides import _scale, half_disc


# ---------------------------------------------------------------------------
# Gemeinsamer Holz-Kiosk für alle Essensstände (2 x 2 Felder = 8 x 8 Studs)
# ---------------------------------------------------------------------------
def kiosk(mb, wall, trim, stripe, roof="rooftiles", roof_color="darkred", siding="planksV"):
    S = "Static"
    # Boden (Platzhalter StallFloor 6 x 0.4 x 4.6 bei (0,0.2,-0.9))
    mb.box((6.6, 0.4, 5.2), T(0, 0.2, -0.9), m("tiles", "e9e1cf"), S, bevel=0.04)
    mb.box((7.4, 0.2, 7.0), T(0, 0.1, -0.2), m("stone", "stone"), S, bevel=0.05)
    # Rückwand + Seitenwände als Holzverschalung
    mb.box((6, 6, 0.3), T(0, 3, -3.05), m(siding, wall), S, bevel=0.04)
    for x in (-2.85, 2.85):
        mb.box((0.3, 6, 4.6), T(x, 3, -0.9), m(siding, wall), S, bevel=0.04)
    # Eckpfosten
    for x in (-3.0, 3.0):
        for z in (-3.2, 1.45):
            mb.box((0.36, 6.3, 0.36), T(x, 3.15, z), m("paint", trim), S, bevel=0.05)
    # Sockelleiste
    mb.box((6.3, 0.5, 0.4), T(0, 0.45, -3.1), m("paint", trim), S, bevel=0.05)
    # Theke vorne (Platzhalter Counter 6.4 x 0.4 x 1.4 bei y 3.1, z 1.6; Front 6 x 2.9 x 0.3 bei z 1.2)
    mb.box((6.0, 2.9, 0.3), T(0, 1.45, 1.2), m(siding, wall), S, bevel=0.04)
    for k in range(5):
        x = -2.4 + k * 1.2
        mb.box((0.9, 2.2, 0.06), T(x, 1.5, 1.38), m("paint", stripe if k % 2 == 0 else "white"), S, bevel=0.02)
    mb.box((6.6, 0.35, 1.5), T(0, 3.1, 1.6), m("wood", "lightwood"), S, bevel=0.08)
    # Vordere Pfosten (Platzhalter bei (±2.9, 4.8, 1.9))
    for x in (-2.9, 2.9):
        mb.cyl(0.3, 3.0, T(x, 4.8, 1.9), m("paint", trim), S, seg=10)
    # Dach (Platzhalter 6.4 x 0.6 x 5.2 bei y 6.3) -> Satteldach mit Ziegeln
    mb.box((6.6, 0.5, 5.4), T(0, 6.25, -0.8), m("paint", trim), S, bevel=0.06)
    for side in (-1, 1):
        mb.box((7.2, 0.22, 3.3), T(side * 0.0, 7.25, -0.8 + side * 1.45) @ RX(side * 0.6), m(roof, roof_color), S, bevel=0.03)
    mb.cyl(0.35, 7.2, T(0, 8.15, -0.8) @ RZ(math.pi / 2), m("paint", trim), S, seg=10)
    # Giebelwände
    for x in (-3.1, 3.1):
        _gable(mb, x, 6.5, -0.8, 5.4, 1.65, m("paint", trim))
    # Gestreifte Markise (Platzhalter bei y 6.4, z 2.6, geneigt)
    for i in range(6):
        col = stripe if i % 2 == 0 else "white"
        mb.box((1.1, 0.12, 3.0), T(-2.75 + i * 1.1, 6.4, 2.6) @ RX(math.radians(15)), m("fabric", col), S, bevel=0.02)
    for i in range(12):
        x = -3.0 + (i + 0.5) * 0.5
        half_disc(mb, T(x, 6.0, 4.05), 0.25, m("fabric", stripe if (i // 2) % 2 == 0 else "white"), S, thick=0.04)
    bulbs_line(mb, (-2.9, 5.75, 3.9), (2.9, 5.75, 3.9), 10, S, d=0.22, colors=("ffe9a8",))
    # Namensschild (Platzhalter Sign 6 x 1.6 x 0.3 bei (0, 7.6, 1.2))
    mb.box((6.0, 1.6, 0.22), T(0, 7.6, 1.2), m("paint", stripe), S, bevel=0.03)
    for dy in (-0.86, 0.86):
        mb.box((6.4, 0.14, 0.3), T(0, 7.6 + dy, 1.2), m("paint", "gold"), S, bevel=0.03)
    for dx in (-3.1, 3.1):
        mb.box((0.14, 1.85, 0.3), T(dx, 7.6, 1.2), m("paint", "gold"), S, bevel=0.03)
    # Innen: Menütafel, Regal, Kasse, Serviettenspender
    mb.box((3.4, 1.6, 0.08), T(0.6, 4.7, -2.86), m("paint", "2b2f2a"), S, bevel=0.02)
    for k in range(4):
        mb.box((2.6, 0.1, 0.02), T(0.6, 5.2 - k * 0.32, -2.81), m("paint", ["f5c63c", "f3f1ea", "f3f1ea", "ef7fb4"][k]), S, bevel=0)
    mb.box((4.6, 0.2, 0.8), T(0, 3.6, -2.6), m("wood", "lightwood"), S, bevel=0.03)
    rnd = random.Random(len(wall) + len(stripe))
    for i in range(5):
        x = -1.9 + i * 0.95
        mb.cyl(0.5, 0.65, T(x, 4.05, -2.6), m("glass", "e8f6ff"), S, seg=10, bevel=0.02)
        mb.cyl(0.42, 0.4, T(x, 3.95, -2.6), m("paint", RAINBOW[rnd.randrange(8)]), S, seg=10, bevel=0.02)
        mb.cyl(0.52, 0.12, T(x, 4.42, -2.6), m("metal", "steel"), S, seg=10, bevel=0.02)
    mb.box((0.9, 0.55, 0.7), T(2.0, 3.55, 1.5), m("metal", "darkgrey"), S, bevel=0.06)
    mb.box((0.7, 0.3, 0.05), T(2.0, 3.95, 1.25) @ RX(-0.5), m("neon", "7fe08a"), S, bevel=0)
    mb.box((0.45, 0.45, 0.35), T(-2.3, 3.5, 1.7), m("metal", "chrome"), S, bevel=0.04)
    mb.box((0.35, 0.3, 0.05), T(-2.3, 3.6, 1.7), m("paint", "white"), S, bevel=0)
    # Pflanzkübel seitlich
    for x in (-3.55, 3.55):
        mb.cyl(0.9, 0.8, T(x, 0.6, 2.4), m("wood", "darkwood"), S, seg=10)
        bush(mb, (x, 0.8, 2.4), 1.0, int(x * 10) + 99, S)


def _gable(mb, x, y0, zc, width, height, mat):
    """Dreieckiger Giebel (Ebene senkrecht zur X-Achse)."""
    poly = [(zc - width / 2, 0.0), (zc + width / 2, 0.0), (zc, height)]
    # prism: Polygon in XZ, Dicke in Y -> wir bauen in (z,y) und drehen
    mm = T(x, y0, 0) @ RZ(math.pi / 2)
    # nach RZ(90°): lokales X -> Welt-Y, lokales Y -> Welt -X ; Polygon (lx, lz) -> (Welt y = lx, z = lz)
    mb.prism([(py, pz) for (pz, py) in poly], 0.2, mm, mat, "Static", bevel=0.0)


ROOF_PROP = V(-1.8, 7.0, -1.0)


def build_SnackStall(mb):
    kiosk(mb, "f2d7a8", "darkred", "red", roof_color="red")
    S = "Static"
    x, y, z = ROOF_PROP
    # Riesen-Pommestüte
    mb.lathe([(0, 0), (0.9, 0.05), (1.15, 1.9), (0, 1.9)], T(x, y + 0.9, z) @ _scale(1, 1, 0.65), m("paint", "red"), S, seg=4)
    mb.box((0.9, 0.5, 0.05), T(x, y + 2.0, z + 0.55), m("paint", "yellow"), S, bevel=0)
    rnd = random.Random(3)
    for k in range(14):
        px = x + rnd.uniform(-0.75, 0.75)
        pz = z + rnd.uniform(-0.35, 0.35)
        h = rnd.uniform(1.0, 1.7)
        mb.box((0.22, h, 0.22), T(px, y + 2.6 + h / 2 - 0.4, pz) @ RZ(rnd.uniform(-0.25, 0.25)), m("paint", "f5c23c"), S, bevel=0.04)
    # Fritteuse innen
    mb.box((1.6, 1.0, 0.9), T(-1.5, 3.8, -2.3), m("metal", "chrome"), S, bevel=0.06)
    mb.box((1.2, 0.08, 0.6), T(-1.5, 4.32, -2.3), m("paint", "e8b84a"), S, bevel=0)


def build_IceCream(mb):
    kiosk(mb, "fde2ec", "white", "pink", roof="shingles", roof_color="teal")
    S = "Static"
    x, y, z = ROOF_PROP
    mb.cyl(1.9, 2.5, T(x, y + 1.3, z) @ RX(math.pi), m("wood", "d9a05b"), S, seg=16, d2=0.15)
    mb.blob(1.9, T(x, y + 2.9, z), m("paint", "fff3dc"), S, subdiv=2, noise=0.08, seed=1)
    mb.blob(1.6, T(x, y + 4.1, z), m("paint", "ef8fb7"), S, subdiv=2, noise=0.08, seed=2)
    mb.blob(1.3, T(x, y + 5.1, z), m("paint", "6b3e26"), S, subdiv=2, noise=0.08, seed=3)
    mb.sphere(0.45, T(x, y + 5.9, z), m("paint", "red"), S, seg=10, rings=6)
    mb.tube([V(x, y + 6.1, z), V(x + 0.2, y + 6.6, z)], 0.04, m("paint", "green"), S, seg=5)
    # Eis-Vitrine auf der Theke
    mb.box((3.4, 0.9, 1.0), T(-0.6, 3.75, 1.5), m("glass", "dff3ff"), S, bevel=0.04)
    for i, c in enumerate(["ef8fb7", "fff3dc", "6b3e26", "8fd16a", "f5c63c"]):
        mb.blob(0.55, T(-1.9 + i * 0.65, 3.5, 1.5), m("paint", c), S, subdiv=1, noise=0.1, seed=10 + i, squash=0.6)


def build_Lemonade(mb):
    kiosk(mb, "fff2a8", "white", "yellow", roof="shingles", roof_color="lime")
    S = "Static"
    x, y, z = ROOF_PROP
    # Riesige Zitrone + Scheibe
    mb.sphere(2.0, T(x, y + 1.3, z) @ _scale(1.25, 1, 1), m("paint", "f6d32c"), S, seg=18, rings=12)
    mb.sphere(0.5, T(x + 1.3, y + 1.3, z) @ _scale(1, 0.7, 0.7), m("paint", "f6d32c"), S, seg=10, rings=6)
    mb.cyl(1.6, 0.25, T(x + 0.9, y + 2.6, z + 0.5) @ RX(1.2), m("paint", "fbe86a"), S, seg=20)
    for k in range(8):
        a = 2 * math.pi * k / 8
        mb.rod(T(x + 0.9, y + 2.6, z + 0.5) @ RX(1.2) @ V(0, 0.14, 0), T(x + 0.9, y + 2.6, z + 0.5) @ RX(1.2) @ V(math.cos(a) * 0.72, 0.14, math.sin(a) * 0.72), 0.05, m("paint", "fff8d0"), S)
    mb.cyl(0.5, 0.6, T(x - 0.1, y + 2.35, z), m("paint", "green"), S, seg=8, d2=0.1)
    # Getränkespender
    for i, c in enumerate(["f6d32c", "ef7fb4"]):
        mb.cyl(0.9, 1.3, T(-1.0 + i * 1.2, 4.0, 1.4), m("glass", "e8fbff"), S, seg=14)
        mb.cyl(0.8, 0.9, T(-1.0 + i * 1.2, 3.85, 1.4), m("paint", c), S, seg=14)
        mb.cyl(0.95, 0.15, T(-1.0 + i * 1.2, 4.7, 1.4), m("metal", "chrome"), S, seg=14)


def build_Burger(mb):
    kiosk(mb, "f6c995", "darkred", "orange", roof_color="darkred")
    S = "Static"
    x, y, z = ROOF_PROP
    y += 0.3
    mb.lathe([(0, 0), (1.5, 0.05), (1.6, 0.35), (1.3, 0.6), (0, 0.62)], T(x, y, z), m("paint", "d99545"), S, seg=24)
    mb.cyl(3.3, 0.45, T(x, y + 0.8, z), m("soil", "5b3220"), S, seg=24, bevel=0.15)
    mb.box((2.8, 0.1, 2.8), T(x, y + 1.08, z) @ RY(0.3), m("paint", "f9c440"), S, bevel=0.03)
    mb.torus(1.55, 0.18, T(x, y + 1.2, z), m("leaves", "6cc04a"), S, seg=20, segr=6)
    mb.cyl(3.0, 0.18, T(x, y + 1.3, z), m("paint", "e84a3a"), S, seg=20, bevel=0.05)
    mb.lathe([(0, 0), (1.65, 0.0), (1.6, 0.45), (1.2, 1.05), (0.6, 1.3), (0, 1.35)], T(x, y + 1.38, z), m("paint", "d99545"), S, seg=24)
    rnd = random.Random(9)
    for k in range(16):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0.2, 1.2)
        hy = 1.35 * (1 - (r / 1.7) ** 2)
        mb.sphere(0.14, T(x + math.cos(a) * r, y + 1.38 + hy, z + math.sin(a) * r) @ _scale(1, 0.5, 1.6), m("paint", "fff3d6"), S, seg=6, rings=4)
    # Grillplatte innen
    mb.box((2.0, 1.0, 1.0), T(-1.4, 3.8, -2.3), m("metal", "darkgrey"), S, bevel=0.05)
    for i in range(3):
        mb.cyl(0.5, 0.12, T(-2.0 + i * 0.6, 4.36, -2.3), m("paint", "5b3220"), S, seg=10)


def build_Currywurst(mb):
    kiosk(mb, "f4e0b8", "red", "red", roof_color="red")
    S = "Static"
    x, y, z = ROOF_PROP
    y += 0.2
    # Pappschale
    mb.lathe([(0, 0), (1.2, 0.0), (1.4, 0.55), (1.3, 0.55), (1.1, 0.12), (0, 0.12)], T(x, y, z) @ _scale(1.3, 1, 0.75), m("paint", "white"), S, seg=4)
    for k in range(6):
        mb.cyl(0.55, 0.45, T(x - 1.2 + k * 0.48, y + 0.4, z) @ RZ(math.pi / 2) @ RX(0.2), m("paint", "a0522d"), S, seg=12)
    mb.blob(2.6, T(x, y + 0.62, z) @ _scale(1.1, 0.18, 0.55), m("paint", "c8331b"), S, subdiv=2, noise=0.1, seed=5)
    rnd = random.Random(2)
    for k in range(20):
        mb.sphere(0.07, T(x + rnd.uniform(-1.1, 1.1), y + 0.75, z + rnd.uniform(-0.4, 0.4)), m("paint", "e8a640"), S, seg=5, rings=3)
    mb.box((0.08, 1.4, 0.12), T(x + 1.1, y + 1.2, z + 0.2) @ RZ(-0.4), m("paint", "red"), S, bevel=0.02)
    # Grill mit Würsten
    mb.box((2.2, 0.9, 1.0), T(-1.3, 3.75, -2.3), m("metal", "darkgrey"), S, bevel=0.05)
    for i in range(5):
        mb.cyl(0.18, 1.6, T(-1.3, 4.3, -2.65 + i * 0.18) @ RZ(math.pi / 2), m("paint", "a0522d"), S, seg=8)


def build_Pizza(mb):
    kiosk(mb, "e9dcc2", "darkgreen", "green", roof="rooftiles", roof_color="c4553a", siding="brick")
    S = "Static"
    x, y, z = ROOF_PROP
    cf = T(x, y + 1.7, z + 0.2) @ RX(-0.3)
    mb.prism([(0, 1.6), (-1.3, -1.4), (1.3, -1.4)], 0.3, cf @ RX(math.pi / 2), m("paint", "f3c74e"), S, bevel=0.06)
    mb.tube([cf @ V(-1.35, -1.45, 0.05), cf @ V(1.35, -1.45, 0.05)], 0.25, m("paint", "d99545"), S, seg=10)
    for (px, py) in [(0, 0.6), (-0.5, -0.4), (0.5, -0.5), (0, -0.9), (-0.2, 0.0)]:
        mb.cyl(0.42, 0.06, cf @ T(px, py, 0.18) @ RX(math.pi / 2), m("paint", "c0392b"), S, seg=12, bevel=0.02)
    for (px, py) in [(-0.6, -1.5), (0.3, -1.55)]:
        mb.sphere(0.2, cf @ T(px, py - 0.2, 0.1) @ _scale(1, 2, 0.6), m("paint", "f3c74e"), S, seg=8, rings=5)
    # Steinofen innen
    mb.lathe([(1.4, 0), (1.4, 0.6), (1.2, 1.2), (0.7, 1.6), (0, 1.7)], T(-1.5, 3.4, -2.2), m("brick", "b5533c"), S, seg=16)
    mb.box((0.9, 0.7, 0.3), T(-1.5, 3.75, -0.85), m("paint", "1d1d1d"), S, bevel=0.05)
    mb.box((0.8, 0.6, 0.05), T(-1.5, 3.75, -0.7), m("neon", "ff8a3a"), S, bevel=0)


def build_Popcorn(mb):
    kiosk(mb, "fff6e6", "red", "red", roof="shingles", roof_color="red")
    S = "Static"
    x, y, z = ROOF_PROP
    segs = 12
    for k in range(segs):
        mb.lathe([(0.85, 0), (1.15, 2.0)], RY(0) @ T(x, y + 0.2, z) @ RY(-2 * math.pi * k / segs), m("paint", "red" if k % 2 == 0 else "white"), S, seg=2, arc=2 * math.pi / segs)
    mb.cyl(1.7, 0.1, T(x, y + 0.22, z), m("paint", "white"), S, seg=20)
    rnd = random.Random(4)
    for k in range(26):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0, 1.0)
        mb.blob(rnd.uniform(0.45, 0.6), T(x + math.cos(a) * r, y + 2.3 + rnd.uniform(0, 0.6) * (1 - r), z + math.sin(a) * r), m("paint", "fff1c2"), S, subdiv=1, noise=0.3, seed=k)
    # Popcornmaschine auf der Theke
    mb.box((1.5, 1.6, 1.1), T(-1.6, 4.1, 1.5), m("glass", "fff6dd"), S, bevel=0.04)
    mb.box((1.6, 0.3, 1.2), T(-1.6, 5.05, 1.5), m("paint", "red"), S, bevel=0.05)
    mb.box((1.6, 0.4, 1.2), T(-1.6, 3.45, 1.5), m("paint", "red"), S, bevel=0.05)
    for k in range(10):
        mb.sphere(0.3, T(-2.1 + (k % 4) * 0.33, 3.8, 1.25 + (k // 4) * 0.3), m("paint", "fff1c2"), S, seg=6, rings=4)


def build_Donut(mb):
    kiosk(mb, "fbe1ee", "purple", "purple", roof="shingles", roof_color="pink")
    S = "Static"
    x, y, z = ROOF_PROP
    cf = T(x, y + 1.6, z) @ RX(math.pi / 2)
    mb.torus(1.0, 0.6, cf, m("paint", "d9a05b"), S, seg=24, segr=12)
    mb.torus(1.0, 0.5, cf @ T(0, 0.22, 0) @ _scale(1, 0.6, 1), m("paint", "ef7fb4"), S, seg=24, segr=10)
    rnd = random.Random(6)
    for k in range(30):
        a = rnd.uniform(0, 6.28)
        r = 1.0 + rnd.uniform(-0.35, 0.35)
        p = cf @ V(math.cos(a) * r, 0.55, math.sin(a) * r)
        mb.box((0.06, 0.06, 0.25), T(p) @ RY(rnd.uniform(0, 3.14)) @ RX(math.pi / 2), m("paint", RAINBOW[k % 8]), S, bevel=0.02)
    # Vitrine mit Donuts
    mb.box((3.6, 1.0, 1.0), T(-0.5, 3.8, 1.5), m("glass", "fdeaf5"), S, bevel=0.04)
    for i in range(5):
        mb.torus(0.22, 0.12, T(-1.9 + i * 0.7, 3.5, 1.5), m("paint", ["ef7fb4", "6b3e26", "fff3dc", "8fd16a", "f5c63c"][i]), S, seg=12, segr=6)


def build_Milkshake(mb):
    kiosk(mb, "dff4f2", "teal", "pink", roof="shingles", roof_color="teal")
    S = "Static"
    x, y, z = ROOF_PROP
    mb.lathe([(0, 0), (0.8, 0.0), (0.75, 0.15), (0.3, 0.35), (0.25, 0.8), (0.75, 1.0), (1.05, 2.8), (0.95, 2.8), (0, 0.9)], T(x, y, z), m("glass", "eef8ff"), S, seg=20)
    mb.lathe([(0, 0.95), (0.68, 1.05), (0.98, 2.6), (0, 2.6)], T(x, y, z), m("paint", "f2a0c4"), S, seg=20)
    for k in range(4):
        mb.torus(0.85 - k * 0.2, 0.22, T(x, y + 2.75 + k * 0.3, z), m("paint", "fffaf2"), S, seg=18, segr=8)
    mb.sphere(0.45, T(x, y + 4.0, z), m("paint", "d8203a"), S, seg=10, rings=6)
    mb.tube([V(x + 0.3, y + 2.0, z), V(x + 0.55, y + 4.2, z), V(x + 0.9, y + 4.6, z)], 0.12, m("paint", "4fb3ff"), S, seg=8)
    # Mixer auf der Theke
    for i in range(2):
        mb.box((0.7, 0.4, 0.6), T(-2.0 + i * 1.0, 3.5, 1.5), m("metal", "chrome"), S, bevel=0.05)
        mb.cyl(0.45, 0.9, T(-2.0 + i * 1.0, 4.15, 1.5), m("glass", "fff0f6"), S, seg=12)
        mb.cyl(0.4, 0.5, T(-2.0 + i * 1.0, 3.95, 1.5), m("paint", ["f2a0c4", "6b3e26"][i]), S, seg=12)


# ---------------------------------------------------------------------------
# Toilettenhäuschen (2 x 2) – Türen bleiben die Spiel-Teile "Door"/"Door2" (werden rot/grün)
# ---------------------------------------------------------------------------
def build_Toilet(mb):
    S = "Static"
    wall = m("planksV", "a8d8ea")
    mb.box((7.2, 0.4, 6.2), T(0, 0.2, -0.4), m("stone", "stone"), S, bevel=0.05)
    # Wände mit Türöffnungen: Rückwand, Seiten, Front in Stücken
    mb.box((6.2, 4.6, 0.3), T(0, 2.7, -3.0), wall, S)
    for x in (-3.0, 3.0):
        mb.box((0.3, 4.6, 5.0), T(x, 2.7, -0.6), wall, S)
    for (x, w) in ((-2.75, 0.7), (0, 1.0), (2.75, 0.7)):
        mb.box((w, 4.6, 0.3), T(x, 2.7, 1.85), wall, S)
    mb.box((6.2, 1.0, 0.3), T(0, 4.5, 1.85), wall, S)
    # Fachwerk-Balken
    for x in (-3.05, 3.05):
        for z in (-3.05, 1.9):
            mb.box((0.4, 4.9, 0.4), T(x, 2.8, z), m("wood", "darkwood"), S, bevel=0.05)
    mb.box((6.6, 0.35, 0.4), T(0, 5.1, 1.95), m("wood", "darkwood"), S, bevel=0.05)
    mb.box((6.6, 0.35, 0.4), T(0, 5.1, -3.05), m("wood", "darkwood"), S, bevel=0.05)
    # Türrahmen um die Spiel-Türen (Platzhalter Door bei (±1.5, 2.1, 1.95), 1.8 x 3.4)
    for x in (-1.5, 1.5):
        for dx in (-1.0, 1.0):
            mb.box((0.2, 3.7, 0.45), T(x + dx, 2.05, 1.95), m("paint", "white"), S, bevel=0.04)
        mb.box((2.2, 0.25, 0.45), T(x, 3.95, 1.95), m("paint", "white"), S, bevel=0.04)
        # kleines Symbolschild über der Tür
        mb.cyl(0.7, 0.08, T(x, 4.4, 2.15) @ RX(math.pi / 2), m("paint", "white"), S, seg=16)
        if x < 0:
            mb.sphere(0.18, T(x, 4.55, 2.2), m("paint", "pink"), S, seg=8, rings=5)
            mb.cyl(0.3, 0.32, T(x, 4.28, 2.2), m("paint", "pink"), S, seg=8, d2=0.08)
        else:
            mb.sphere(0.18, T(x, 4.55, 2.2), m("paint", "blue"), S, seg=8, rings=5)
            mb.box((0.22, 0.3, 0.08), T(x, 4.27, 2.2), m("paint", "blue"), S, bevel=0.02)
    # Satteldach mit Biberschwanz-Ziegeln
    for side in (-1, 1):
        mb.box((7.6, 0.25, 3.9), T(0, 6.15, -0.6 + side * 1.65) @ RX(side * 0.62), m("rooftiles", "c4553a"), S, bevel=0.03)
    mb.cyl(0.4, 7.6, T(0, 7.25, -0.6) @ RZ(math.pi / 2), m("rooftiles", "9e3a28"), S, seg=10)
    for x in (-3.1, 3.1):
        _gable(mb, x, 5.0, -0.6, 5.2, 2.0, m("planksV", "f3f1ea"))
    # Lüftungsgaube / kleiner Schornstein
    mb.box((0.7, 1.4, 0.7), T(1.8, 7.3, -1.6), m("brick", "b5533c"), S, bevel=0.04)
    # Schild-Hintergrund (Platzhalter Sign 3.6 x 1 bei (0, 4.5, 2))
    mb.box((3.6, 1.0, 0.16), T(0, 4.5, 2.0), m("paint", "white"), S, bevel=0.03)
    # Fenster mit Blumenkästen an den Seiten
    for x in (-3.2, 3.2):
        sx = 1 if x > 0 else -1
        mb.box((0.12, 1.4, 1.8), T(x, 3.4, -0.6), m("glass", "cfe8ff"), S, bevel=0.0)
        for dz in (-1.0, 1.0):
            mb.box((0.18, 1.6, 0.18), T(x + sx * 0.02, 3.4, -0.6 + dz), m("paint", "white"), S, bevel=0.02)
            mb.box((0.1, 1.5, 0.75), T(x + sx * 0.06, 3.4, -0.6 + dz * 1.45), m("planksV", "3f9b46"), S, bevel=0.02)
        mb.box((0.18, 0.18, 2.2), T(x + sx * 0.02, 4.2, -0.6), m("paint", "white"), S, bevel=0.02)
        mb.box((0.6, 0.5, 2.4), T(x + sx * 0.3, 2.45, -0.6), m("wood", "darkwood"), S, bevel=0.05)
        for k in range(5):
            flower(mb, (x + sx * 0.3, 2.6, -1.5 + k * 0.45), ["red", "yellow", "pink", "purple", "white"][k], S, s=0.9)
    # Laterne neben der Tür
    mb.cyl(0.12, 0.6, T(0, 3.9, 2.3), m("metal", "black"), S, seg=6, bevel=0)
    mb.sphere(0.4, T(0, 3.55, 2.3), m("neon", "ffe7a0"), S, seg=8, rings=5)
    bush(mb, (-3.5, 0.3, 2.5), 1.5, 11, S)
    bush(mb, (3.5, 0.3, 2.5), 1.3, 12, S, color="darkgreen")


# ---------------------------------------------------------------------------
# Aussichtsturm (3 x 3 = 12 x 12), Plattform auf 26
# ---------------------------------------------------------------------------
def build_ViewTower(mb):
    S = "Static"
    top = 26
    mb.box((11.6, 0.6, 11.6), T(0, 0.3, 0), m("cobble", "b8b0a2"), S, bevel=0.08)
    # Vier Stahlbeine mit Kreuzverbänden
    steel = m("metal", "f3f1ea")
    for x in (-1, 1):
        for z in (-1, 1):
            mb.rod((x * 5, 0.5, z * 5), (x * 3.2, top, z * 3.2), 0.85, steel, S, seg=10)
            mb.box((1.6, 0.6, 1.6), T(x * 5, 0.6, z * 5), m("concrete", "9a948b"), S, bevel=0.05)
    levels = [0.5, 7, 13.5, 20, top]
    for li in range(len(levels) - 1):
        y0, y1 = levels[li], levels[li + 1]
        r0 = 5 - (y0 / top) * 1.8
        r1 = 5 - (y1 / top) * 1.8
        for i in range(4):
            a1 = i * math.pi / 2 + math.pi / 4
            a2 = a1 + math.pi / 2
            p1 = V(math.cos(a1), 0, math.sin(a1)) * r0 * math.sqrt(2)
            p2 = V(math.cos(a2), 0, math.sin(a2)) * r0 * math.sqrt(2)
            q1 = V(math.cos(a1), 0, math.sin(a1)) * r1 * math.sqrt(2)
            q2 = V(math.cos(a2), 0, math.sin(a2)) * r1 * math.sqrt(2)
            mb.rod(p1 + V(0, y0, 0), q2 + V(0, y1, 0), 0.3, m("metal", "2f7fd8"), S, seg=6)
            mb.rod(p2 + V(0, y0, 0), q1 + V(0, y1, 0), 0.3, m("metal", "2f7fd8"), S, seg=6)
            if li > 0:
                mb.rod(p1 + V(0, y0, 0), p2 + V(0, y0, 0), 0.4, m("metal", "2f7fd8"), S, seg=6)
    # Glas-Aufzugsschacht + Kabine
    mb.cyl(2.7, top, T(0, top / 2, 0), m("glass", "cfeaff"), S, seg=20, bevel=0)
    for y in range(2, top, 4):
        mb.torus(1.37, 0.08, T(0, y, 0), m("metal", "chrome"), S, seg=20, segr=5)
    mb.cyl(2.2, 3.0, T(0, 14, 0), m("paint", "purple"), S, seg=16)
    # Eingangshäuschen mit Aufzugstür (Platzhalter ElevatorDoor bei (0, 2.1, 5.6))
    mb.box((4.4, 4.6, 2.2), T(0, 2.3, 4.6), m("planksV", "f3f1ea"), S)
    mb.box((5.0, 0.35, 2.8), T(0, 4.75, 4.6), m("shingles", "2f7fd8"), S, bevel=0.04)
    mb.box((2.8, 3.9, 0.2), T(0, 2.05, 5.72), m("metal", "chrome"), S, bevel=0.03)
    mb.box((2.4, 3.6, 0.12), T(0, 2.1, 5.8), m("paint", "8a52c8"), S, bevel=0.02)
    mb.box((0.05, 3.4, 0.02), T(0, 2.1, 5.87), m("metal", "darkgrey"), S, bevel=0)
    mb.box((5.0, 1.2, 0.16), T(0, 4.6, 5.75), m("paint", "2f7fd8"), S, bevel=0.03)  # Schild
    # Plattform (Holzdeck) mit Geländer
    mb.box((10.4, 0.6, 10.4), T(0, top + 0.3, 0), m("planks", "b07a4a"), S, bevel=0.06)
    mb.box((10.6, 0.3, 10.6), T(0, top - 0.1, 0), m("metal", "2f7fd8"), S, bevel=0.04)
    railing(mb, [(-5, top + 0.6, -5), (5, top + 0.6, -5), (5, top + 0.6, 5), (-5, top + 0.6, 5)], h=1.3, color="white", closed=True, post_every=1.25)
    # Aufzugsausgang oben + Panel (Platzhalter TopPanel bei (0, 27.4, 1.5))
    mb.box((1.4, 1.6, 0.3), T(0, top + 1.4, 1.5), m("paint", "8a52c8"), S, bevel=0.04)
    mb.box((0.5, 0.5, 0.05), T(0, top + 1.6, 1.68), m("neon", "7fe08a"), S, bevel=0)
    # Pagodendach
    for x in (-1, 1):
        for z in (-1, 1):
            mb.cyl(0.4, 6.5, T(x * 4.6, top + 3.85, z * 4.6), m("paint", "f3f1ea"), S, seg=8)
    mb.lathe([(7.2, top + 6.8), (6.0, top + 7.3), (3.5, top + 8.8), (1.2, top + 10.2), (0.01, top + 10.8)], T(0, 0, 0), m("shingles", "d8343a"), S, seg=8)
    mb.lathe([(7.3, top + 6.6), (7.3, top + 6.9)], T(0, 0, 0), m("paint", "f5c63c"), S, seg=8)
    bulb_ring(mb, (0, 0, 0), 7.3, top + 6.5, 32, S, d=0.25, colors=("ffe9a8",))
    mb.cyl(0.25, 4, T(0, top + 12, 0), m("metal", "steel"), S, seg=6, bevel=0)
    mb.box((2.2, 1.3, 0.06), T(1.1, top + 13.3, 0), m("fabric", "f5c63c"), S, bevel=0)
    mb.sphere(0.5, T(0, top + 14.1, 0), m("paint", "gold"), S, seg=8, rings=5)
    # Fernrohre auf der Plattform
    for (x, z, a) in ((-3.8, -3.8, 0.8), (3.8, 3.8, -2.3)):
        mb.cyl(0.25, 1.4, T(x, top + 1.3, z), m("metal", "darkgrey"), S, seg=8)
        mb.cyl(0.45, 1.2, T(x, top + 2.15, z) @ RY(a) @ RX(1.2), m("metal", "brass"), S, seg=10)


# ---------------------------------------------------------------------------
# Eingangsportal (4 x 2 = 16 x 8)
# ---------------------------------------------------------------------------
def build_Entrance(mb):
    S = "Static"
    mb.box((16, 0.25, 8), T(0, 0.12, 0), m("cobble", "b8b0a2"), S, bevel=0.05)
    for x in (-6, 6):
        # Turm (Platzhalter Säule d2.6 x 8 bei x = ±6)
        mb.box((3.0, 0.8, 3.0), T(x, 0.4, 0), m("stone", "c2b9a8"), S, bevel=0.08)
        mb.cyl(2.6, 7.2, T(x, 4.2, 0), m("brick", "d8b48a"), S, seg=16)
        mb.torus(1.32, 0.12, T(x, 2.2, 0), m("paint", "white"), S, seg=20, segr=5)
        mb.torus(1.32, 0.12, T(x, 7.6, 0), m("paint", "white"), S, seg=20, segr=5)
        mb.cyl(3.2, 0.5, T(x, 8.1, 0), m("paint", "white"), S, seg=16)
        mb.lathe([(1.7, 8.3), (1.2, 9.6), (0.5, 11.0), (0.01, 11.6)], T(x, 0, 0), m("shingles", "8a52c8"), S, seg=16)
        mb.sphere(0.5, T(x, 11.8, 0), m("paint", "gold"), S, seg=10, rings=6)
        mb.cyl(0.1, 2.0, T(x, 12.9, 0), m("metal", "steel"), S, seg=6, bevel=0)
        mb.box((1.6, 0.9, 0.05), T(x + 0.82, 13.4, 0), m("fabric", "red" if x < 0 else "yellow"), S, bevel=0)
        for k in range(4):
            a = math.pi / 4 + k * math.pi / 2
            mb.box((0.5, 0.8, 0.12), T(x + math.cos(a) * 1.25, 5.4, math.sin(a) * 1.25) @ RY(-a + math.pi / 2), m("glass", "ffe7a0"), S, bevel=0.02)
        bulb_ring(mb, (x, 0, 0), 1.65, 8.4, 14, S, d=0.25, colors=("ffe9a8",))
    # Bogenträger (Platzhalter Arch 12 x 2.4 x 1.2 bei y 7.6): Schild-Tafel mit Glühbirnenrahmen
    mb.box((12.2, 2.4, 1.0), T(0, 7.6, 0), m("paint", "d8343a"), S, bevel=0.1)
    for dy in (-1.28, 1.28):
        mb.box((12.4, 0.2, 1.25), T(0, 7.6 + dy, 0), m("paint", "gold"), S, bevel=0.05)
    for z in (-0.66, 0.66):
        bulbs_line(mb, (-5.8, 6.25, z), (5.8, 6.25, z), 20, S, d=0.22, colors=("ffe9a8",))
        bulbs_line(mb, (-5.8, 8.95, z), (5.8, 8.95, z), 20, S, d=0.22, colors=("ffe9a8",))
    # geschwungener Bogen oben drauf
    arc = [V(-5.0 + 10.0 * k / 16, 9.0 + math.sin(math.pi * k / 16) * 1.6, 0) for k in range(17)]
    mb.tube(arc, 0.22, m("metal", "gold"), S, seg=8)
    for k in range(1, 16, 2):
        p = arc[k]
        mb.rod((p.x, 8.9, 0), (p.x, p.y, 0), 0.08, m("metal", "gold"), S)
    mb.sphere(0.9, T(0, 10.9, 0), m("paint", "f5c63c"), S, seg=14, rings=8)
    mb.sphere(0.4, T(0, 11.8, 0), m("paint", "red"), S, seg=10, rings=6)
    # Kassenhäuschen (Platzhalter bei (-4.2, 1.5, -2))
    mb.box((2.6, 3.0, 2.6), T(-4.2, 1.5, -2), m("planksV", "2fb3a8"), S)
    mb.box((1.6, 1.0, 0.06), T(-4.2, 2.1, -0.68), m("glass", "e0f4ff"), S, bevel=0)
    mb.box((2.0, 0.15, 0.5), T(-4.2, 1.5, -0.55), m("wood", "lightwood"), S, bevel=0.03)
    mb.lathe([(2.0, 3.0), (1.3, 3.7), (0.01, 4.3)], T(-4.2, 0, -2) @ RY(math.pi / 4), m("shingles", "d8343a"), S, seg=4)
    # Blumenkübel vor den Türmen
    for x in (-6, 6):
        for z in (2.6, -2.6):
            mb.cyl(1.3, 0.8, T(x, 0.65, z), m("stone", "c2b9a8"), S, seg=12)
            for k in range(5):
                a = 2 * math.pi * k / 5
                flower(mb, (x + math.cos(a) * 0.35, 1.0, z + math.sin(a) * 0.35), RAINBOW[(k * 3 + int(x)) % 8], S, s=1.1)


BUILDINGS = {
    "SnackStall": (build_SnackStall, {"yaw": 30, "pitch": 15}),
    "IceCream": (build_IceCream, {"yaw": 30, "pitch": 15}),
    "Lemonade": (build_Lemonade, {"yaw": 30, "pitch": 15}),
    "Burger": (build_Burger, {"yaw": 30, "pitch": 15}),
    "Currywurst": (build_Currywurst, {"yaw": 30, "pitch": 15}),
    "Pizza": (build_Pizza, {"yaw": 30, "pitch": 15}),
    "Popcorn": (build_Popcorn, {"yaw": 30, "pitch": 15}),
    "Donut": (build_Donut, {"yaw": 30, "pitch": 15}),
    "Milkshake": (build_Milkshake, {"yaw": 30, "pitch": 15}),
    "Toilet": (build_Toilet, {"yaw": 30, "pitch": 15}),
    "ViewTower": (build_ViewTower, {"yaw": 30, "pitch": 12}),
    "Entrance": (build_Entrance, {"yaw": 25, "pitch": 12}),
}
