"""Parkwelt-Modelle: Metallzaun, Zaunpfosten, Autos, Straßenlaterne, Berge, Tunnelportal, Tour-Bus,
Haltestelle, Besucherzentrum, "Zu verkaufen"-Schild, Weltkarten-Tafel.

Maße und Platzhalter-Teile passen zu src/shared/WorldModels.lua. Anders als die Park-Bauteile zeigt
die Vorderseite dieser Modelle nach -Z (Front von Autos/Bus/Laternenarm/Schildern).
Schild-Flächen (Board/Screen) liefert der Platzhalter im Spiel (Texte); hier nur Rahmen dahinter.
"""

import math
import random

from mathutils import Matrix, Vector

import bmesh
from common import P, m
from lib import RX, RY, RZ, T, V, look_at

FENCE_METAL = "2f4a3c"   # dunkles Tannengrün
FENCE_GOLD = "d4a93c"


# ---------------------------------------------------------------------------
# Hilfen
# ---------------------------------------------------------------------------
def side_prism(mb, profile, width, m_, mat, group="Static", bevel=0.05):
    """Seitenprofil [(z, y), ...] (Länge z, Höhe y) über die Breite width (X) extrudieren."""
    # prism: Polygon in XZ, Höhe entlang Y -> umbauen: lokal (a, b, c) -> Welt (b, c, a)
    swap = Matrix(((0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 0, 0), (0, 0, 0, 1)))
    mb.prism([(z, y) for (z, y) in profile], width, m_ @ swap, mat, group, bevel=bevel)


def wheel(mb, pos, d, w, rim_color="chrome", group="Static"):
    x, y, z = pos
    mb.cyl(d, w, T(x, y, z) @ RZ(math.pi / 2), m("rubber", "232428"), group, seg=16, bevel=0.12)
    side = 1 if x > 0 else -1
    mb.cyl(d * 0.55, 0.08, T(x + side * (w / 2 + 0.02), y, z) @ RZ(math.pi / 2), m("metal", rim_color), group, seg=12, bevel=0.02)
    mb.cyl(d * 0.18, 0.12, T(x + side * (w / 2 + 0.06), y, z) @ RZ(math.pi / 2), m("metal", "darkgrey"), group, seg=8, bevel=0)


# ---------------------------------------------------------------------------
# Metallzaun
# ---------------------------------------------------------------------------
def build_MetalFence(mb):
    metal = m("metal", FENCE_METAL)
    gold = m("metal", FENCE_GOLD)
    L = 16.0
    # Pfosten am -X-Ende (Platzhalter: 0.5 x 5.8 bei x = -7.75)
    px = -L / 2 + 0.25
    mb.box((0.5, 5.6, 0.5), T(px, 2.8, 0), metal, bevel=0.05)
    mb.box((0.75, 0.25, 0.75), T(px, 0.12, 0), metal, bevel=0.05)
    mb.box((0.65, 0.18, 0.65), T(px, 5.65, 0), metal, bevel=0.04)
    mb.sphere(0.55, T(px, 6.0, 0), gold, seg=10, rings=6)
    # Querriegel
    for y in (0.8, 4.3, 4.9):
        mb.box((L - 0.5, 0.2, 0.2), T(0.25, y, 0), metal, bevel=0.0)
    # Stäbe mit Speerspitzen
    n = 18
    x0, x1 = -L / 2 + 0.9, L / 2 - 0.4
    for i in range(n):
        x = x0 + (x1 - x0) * i / (n - 1)
        top = 5.35 if i % 2 == 0 else 5.05
        mb.cyl(0.13, top - 0.55, T(x, (top + 0.55) / 2, 0), metal, seg=5, bevel=0, caps=False)
        mb.cyl(0.32, 0.4, T(x, top + 0.18, 0), gold, seg=4, bevel=0, d2=0.0)
    # Zierringe zwischen den beiden oberen Riegeln
    for i in range(0, n - 1, 2):
        x = x0 + (x1 - x0) * (i + 0.5) / (n - 1)
        mb.torus(0.22, 0.045, T(x, 4.6, 0) @ RX(math.pi / 2), gold, seg=8, segr=3)
    # Bogen-Verzierung unten
    for i in range(0, n - 1, 2):
        x = x0 + (x1 - x0) * (i + 1) / (n - 1)
        mb.torus(0.38, 0.05, T(x, 0.8, 0) @ RX(math.pi / 2), metal, seg=6, segr=3, arc=math.pi)


def build_MetalFencePost(mb):
    metal = m("metal", FENCE_METAL)
    gold = m("metal", FENCE_GOLD)
    mb.box((0.9, 0.3, 0.9), T(0, 0.15, 0), metal, bevel=0.06)
    mb.box((0.6, 5.5, 0.6), T(0, 3.0, 0), metal, bevel=0.06)
    mb.box((0.8, 0.2, 0.8), T(0, 5.8, 0), metal, bevel=0.05)
    mb.sphere(0.75, T(0, 6.2, 0), gold, seg=12, rings=8)


# ---------------------------------------------------------------------------
# Autos (Front -Z)
# ---------------------------------------------------------------------------
CARS = {
    "CarHatch": dict(w=6.0, h=4.9, l=12.5, color="d8343a", kind="hatch"),
    "CarSedan": dict(w=6.2, h=4.9, l=14.0, color="2f7fd8", kind="sedan"),
    "CarVan": dict(w=6.6, h=6.2, l=14.0, color="f5c63c", kind="van"),
    "CarSUV": dict(w=6.6, h=5.4, l=13.5, color="f3f1ea", kind="suv"),
}


def _clip_z(poly, z0, z1):
    """Polygon [(z, y), ...] auf den Bereich z0 <= z <= z1 zuschneiden (Sutherland-Hodgman)."""
    def clip(pts, keep, cut):
        out = []
        n = len(pts)
        for i in range(n):
            a, b = pts[i], pts[(i + 1) % n]
            ka, kb = keep(a), keep(b)
            if ka:
                out.append(a)
            if ka != kb:
                out.append(cut(a, b))
        return out

    def cut_at(zc):
        def f(a, b):
            t = (zc - a[0]) / (b[0] - a[0])
            return (zc, a[1] + (b[1] - a[1]) * t)
        return f
    pts = clip(poly, lambda p: p[0] >= z0, cut_at(z0))
    pts = clip(pts, lambda p: p[0] <= z1, cut_at(z1))
    # doppelte Punkte entfernen
    res = []
    for p in pts:
        if not res or abs(res[-1][0] - p[0]) > 1e-4 or abs(res[-1][1] - p[1]) > 1e-4:
            res.append(p)
    if len(res) > 1 and abs(res[0][0] - res[-1][0]) < 1e-4 and abs(res[0][1] - res[-1][1]) < 1e-4:
        res.pop()
    return res


def _arch(zc, r, y0, steps=10):
    """Radlauf-Bogen von hinten nach vorne (z fallend), Unterkante y0."""
    pts = []
    for i in range(steps + 1):
        a = math.pi * i / steps
        pts.append((zc + r * math.cos(a), y0 + r * math.sin(a) * 1.05 + 0.25))
    return [(zc + r, y0)] + pts + [(zc - r, y0)]


def alloy_wheel(mb, pos, d, w, g="Static"):
    x, y, z = pos
    side = 1 if x > 0 else -1
    mb.cyl(d, w, T(x, y, z) @ RZ(math.pi / 2), m("rubber", "1d1e21"), g, seg=20, bevel=0.16)
    rim = m("metal", "c9ccd2")
    mb.cyl(d * 0.66, 0.06, T(x + side * (w / 2 + 0.01), y, z) @ RZ(math.pi / 2), m("metal", "34373d"), g, seg=18, bevel=0)
    for k in range(5):
        a = 2 * math.pi * k / 5
        mb.box((0.08, d * 0.3, 0.16), T(x + side * (w / 2 + 0.05), y, z) @ RX(a) @ T(0, d * 0.16, 0), rim, g, bevel=0.02)
    mb.cyl(d * 0.68, 0.1, T(x + side * (w / 2 + 0.04), y, z) @ RZ(math.pi / 2), rim, g, seg=18, bevel=0.02, caps=False)
    mb.cyl(d * 0.16, 0.14, T(x + side * (w / 2 + 0.07), y, z) @ RZ(math.pi / 2), rim, g, seg=10, bevel=0.02)


def car_seat(mb, x, z, top_y, fabric, wide=1.8):
    """Sitz mit Sitzfläche oben bei top_y, Lehne hinten (+Z), Blick nach -Z."""
    mb.box((wide, 0.38, 1.7), T(x, top_y - 0.19, z), fabric, bevel=0.14)
    mb.box((wide, 2.3, 0.4), T(x, top_y + 1.0, z + 0.95) @ RX(-0.17), fabric, bevel=0.14)
    mb.box((wide * 0.55, 0.6, 0.35), T(x, top_y + 2.45, z + 1.2) @ RX(-0.17), fabric, bevel=0.12)
    mb.box((wide * 0.9, 0.08, 1.5), T(x, top_y + 0.01, z - 0.05), m("fabric", "4a4d55"), bevel=0.03)


def build_car(mb, spec):
    """Modernes Auto mit offenem Innenraum (Sitze, Armaturenbrett, Lenkrad).
    Ursprung Mitte unten, Front -Z. Unterboden nicht tiefer als y 0.8, Dach innen >= 4.3.
    Sitze wie WorldModels: Fahrer x -1.3, Beifahrer x +1.3, Sitzfläche y 1.3,
    vorne z -0.05*l, hinten z +0.25*l."""
    w, h, l, kind = spec["w"], spec["h"], spec["l"], spec["kind"]
    paint = m("paint", spec["color"])
    trim = m("paint", "1b1d21")
    glass = m("glass", "6f93ad")
    inner = m("rubber", "2b2e34")
    fabric = m("fabric", spec.get("seat", "3a3d45"))
    hl = l / 2
    wheel_d = 2.3 if kind in ("van", "suv") else 2.2
    wy = wheel_d / 2
    axle = l * 0.32
    floor_y = 0.8
    seat_y = 1.3
    zf, zr = -0.05 * l, 0.25 * l
    roof_t = 0.28
    yr = h - roof_t  # Dachunterkante
    arch_r = wheel_d / 2 + 0.2
    if kind == "van":
        yb = 3.0
        zA0, zA1 = zf - 3.6, zf - 2.0
        zC1, zC0 = hl - 0.35, hl - 0.2
        nose = [(-hl, floor_y + 0.3), (-hl, 2.2), (-hl + 0.25, 2.75), (-hl + 1.2, yb - 0.05)]
        tail = [(hl, yb - 0.1), (hl, floor_y + 0.3)]
    elif kind == "suv":
        yb = 3.05
        zA0, zA1 = zf - 2.9, zf - 1.3
        zC1, zC0 = hl - 0.9, hl - 0.4
        nose = [(-hl, floor_y + 0.3), (-hl, 2.15), (-hl + 0.45, 2.65), (-hl + 2.0, 2.9)]
        tail = [(hl - 0.2, yb), (hl, yb - 0.4), (hl, floor_y + 0.3)]
    elif kind == "hatch":
        yb = 2.75
        zA0, zA1 = zf - 3.1, zf - 1.2
        zC1, zC0 = zr + 1.25, hl - 0.3
        nose = [(-hl, floor_y + 0.3), (-hl, 1.75), (-hl + 0.45, 2.2), (-hl + 2.0, 2.55)]
        tail = [(hl - 0.15, yb - 0.05), (hl, yb - 0.5), (hl, floor_y + 0.3)]
    else:  # sedan
        yb = 2.7
        zA0, zA1 = zf - 3.2, zf - 1.2
        zC1, zC0 = zr + 0.95, hl - 1.1
        nose = [(-hl, floor_y + 0.3), (-hl, 1.7), (-hl + 0.45, 2.15), (-hl + 2.2, 2.45)]
        tail = [(hl - 0.25, yb + 0.05), (hl, yb - 0.35), (hl, floor_y + 0.3)]
    # Seitenprofil mit Radläufen: vorne oben -> hinten -> unten zurück nach vorne
    body = nose + [(zA0, yb), (zC0 if kind != "van" else hl - 0.3, yb)] + tail
    bottom = [(hl - 0.35, floor_y)] + _arch(axle, arch_r, floor_y) + _arch(-axle, arch_r, floor_y) + [(-hl + 0.35, floor_y)]
    body = body + bottom
    # Vorbau und Heck massiv, Fahrgastraum offen (Seitenwände + Boden)
    zH = zA0 + 0.25
    zT = zr + 1.25 if kind != "van" else hl - 0.6
    side_prism(mb, _clip_z(body, -hl - 1, zH), w, T(0, 0, 0), paint, bevel=0.2)
    if zT < hl - 0.1:
        side_prism(mb, _clip_z(body, zT, hl + 1), w, T(0, 0, 0), paint, bevel=0.2)
    wall = _clip_z(body, zH - 0.1, zT + 0.1)
    for sx in (-1, 1):
        side_prism(mb, wall, 0.3, T(sx * (w / 2 - 0.15), 0, 0), paint, bevel=0.08)
        # Radhausschalen innen
        for az in (-axle, axle):
            mb.box((0.12, arch_r + 0.2, 2 * arch_r), T(sx * (w / 2 - 1.0), floor_y + (arch_r + 0.2) / 2, az), trim, bevel=0.03)
        if zT > axle - arch_r:
            mb.box((0.7, arch_r + 0.4, 2 * arch_r), T(sx * (w / 2 - 0.65), floor_y + (arch_r + 0.4) / 2 + 0.6, axle), inner, bevel=0.1)
    # Boden (innen) und Unterboden
    mb.box((w - 0.5, 0.22, zT - zH + 0.2), T(0, floor_y + 0.11, (zH + zT) / 2), inner, bevel=0.05)
    mb.box((w - 2.1, 0.12, l - 1.2), T(0, floor_y + 0.06, 0), trim, bevel=0.03)
    # Glasdach-Aufbau: Seitenscheiben, Frontscheibe, Heckscheibe, Dach
    cabin = [(zA0 + 0.05, yb), (zA1, yr), (zC1, yr), (zC0, yb)]
    for sx in (-1, 1):
        side_prism(mb, cabin, 0.1, T(sx * (w / 2 - 0.32), 0, 0), glass, bevel=0.0)
    side_prism(mb, [(zA0, yb - 0.05), (zA1, yr), (zA1 + 0.12, yr), (zA0 + 0.14, yb - 0.05)], w - 0.62, T(0, 0, 0), glass, bevel=0.0)
    side_prism(mb, [(zC0, yb - 0.05), (zC1, yr), (zC1 - 0.12, yr), (zC0 - 0.14, yb - 0.05)], w - 0.62, T(0, 0, 0), glass, bevel=0.0)
    roof_col = trim if kind in ("hatch", "suv") else paint
    mb.box((w - 0.4, roof_t + 0.1, zC1 - zA1 + 0.35), T(0, h - roof_t / 2 - 0.05, (zA1 + zC1) / 2), roof_col, bevel=0.18)
    # Säulen: A, B, C (schwarz glänzend = "schwebendes Dach")
    zB = (zf + zr) / 2 + 0.35
    for sx in (-1, 1):
        x = sx * (w / 2 - 0.3)
        mb.rod((x, yb, zA0 + 0.05), (x, yr, zA1), 0.28, trim, seg=8)
        mb.rod((x, yb, zC0), (x, yr, zC1), 0.32, trim, seg=8)
        mb.box((0.2, yr - yb, 0.4), T(x, (yr + yb) / 2, zB), trim, bevel=0.04)
        # Zierleiste an der Fensterlinie
        mb.box((0.08, 0.1, zC0 - zA0), T(sx * (w / 2 + 0.01), yb + 0.02, (zA0 + zC0) / 2), m("metal", "c9ccd2"), bevel=0.02)
        # Türfugen und versenkte Griffe
        for zs in (zA0 + 0.3, zB, zT - 0.05 if kind != "van" else zr + 1.2):
            mb.box((0.04, yb - 1.25, 0.05), T(sx * (w / 2 + 0.005), (yb + 1.25) / 2, zs), trim, bevel=0.0)
        for zg in (zB - 0.9, zB + 1.8):
            mb.box((0.06, 0.12, 0.7), T(sx * (w / 2 + 0.02), yb - 0.35, zg), m("metal", "c9ccd2"), bevel=0.02)
        # Außenspiegel
        mb.box((0.55, 0.38, 0.55), T(sx * (w / 2 + 0.3), yb + 0.35, zA0 + 0.6), roof_col, bevel=0.1)
        mb.box((0.3, 0.16, 0.2), T(sx * (w / 2 + 0.12), yb + 0.2, zA0 + 0.6), trim, bevel=0.04)
        # Schwelle (Seitenschweller)
        mb.box((0.1, 0.35, 2 * (axle - arch_r) - 0.2), T(sx * (w / 2 + 0.03), floor_y + 0.3, 0), trim, bevel=0.04)
    if kind == "suv":
        for sx in (-1, 1):
            mb.box((0.15, 0.22, zC1 - zA1 - 0.6), T(sx * (w / 2 - 0.6), h + 0.13, (zA1 + zC1) / 2), m("metal", "c9ccd2"), bevel=0.04)
        # Unterfahrschutz und Radlauf-Verbreiterungen
        mb.box((w * 0.6, 0.3, 0.4), T(0, floor_y + 0.35, -hl - 0.05), m("metal", "c9ccd2"), bevel=0.08)
    # Front: LED-Lichtleiste über die ganze Breite, Scheinwerfer, Grill-Schlitz, Stoßstange
    ny = nose[1][1]
    mb.box((w - 0.8, 0.09, 0.08), T(0, ny + 0.15, -hl - 0.03), m("neon", "f4f8ff"), bevel=0.02)
    for sx in (-1, 1):
        mb.box((1.3, 0.3, 0.1), T(sx * (w / 2 - 0.95), ny - 0.12, -hl - 0.03), m("neon", "fbfdff"), bevel=0.05)
        mb.box((1.0, 0.32, 0.1), T(sx * (w / 2 - 0.75), tail[-2][1] - 0.55, hl + 0.03), m("neon", "c4161d"), bevel=0.04)
    mb.box((w - 0.2, 0.08, 0.08), T(0, tail[-2][1] - 0.2, hl + 0.03), m("neon", "e2232b"), bevel=0.02)
    mb.box((w * 0.5, 0.35, 0.08), T(0, floor_y + 0.75, -hl - 0.03), trim, bevel=0.05)
    mb.box((w * 0.25, 0.09, 0.06), T(0, ny - 0.15, -hl - 0.04), m("metal", "c9ccd2"), bevel=0.02)
    for zz, sgn in ((-hl, -1), (hl, 1)):
        mb.box((w + 0.05, 0.45, 0.35), T(0, floor_y + 0.3, zz + sgn * 0.05), trim, bevel=0.14)
    mb.box((1.9, 0.5, 0.05), T(0, floor_y + 1.0, hl + 0.06), m("paint", "f3f1ea"), bevel=0.01)
    mb.box((1.9, 0.5, 0.05), T(0, floor_y + 0.85, -hl - 0.08), m("paint", "f3f1ea"), bevel=0.01)
    # Innenraum: Armaturenbrett mit Bildschirm, Lenkrad, Mittelkonsole, Sitze
    dash_z1 = zf - 2.0
    mb.box((w - 0.65, 0.75, dash_z1 - zA0 + 0.1), T(0, yb - 0.2, (zA0 + dash_z1) / 2), inner, bevel=0.15)
    mb.box((w - 0.7, 0.9, 0.35), T(0, yb - 0.9, dash_z1 - 0.1), inner, bevel=0.1)
    mb.box((1.7, 0.6, 0.07), T(0.3, yb + 0.35, dash_z1 - 0.35) @ RX(0.25), m("neon", "5fb8ff"), bevel=0.02)
    mb.box((1.85, 0.72, 0.05), T(0.3, yb + 0.35, dash_z1 - 0.39) @ RX(0.25), trim, bevel=0.02)
    sw = T(-1.3, yb + 0.05, zf - 1.75) @ RX(math.pi / 2 - 0.35)
    mb.torus(0.45, 0.075, sw, trim, seg=20, segr=8)
    mb.box((0.8, 0.08, 0.12), sw, trim, bevel=0.02)
    mb.rod((-1.3, yb + 0.05 - 0.1, zf - 1.75 - 0.0), (-1.3, yb - 0.35, dash_z1 - 0.2), 0.16, trim, seg=8)
    mb.box((0.75, 0.7, 2.2), T(0, floor_y + 0.55, zf - 0.3), inner, bevel=0.12)
    mb.box((0.5, 0.06, 0.8), T(0, floor_y + 0.92, zf - 0.6), m("metal", "c9ccd2"), bevel=0.02)
    for sx in (-1, 1):
        car_seat(mb, sx * 1.3, zf, seat_y, fabric)
        car_seat(mb, sx * 1.3, zr, seat_y, fabric)
    # Radhausschalen, Räder
    for z in (-axle, axle):
        for sx in (-1, 1):
            # eigene Gruppe je Rad (WheelFL/FR/RL/RR, vorne = -Z, links = -X): das Spiel dreht sie
            g = "Wheel" + ("F" if z < 0 else "R") + ("L" if sx < 0 else "R")
            alloy_wheel(mb, (sx * (w / 2 - 0.45), wy, z), wheel_d, 0.8, g)


def car_builder(car_id):
    def fn(mb):
        build_car(mb, CARS[car_id])
    return fn


# ---------------------------------------------------------------------------
# Straßenlaterne (Arm zeigt nach -Z)
# ---------------------------------------------------------------------------
def build_StreetLamp(mb):
    metal = m("metal", "4d535b")
    mb.cyl(1.3, 0.5, T(0, 0.25, 0), m("concrete", "bdb6aa"), seg=12, bevel=0.05)
    mb.cyl(0.8, 1.6, T(0, 1.1, 0), metal, seg=12, bevel=0.05, d2=0.55)
    mb.cyl(0.5, 14.2, T(0, 8.9, 0), metal, seg=10, bevel=0, d2=0.32)
    # gebogener Arm
    pts = []
    for i in range(9):
        t = i / 8
        a = t * math.pi / 2
        pts.append((0, 15.0 + math.sin(a) * 0.9 + (0.0 if t < 1 else 0), -(1 - math.cos(a)) * 1.2 - t * 3.6))
    mb.tube(pts, 0.14, metal, seg=8)
    # Leuchtkopf
    mb.box((1.5, 0.45, 2.6), T(0, 15.75, -4.6), metal, bevel=0.15)
    mb.box((1.2, 0.12, 2.2), T(0, 15.47, -4.6), m("neon", "fff1c4"), bevel=0.03)
    # Wimpel-Halter (bunter Parkgruß)
    mb.box((0.12, 3.0, 1.6), T(0.35, 11.0, 0.85), m("fabric", P["pink"]), bevel=0.0)
    mb.rod((0.2, 12.6, 0.0), (0.2, 12.6, 1.7), 0.1, metal)
    mb.rod((0.2, 9.4, 0.0), (0.2, 9.4, 1.7), 0.1, metal)


# ---------------------------------------------------------------------------
# Berge (Durchmesser ~440, Höhe je Variante), Schnee oben, Wiese unten, Tannen am Hang
# ---------------------------------------------------------------------------
MOUNTAINS = {"MountainA": (260, 3), "MountainB": (220, 7), "MountainC": (190, 11)}


def _value_noise(seed):
    """Glattes 2D-Wertrauschen (fBm) für natürliche Bergformen."""
    rnd = random.Random(seed * 7919)
    perm = list(range(256))
    rnd.shuffle(perm)
    vals = [rnd.uniform(-1, 1) for _ in range(256)]

    def lat(ix, iz):
        return vals[perm[(perm[ix & 255] + iz) & 255]]

    def noise(x, z):
        ix, iz = math.floor(x), math.floor(z)
        fx, fz = x - ix, z - iz
        ux, uz = fx * fx * (3 - 2 * fx), fz * fz * (3 - 2 * fz)
        a = lat(ix, iz) + (lat(ix + 1, iz) - lat(ix, iz)) * ux
        b = lat(ix, iz + 1) + (lat(ix + 1, iz + 1) - lat(ix, iz + 1)) * ux
        return a + (b - a) * uz

    def fbm(x, z, octaves=5):
        amp, freq, tot, norm = 1.0, 1.0, 0.0, 0.0
        for _ in range(octaves):
            tot += amp * noise(x * freq, z * freq)
            norm += amp
            amp *= 0.5
            freq *= 2.03
        return tot / norm

    def ridged(x, z, octaves=4):
        amp, freq, tot, norm = 1.0, 1.0, 0.0, 0.0
        for _ in range(octaves):
            n = 1 - abs(noise(x * freq, z * freq))
            tot += amp * n * n
            norm += amp
            amp *= 0.5
            freq *= 2.1
        return tot / norm
    return fbm, ridged


def build_mountain(mb, height, seed):
    """Realistischer Berg: Grate und Rinnen aus Rauschen, Material nach Höhe UND Hangneigung
    (flach + tief = Wiese, steil = Fels, hoch = Schnee mit ausgefranster Grenze), Nadelwald-Gürtel,
    Felsbrocken am Fuß. Fußkreis ~440 wie bisher, damit die Platzierung in der Welt gleich bleibt."""
    rnd = random.Random(seed)
    fbm, ridged = _value_noise(seed)
    R = 220.0
    rings, segs = 40, 112
    peaks = [(rnd.uniform(-60, 60), rnd.uniform(-60, 60), rnd.uniform(0.5, 0.78)) for _ in range(2)]

    def h_at(x, z):
        r = math.hypot(x, z) / R
        if r >= 1:
            return 0.0
        base = max(0.0, 1 - r) ** 2.1
        for (px, pz, k) in peaks:
            d = math.hypot(x - px * 1.6, z - pz * 1.6) / (R * 0.55)
            base = max(base, k * max(0.0, 1 - d) ** 2.2)
        # Grate/Rinnen (ridged) oben stärker, sanfte Hügel (fbm) unten; Rand läuft flach aus
        u, v = x / 70.0, z / 70.0
        rid = (ridged(u, v) - 0.45) * 0.42 * min(1.0, r * 2.2) * (1 - r) ** 0.5
        hill = fbm(u * 1.7 + 11, v * 1.7 + 5) * 0.06 * (1 - r)
        edge = min(1.0, (1 - r) / 0.12)
        return height * max(0.0, (base + rid * base ** 0.35 + hill) * edge)

    pts = {}
    for i in range(rings + 1):
        rr = R * (i / rings) ** 0.92
        for j in range(segs):
            a = 2 * math.pi * j / segs
            wob = 1 + 0.07 * fbm(math.cos(a) * 2 + 3, math.sin(a) * 2 + 7) if i == rings else 1
            x, z = math.cos(a) * rr * wob, math.sin(a) * rr * wob
            y = h_at(x, z) if i < rings else -2.0
            pts[(i, j)] = (x, y, z)
    snow_line = height * 0.62
    bm_g, bm_d, bm_r, bm_s = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    for i in range(rings):
        for j in range(segs):
            j2 = (j + 1) % segs
            quad = [pts[(i, j)], pts[(i + 1, j)], pts[(i + 1, j2)], pts[(i, j2)]]
            if i == 0:
                quad = [pts[(0, 0)], pts[(1, j)], pts[(1, j2)]]
            for tri in ((quad[0], quad[1], quad[2]),) + (((quad[0], quad[2], quad[3]),) if len(quad) == 4 else ()):
                ax, ay, az = tri[1][0] - tri[0][0], tri[1][1] - tri[0][1], tri[1][2] - tri[0][2]
                bx, by_, bz = tri[2][0] - tri[0][0], tri[2][1] - tri[0][1], tri[2][2] - tri[0][2]
                nx, ny, nz = ay * bz - az * by_, az * bx - ax * bz, ax * by_ - ay * bx
                ln = math.sqrt(nx * nx + ny * ny + nz * nz) or 1
                up = abs(ny) / ln  # 1 = flach, 0 = senkrecht
                cy = sum(p[1] for p in tri) / 3
                cx, cz = sum(p[0] for p in tri) / 3, sum(p[2] for p in tri) / 3
                jitter = fbm(cx / 25 + 40, cz / 25 + 9) * height * 0.09
                if cy > snow_line + jitter and up > 0.35:
                    target = bm_s
                elif cy > snow_line + jitter + height * 0.1:
                    target = bm_s if up > 0.2 else bm_r
                elif up < 0.42 or cy > height * 0.5 + jitter:
                    target = bm_r
                elif cy > height * 0.24 + jitter or up < 0.6:
                    target = bm_d  # Bergwiese / Geröll-Übergang
                else:
                    target = bm_g
                vs = [target.verts.new(p) for p in tri]
                try:
                    target.faces.new(vs)
                except ValueError:
                    pass
    for bm_, mat in ((bm_g, m("grass", "6fae55")), (bm_d, m("grass", "8f9a5a")), (bm_r, m("rock", "857c72")), (bm_s, m("sand", "f4f7fb"))):
        if not bm_.faces:
            bm_.free()
            continue
        bmesh.ops.remove_doubles(bm_, verts=bm_.verts, dist=0.01)
        for f in bm_.faces:
            f.normal_update()
            if f.normal.y < 0:
                f.normal_flip()
        mb.add(bm_, T(0, 0, 0), mat)
    # Nadelwald-Gürtel: in Gruppen (Waldstücke), nur auf nicht zu steilem, tiefem Hang
    def slope_ok(x, z):
        e = 3.0
        dx = h_at(x + e, z) - h_at(x - e, z)
        dz = h_at(x, z + e) - h_at(x, z - e)
        return math.hypot(dx, dz) / (2 * e) < 0.75

    placed = 0
    for c in range(34):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0.5, 0.9) * R
        cx, cz = math.cos(a) * r, math.sin(a) * r
        for k in range(rnd.randint(5, 9)):
            x = cx + rnd.gauss(0, 12)
            z = cz + rnd.gauss(0, 12)
            if math.hypot(x, z) > R * 0.95:
                continue
            y = h_at(x, z)
            if y > height * 0.4 or not slope_ok(x, z):
                continue
            s = rnd.uniform(8, 16)
            lean = RX(rnd.uniform(-0.04, 0.04)) @ RZ(rnd.uniform(-0.04, 0.04))
            mb.cyl(s * 0.1, s * 0.35, T(x, y + s * 0.12, z), m("bark", "5e3b22"), seg=5, bevel=0)
            shade = rnd.choice(("2c6b34", "275f30", "33753a", "1f5229"))
            for t, (w, hh, oy) in enumerate(((0.8, 0.62, 0.42), (0.62, 0.5, 0.72), (0.42, 0.4, 0.98))):
                mb.cyl(s * w, s * hh, T(x, y + s * oy, z) @ lean @ RY(rnd.uniform(0, 3)), m("leaves", shade), seg=7, bevel=0, d2=0.0)
            placed += 1
    # Felsbrocken am Fuß und im Geröll
    for k in range(26):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(0.45, 0.97) * R
        x, z = math.cos(a) * r, math.sin(a) * r
        y = h_at(x, z)
        d = rnd.uniform(4, 11)
        mb.blob(d, T(x, y + d * 0.15, z) @ RY(rnd.uniform(0, 6)), m("rock", "7d756c"), subdiv=1, noise=0.3, seed=seed * 100 + k, squash=0.6)
    mb.all_smooth = False


def mountain_builder(mid):
    height, seed = MOUNTAINS[mid]

    def fn(mb):
        build_mountain(mb, height, seed)
    return fn


# ---------------------------------------------------------------------------
# Tunnelportal (Öffnung nach -Z, 70 breit, 30 tief)
# ---------------------------------------------------------------------------
def build_TunnelPortal(mb):
    concrete = m("concrete", "c2bcb0")
    rnd = random.Random(5)
    # Portalwand mit Bogen-Öffnung (Halbkreis oben), als Prisma in der XY-Ebene
    W, H = 70.0, 40.0
    ow, oh = 36.0, 16.0  # Öffnung: 36 breit, gerade bis 16, dann Bogen bis 34
    arc = []
    for i in range(17):
        a = math.pi * i / 16
        arc.append((math.cos(a) * ow / 2, oh + math.sin(a) * 18))
    # Wand-Polygon: außen herum, dann innen die Öffnung (als Rahmen aus Stücken bauen)
    face = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))  # XZ-Prisma -> XY-Wand (Dicke entlang Z)
    # linke und rechte Wangen
    for sx in (-1, 1):
        x0 = sx * ow / 2
        x1 = sx * W / 2
        mb.box((abs(x1 - x0), H, 4), T((x0 + x1) / 2, H / 2, -13), concrete, bevel=0.3)
    # Bogen oben aus Segmenten
    for i in range(16):
        a0 = math.pi * i / 16
        a1 = math.pi * (i + 1) / 16
        p0 = (math.cos(a0) * ow / 2, oh + math.sin(a0) * 18)
        p1 = (math.cos(a1) * ow / 2, oh + math.sin(a1) * 18)
        poly = [(p0[0], p0[1]), (p1[0], p1[1]), (p1[0], H), (p0[0], H)]
        mb.prism(poly, 4, T(0, 0, -13) @ face, concrete, bevel=0.0)
    # Bogen-Einfassung (Ziersteine)
    for i in range(17):
        a = math.pi * i / 16
        p = (math.cos(a) * (ow / 2 + 1), oh + math.sin(a) * 19)
        mb.box((2.2, 2.2, 4.6), T(p[0], p[1], -13) @ RZ(a - math.pi / 2), m("stone", "a39a8c"), bevel=0.2)
    # Gesims oben mit Jahreszahl-Feld
    mb.box((W + 2, 2, 5), T(0, H + 1, -13), m("stone", "a39a8c"), bevel=0.3)
    # Tunnelröhre innen (dunkel), Straße innen
    for i in range(16):
        a0 = math.pi * i / 16
        a1 = math.pi * (i + 1) / 16
        p0 = V(math.cos(a0) * ow / 2, oh + math.sin(a0) * 18, 0)
        p1 = V(math.cos(a1) * ow / 2, oh + math.sin(a1) * 18, 0)
        mid = (p0 + p1) / 2
        length = (p1 - p0).length
        mb.box((length + 0.3, 0.6, 26), T(mid.x, mid.y, 2) @ RZ(math.atan2(p1.y - p0.y, p1.x - p0.x)), m("paint", "2b2b30"), bevel=0.0)
    for sx in (-1, 1):
        mb.box((0.6, oh, 26), T(sx * ow / 2, oh / 2, 2), m("paint", "2b2b30"), bevel=0.0)
    mb.box((ow, 0.4, 26), T(0, 0.1, 2), m("paint", "3c3d43"), bevel=0.0)
    mb.box((ow, oh + 18, 0.6), T(0, (oh + 18) / 2, 14.5), m("paint", "0d0d10"), bevel=0.0)
    # Tunnellampen
    for z in (-6, 0, 6, 12):
        for sx in (-1, 1):
            mb.box((0.4, 0.8, 1.6), T(sx * (ow / 2 - 0.5), 12, z), m("neon", "ffd27a"), bevel=0.05)
    # Felsen drumherum
    for k in range(26):
        a = rnd.uniform(0.05, math.pi - 0.05)
        r = rnd.uniform(36, 48)
        x, y = math.cos(a) * r, 8 + math.sin(a) * r * 0.85
        d = rnd.uniform(14, 24)
        mb.blob(d, T(x, y, rnd.uniform(-8, 10)) @ RY(rnd.uniform(0, 6)), m("rock", "8a8178"), subdiv=1, noise=0.25, seed=40 + k, squash=0.8)
    # Efeu / Büsche am Fuß
    for k in range(10):
        sx = rnd.choice((-1, 1))
        x = sx * rnd.uniform(20, 34)
        mb.blob(rnd.uniform(3, 5), T(x, 1.5, -15 + rnd.uniform(-1, 1)), m("leaves", "3f9b46"), subdiv=1, noise=0.2, seed=90 + k, squash=0.8)


# ---------------------------------------------------------------------------
# Tour-Bus (offen, 8 breit, 30 lang, Front -Z)
# ---------------------------------------------------------------------------
def build_TourBus(mb):
    yellow = m("paint", "f5c63c")
    red = m("paint", "d8343a")
    white = m("paint", "f3f1ea")
    dark = m("paint", "2a2c31")
    W, L = 8.0, 30.0
    hl = L / 2
    # Unterbau
    body = [(-hl, 1.0), (-hl, 3.6), (-hl + 0.6, 5.2), (hl - 0.4, 5.2), (hl, 4.6), (hl, 1.0)]
    side_prism(mb, body, W, T(0, 0, 0), yellow, bevel=0.3)
    mb.box((W + 0.08, 0.7, L - 1.0), T(0, 3.3, 0.2), red, bevel=0.1)
    # Fahrerkabine vorne mit Windschutzscheibe
    cab = [(-hl + 0.6, 5.1), (-hl + 1.4, 9.6), (-hl + 5.0, 9.6), (-hl + 5.0, 5.1)]
    side_prism(mb, cab, W - 0.2, T(0, 0, 0), yellow, bevel=0.2)
    mb.box((W - 0.8, 3.2, 0.2), T(0, 7.6, -hl + 0.95) @ RX(-0.18), m("glass", "9fc8e0"), bevel=0.05)
    for sx in (-1, 1):
        mb.box((0.2, 2.4, 2.6), T(sx * (W / 2 - 0.05), 7.5, -hl + 3.2), m("glass", "9fc8e0"), bevel=0.05)
    # Geländer am offenen Teil
    metal = m("metal", "d6dbe0")
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.15)
        mb.rod((x, 7.0, -hl + 5.2), (x, 7.0, hl - 0.8), 0.18, metal)
        for z in range(-9, 15, 3):
            mb.rod((x, 5.2, z), (x, 7.0, z), 0.12, metal)
    mb.rod((-W / 2 + 0.15, 7.0, hl - 0.8), (W / 2 - 0.15, 7.0, hl - 0.8), 0.18, metal)
    # Bänke (5 Reihen, Platzhalter bei z = -6..10)
    for i in range(5):
        z = -6 + i * 4
        mb.box((W - 1.0, 0.5, 1.5), T(0, 5.65, z), m("paint", "2f7fd8"), bevel=0.15)
        mb.box((W - 1.0, 1.6, 0.35), T(0, 6.6, z + 0.8), m("paint", "2f7fd8"), bevel=0.12)
    # Sonnendach: Stangen + gestreiftes Dach
    for sx in (-1, 1):
        for z in (-10, 0, 12):
            mb.cyl(0.3, 5.8, T(sx * 3.8, 8.1, z), metal, seg=8, bevel=0)
    for k in range(10):
        z0 = -12 + k * 2.6
        mb.box((W + 0.6, 0.3, 2.6), T(0, 11.1 + (0.12 if k % 2 else 0), z0 + 1.3), red if k % 2 == 0 else white, bevel=0.05)
    # Fransen am Dachrand
    for sx in (-1, 1):
        for k in range(26):
            z = -12 + k
            mb.box((0.08, 0.5, 0.8), T(sx * (W / 2 + 0.3), 10.7, z + 0.5), red if k % 2 == 0 else white, bevel=0.0)
    # Stoßstangen, Lichter
    mb.box((W + 0.2, 0.8, 0.6), T(0, 1.4, -hl - 0.1), dark, bevel=0.2)
    mb.box((W + 0.2, 0.8, 0.6), T(0, 1.4, hl + 0.1), dark, bevel=0.2)
    for sx in (-1, 1):
        mb.cyl(1.0, 0.2, T(sx * 2.8, 3.0, -hl - 0.05) @ RX(math.pi / 2), m("neon", "fff6d8"), seg=12, bevel=0)
        mb.box((0.9, 0.6, 0.12), T(sx * 3.0, 3.6, hl + 0.05), m("neon", "e0282e"), bevel=0.04)
    # Räder
    for z in (-9, 10):
        for sx in (-1, 1):
            mb.box((0.3, 2.2, 3.8), T(sx * (W / 2 - 0.05), 1.9, z), dark, bevel=0.1)
            wheel(mb, (sx * 3.6, 1.5, z), 3.0, 1.0)
    # Schild "TOUR" vorne oben (bunte Kugeln als Lichterkette)
    for i in range(9):
        x = -W / 2 + 0.4 + i * (W - 0.8) / 8
        mb.sphere(0.35, T(x, 11.5, -12), m("neon", ["d8343a", "f5c63c", "2f7fd8"][i % 3]), seg=8, rings=5)


# ---------------------------------------------------------------------------
# Haltestelle (14 breit, Front -Z zur Straße)
# ---------------------------------------------------------------------------
def build_BusStop(mb):
    metal = m("metal", "4d535b")
    glass = m("glass", "bfe2f2")
    mb.box((14.4, 0.3, 6.4), T(0, 0.15, 0), m("concrete", "cfc8bc"), bevel=0.05)
    for sx in (-1, 1):
        mb.box((0.35, 9.0, 0.35), T(sx * 6.8, 4.5, 2.6), metal, bevel=0.04)
        mb.box((0.35, 9.0, 0.35), T(sx * 6.8, 4.5, -2.4), metal, bevel=0.04)
        # Seitenscheiben
        mb.box((0.12, 6.0, 4.2), T(sx * 6.8, 4.0, 0.3), glass, bevel=0.02)
    mb.box((13.4, 7.0, 0.12), T(0, 4.3, 2.6), glass, bevel=0.02)
    mb.box((13.6, 0.25, 0.3), T(0, 7.9, 2.6), metal, bevel=0.03)
    mb.box((13.6, 0.25, 0.3), T(0, 0.8, 2.6), metal, bevel=0.03)
    # Dach leicht geneigt, rot
    mb.box((15.2, 0.45, 6.8), T(0, 9.25, 0) @ RX(0.06), m("paint", "d8343a"), bevel=0.12)
    mb.box((15.4, 0.6, 0.3), T(0, 9.05, -3.35), m("paint", "f3f1ea"), bevel=0.05)
    # Bank aus Holz
    mb.box((9.2, 0.35, 1.6), T(0, 2.0, 1.6), m("planks", "b07a4a"), bevel=0.06)
    for sx in (-1, 1):
        mb.box((0.25, 2.0, 1.2), T(sx * 4.2, 1.0, 1.8), metal, bevel=0.04)
    # Schildrahmen hinter der Text-Tafel (Tafel 6 x 2.4 bei y 11.2)
    mb.box((6.6, 3.0, 0.3), T(0, 11.2, 0.3), m("paint", "2f7fd8"), bevel=0.08)
    mb.box((0.3, 2.2, 0.3), T(0, 10.2, 0.3), metal, bevel=0.03)
    # Haltestellenmast mit H-Schild
    mb.cyl(0.25, 11, T(-8.2, 5.5, -2.4), metal, seg=8, bevel=0)
    mb.cyl(2.0, 0.2, T(-8.2, 10.6, -2.4) @ RX(math.pi / 2), m("paint", "f5c63c"), seg=20, bevel=0.03)
    mb.box((0.9, 1.2, 0.25), T(-8.2, 10.6, -2.55), m("paint", "3f9b46"), bevel=0.02)


# ---------------------------------------------------------------------------
# Besucherzentrum (80 breit, 40 tief, Eingang -Z)
# ---------------------------------------------------------------------------
def build_VisitorCenter(mb):
    cream = m("paint", "efe3c6")
    red = m("rooftiles", "d8343a")
    glass = m("glass", "9fc8e0")
    white = m("paint", "f3f1ea")
    # Sockel und Gebäude (Front bei z = -10, hinten z = +20)
    mb.box((82, 1.0, 32), T(0, 0.5, 5), m("stone", "c2b9a8"), bevel=0.2)
    mb.box((80, 22, 30), T(0, 12, 5), cream, bevel=0.3)
    # Große Glasfront mit Sprossen
    mb.box((50, 13, 0.3), T(0, 7.5, -10.1), glass, bevel=0.05)
    for k in range(11):
        x = -25 + k * 5
        mb.box((0.4, 13.4, 0.5), T(x, 7.5, -10.2), white, bevel=0.05)
    mb.box((50.8, 0.5, 0.6), T(0, 14.2, -10.2), white, bevel=0.05)
    # Obere Fenster
    for k in range(-3, 4):
        mb.box((6, 4, 0.3), T(k * 10, 18.5, -10.1), glass, bevel=0.05)
        mb.box((6.6, 0.5, 0.8), T(k * 10, 16.3, -10.3), white, bevel=0.05)
    # Satteldach mit Überstand
    for side in (-1, 1):
        mb.box((86, 0.8, 19), T(0, 26.5, 5 + side * 8.6) @ RX(side * 0.32), red, bevel=0.1)
    mb.box((86, 1.0, 1.2), T(0, 29.2, 5), red, bevel=0.2)
    # Giebel
    for sx in (-1, 1):
        side_prism(mb, [(-10, 23), (20, 23), (5, 29.3)], 0.6, T(sx * 39.75, 0, 0), cream, bevel=0.0)
    # Vordach über dem Eingang auf Säulen
    mb.box((32, 1.0, 12), T(0, 16, -15), m("paint", "2f7fd8"), bevel=0.2)
    for x in (-15, -5, 5, 15):
        mb.cyl(1.0, 15.5, T(x, 8.0, -20), white, seg=12)
        mb.cyl(1.6, 0.6, T(x, 0.3, -20), m("stone", "a39a8c"), seg=12)
    # Rahmen hinter der Text-Tafel (Tafel 40 x 6 bei y 20, z -10.5)
    mb.box((42, 7.2, 0.4), T(0, 20, -10.15), m("paint", "2f7fd8"), bevel=0.15)
    # Riesenrad-Emblem auf dem Dach
    mb.torus(5.0, 0.35, T(0, 36, 5) @ RX(math.pi / 2), m("metal", "f5c63c"), seg=24, segr=6)
    for k in range(8):
        a = k * math.pi / 4
        mb.rod((0, 36, 5), (math.cos(a) * 5, 36 + math.sin(a) * 5, 5), 0.2, m("metal", "f3f1ea"))
        mb.sphere(1.0, T(math.cos(a) * 5, 36 + math.sin(a) * 5, 5), m("paint", ["d8343a", "2f7fd8", "3f9b46", "8a52c8"][k % 4]), seg=10, rings=6)
    mb.box((1.0, 6, 1.0), T(-1.5, 31.5, 5) @ RZ(0.25), m("metal", "f3f1ea"), bevel=0.05)
    mb.box((1.0, 6, 1.0), T(1.5, 31.5, 5) @ RZ(-0.25), m("metal", "f3f1ea"), bevel=0.05)
    # Blumenkästen vor dem Gebäude
    for x in (-34, -28, 28, 34):
        mb.box((5, 1.6, 2.4), T(x, 0.8, -12.5), m("planks", "b07a4a"), bevel=0.08)
        for k in range(5):
            mb.sphere(0.9, T(x - 2 + k, 2.0, -12.5), m("paint", ["ef7fb4", "f5c63c", "d8343a"][k % 3]), seg=8, rings=5)
    # Fahnen
    for x in (-38, 38):
        mb.cyl(0.4, 22, T(x, 11, -14), m("metal", "d6dbe0"), seg=8, bevel=0)
        mb.box((0.1, 4, 6), T(x, 19, -17), m("fabric", "8a52c8" if x < 0 else "2fb3a8"), bevel=0.0)


# ---------------------------------------------------------------------------
# "Zu verkaufen"-Schild (6 breit, 8 hoch, Tafel bei y 5.6)
# ---------------------------------------------------------------------------
def build_ForSaleSign(mb):
    wood = m("wood", "6e4528")
    for sx in (-1, 1):
        mb.box((0.45, 7.4, 0.45), T(sx * 2.4, 3.7, 0.25), wood, bevel=0.06)
        mb.sphere(0.55, T(sx * 2.4, 7.55, 0.25), m("paint", "f5c63c"), seg=10, rings=6)
    # Rahmen hinter der Tafel (Tafel 6.4 x 3.8 x 0.3 bei y 5.6)
    mb.box((7.0, 4.4, 0.25), T(0, 5.6, 0.3), m("paint", "3f9b46"), bevel=0.08)
    # kleines Hängeschild darunter
    mb.box((3.2, 1.0, 0.2), T(0, 2.6, 0.25), m("paint", "d8343a"), bevel=0.05)
    for sx in (-1, 1):
        mb.rod((sx * 1.2, 3.1, 0.25), (sx * 1.2, 3.6, 0.25), 0.06, m("metal", "4d535b"))
    mb.blob(1.4, T(-2.2, 0.5, 0.2), m("leaves", "3f9b46"), subdiv=1, noise=0.2, seed=3, squash=0.7)
    mb.blob(1.2, T(2.3, 0.45, 0.1), m("leaves", "3f9b46"), subdiv=1, noise=0.2, seed=4, squash=0.7)


# ---------------------------------------------------------------------------
# Weltkarten-Tafel (24 breit, 14 hoch, Karte vorne -Z)
# ---------------------------------------------------------------------------
def build_MapBoard(mb):
    wood = m("wood", "6e4528")
    for sx in (-1, 1):
        mb.box((0.9, 14.4, 0.9), T(sx * 11.6, 7.2, 0.3), wood, bevel=0.1)
        mb.box((1.6, 0.6, 1.6), T(sx * 11.6, 0.3, 0.3), m("stone", "a39a8c"), bevel=0.1)
    # Rahmen hinter der Karte (Karte 22 x 11 bei y 7.8, z -0.1)
    mb.box((23.0, 12.0, 0.3), T(0, 7.8, 0.25), m("paint", "2f7fd8"), bevel=0.1)
    mb.box((23.4, 0.5, 0.6), T(0, 13.55, 0.1), m("paint", "f5c63c"), bevel=0.08)
    mb.box((23.4, 0.5, 0.6), T(0, 2.05, 0.1), m("paint", "f5c63c"), bevel=0.08)
    # Dach
    for side in (-1, 1):
        mb.box((26, 0.35, 2.0), T(0, 14.6, side * 0.8) @ RX(side * 0.45), m("shingles", "d8343a"), bevel=0.04)
    # Blumen davor
    for k in range(7):
        x = -9 + k * 3
        mb.sphere(1.0, T(x, 0.6, -1.4), m("paint", ["ef7fb4", "f5c63c", "d8343a", "8a52c8"][k % 4]), seg=8, rings=5)
        mb.blob(1.4, T(x + 1.4, 0.5, -1.2), m("leaves", "3f9b46"), subdiv=1, noise=0.2, seed=60 + k, squash=0.7)


WORLD = {
    "MetalFence": (build_MetalFence, {"yaw": 20, "pitch": 14}),
    "MetalFencePost": (build_MetalFencePost, {"yaw": 30, "pitch": 14, "dist": 2.5}),
    "StreetLamp": (build_StreetLamp, {"yaw": 60, "pitch": 10, "dist": 1.6}),
    "TunnelPortal": (build_TunnelPortal, {"yaw": 200, "pitch": 12}),
    "TourBus": (build_TourBus, {"yaw": 215, "pitch": 18}),
    "BusStop": (build_BusStop, {"yaw": 200, "pitch": 14}),
    "VisitorCenter": (build_VisitorCenter, {"yaw": 210, "pitch": 16}),
    "ForSaleSign": (build_ForSaleSign, {"yaw": 200, "pitch": 10}),
    "MapBoard": (build_MapBoard, {"yaw": 205, "pitch": 10}),
}
for _cid in CARS:
    WORLD[_cid] = (car_builder(_cid), {"yaw": 215, "pitch": 18, "cutaway": 3.6})
for _mid in MOUNTAINS:
    WORLD[_mid] = (mountain_builder(_mid), {"yaw": 30, "pitch": 18})
