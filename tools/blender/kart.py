"""Runde 6: Kartbahn (Special, 16 x 12 Felder = 64 X x 48 Z). Streckenform aus src/shared/KartTrack.lua
(CONTROL, geschlossene Catmull-Rom-Schleife). Gruppen: Static, Barriers, Asphalt (nur Optik über den
Kollisionsteilen des Spiels), Kart1..Kart6 (an Chassis geschweißt). Lack = Material "skin" (-> Teil "Paint"),
Reifen "tire", Felgen "rim" -> im Spiel umfärbbar (Skins, Reifenwahl)."""

import math
import os
import re

from common import RAINBOW, entrance_post, m
from lib import RX, RY, RZ, T, V, look_at

HERE = os.path.dirname(os.path.abspath(__file__))
TRACK_LUA = os.path.join(HERE, "..", "..", "src", "shared", "KartTrack.lua")
KART_COLORS = ["e53935", "1e88e5", "fdd835", "43a047", "8e24aa", "fb8c00"]


# ---------------------------------------------------------------------------
# Kart (Ursprung Boden-Mitte, Front -Z, 3.2 breit, 5.0 lang, Sitzfläche y 1.0)
# ---------------------------------------------------------------------------
def kart_wheel(mb, cf, d, w, g, side):
    mb.cyl(d, w, cf @ RZ(math.pi / 2), m("tire", "1d1e21"), g, seg=18, bevel=0.12)
    mb.cyl(d * 0.62, w + 0.04, cf @ RZ(math.pi / 2), m("rim", "c9ccd2"), g, seg=16, bevel=0.03)
    mb.cyl(d * 0.2, w + 0.1, cf @ RZ(math.pi / 2), m("metal", "34373d"), g, seg=8, bevel=0.02)
    for k in range(5):
        a = 2 * math.pi * k / 5
        mb.box((0.06, d * 0.22, 0.1), cf @ T(side * (w / 2 + 0.03), 0, 0) @ RX(a) @ T(0, d * 0.14, 0), m("rim", "c9ccd2"), g, bevel=0.01)


def kart(mb, cf, g, color, number):
    paint = m("skin", color)
    dark = m("metal", "2b2e34")
    chrome = m("metal", "c9ccd2")
    # Rahmen aus Rohren
    for x in (-0.7, 0.7):
        mb.rod(cf @ V(x, 0.35, -2.0), cf @ V(x, 0.35, 2.0), 0.14, dark, g, seg=8)
    for z in (-1.6, -0.4, 0.9, 1.9):
        mb.rod(cf @ V(-0.75, 0.35, z), cf @ V(0.75, 0.35, z), 0.12, dark, g, seg=8)
    mb.box((1.5, 0.06, 3.4), cf @ T(0, 0.38, 0.1), m("metal", "5a5f66"), g, bevel=0.02)
    # Achsen
    mb.rod(cf @ V(-1.35, 0.6, 1.6), cf @ V(1.35, 0.6, 1.6), 0.16, chrome, g, seg=8)
    mb.rod(cf @ V(-1.25, 0.52, -1.6), cf @ V(1.25, 0.52, -1.6), 0.12, chrome, g, seg=8)
    # Frontspoiler / Nase, Seitenkästen, Heckstoßfänger (Lack)
    mb.box((2.3, 0.35, 0.5), cf @ T(0, 0.45, -2.3), paint, g, bevel=0.15)
    mb.box((1.3, 0.55, 1.0), cf @ T(0, 0.65, -1.85) @ RX(0.25), paint, g, bevel=0.2)
    for sx in (-1, 1):
        mb.box((0.55, 0.45, 1.7), cf @ T(sx * 1.05, 0.55, 0.0), paint, g, bevel=0.18)
        mb.box((0.06, 0.2, 1.4), cf @ T(sx * 1.34, 0.62, 0.0), m("paint", "ffffff"), g, bevel=0.02)
    mb.box((2.6, 0.35, 0.35), cf @ T(0, 0.5, 2.35), paint, g, bevel=0.14)
    # Startnummer-Schild vorne
    mb.box((0.8, 0.6, 0.06), cf @ T(0, 1.0, -1.45) @ RX(-0.35), m("paint", "ffffff"), g, bevel=0.03)
    _digits(mb, cf @ T(0, 1.0, -1.49) @ RX(-0.35), str(number), g)
    # Sitzschale (Sitzfläche y 1.0), Lenkrad, Pedale
    mb.box((1.1, 0.2, 1.0), cf @ T(0, 0.9, 0.5), m("rubber", "1b1d21"), g, bevel=0.08)
    mb.box((1.1, 1.2, 0.2), cf @ T(0, 1.5, 1.05) @ RX(-0.25), m("rubber", "1b1d21"), g, bevel=0.08)
    for sx in (-1, 1):
        mb.box((0.15, 0.7, 1.0), cf @ T(sx * 0.6, 1.15, 0.6), m("rubber", "1b1d21"), g, bevel=0.05)
    mb.rod(cf @ V(0, 0.45, -1.3), cf @ V(0, 1.35, -0.65), 0.1, dark, g, seg=6)
    mb.torus(0.32, 0.05, cf @ T(0, 1.4, -0.6) @ RX(math.pi / 2 - 0.5), m("rubber", "1b1d21"), g, seg=16, segr=5)
    mb.box((0.25, 0.12, 0.06), cf @ T(0, 1.4, -0.6) @ RX(math.pi / 2 - 0.5) @ RX(-math.pi / 2), m("neon", "5fb8ff"), g, bevel=0.01)
    # Motor rechts hinten mit Auspuff
    mb.box((0.6, 0.6, 0.7), cf @ T(0.85, 0.85, 1.55), m("metal", "8a8f96"), g, bevel=0.08)
    for k in range(4):
        mb.box((0.65, 0.05, 0.72), cf @ T(0.85, 1.0 + k * 0.1, 1.55), m("metal", "6b7077"), g, bevel=0.0)
    mb.tube([cf @ V(0.85, 0.8, 1.9), cf @ V(0.6, 0.7, 2.2), cf @ V(0.3, 0.7, 2.45)], 0.08, chrome, g, seg=6)
    mb.box((0.5, 0.4, 0.4), cf @ T(-0.75, 0.8, 1.6), m("rubber", "2b2e34"), g, bevel=0.08)  # Tank
    # Räder (statisch im Kart, Reifen/Felgen umfärbbar)
    for sx in (-1, 1):
        kart_wheel(mb, cf @ T(sx * 1.3, 0.55, -1.6), 1.1, 0.55, g, sx)
        kart_wheel(mb, cf @ T(sx * 1.35, 0.62, 1.6), 1.24, 0.8, g, sx)


SEG7 = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd", "6": "afgedc"}


def _digits(mb, cf, text, g):
    """Siebensegment-Zahl auf dem Startnummer-Schild."""
    segs = {"a": (0, 0.18, 0.2, 0.05), "g": (0, 0, 0.2, 0.05), "d": (0, -0.18, 0.2, 0.05),
            "f": (-0.1, 0.09, 0.05, 0.2), "b": (0.1, 0.09, 0.05, 0.2), "e": (-0.1, -0.09, 0.05, 0.2), "c": (0.1, -0.09, 0.05, 0.2)}
    for ch in text:
        for sname in SEG7.get(ch, ""):
            x, y, sw, sh = segs[sname]
            mb.box((sw, sh, 0.03), cf @ T(x, y, -0.01), m("paint", "1b1d21"), g, bevel=0.0)


# ---------------------------------------------------------------------------
# Streckenform aus KartTrack.lua lesen und wie dort abtasten
# ---------------------------------------------------------------------------
FALLBACK_CONTROL = [(-24, -17), (0, -17), (24, -17), (27, -10), (26, 4), (18, 12), (6, 10), (-4, 16), (-20, 16), (-27, 8), (-27, -10)]


def read_track():
    """-> (control [(x, z)], width, grid [(x, z, yaw)] oder None)"""
    control, width, grid = None, 10.0, None
    if os.path.exists(TRACK_LUA):
        src = open(TRACK_LUA, encoding="utf-8").read()
        mc = re.search(r"CONTROL\s*=\s*\{(.*?)\n\}", src, re.S)
        if mc:
            body = mc.group(1)
            vs = re.findall(r"Vector3\.new\(\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*\)", body)
            if vs:
                control = [(float(a), float(c)) for a, _, c in vs]
            else:
                ps = re.findall(r"\{\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*\}", body)
                control = [(float(a), float(b)) for a, b in ps] or None
        mw = re.search(r"\bWidth\s*=\s*([\d.]+)", src)
        if mw:
            width = float(mw.group(1))
    return control or FALLBACK_CONTROL, width, grid


def catmull_closed(ctrl, sub=12):
    n = len(ctrl)
    pts = []
    for i in range(n):
        p0, p1, p2, p3 = ctrl[(i - 1) % n], ctrl[i], ctrl[(i + 1) % n], ctrl[(i + 2) % n]
        for k in range(sub):
            t = k / sub
            t2, t3 = t * t, t * t * t
            x = 0.5 * (2 * p1[0] + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            z = 0.5 * (2 * p1[1] + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            pts.append((x, z))
    return pts


def offset_curve(pts, d):
    """Parallelkurve (d > 0 = links in Fahrtrichtung, also Richtung -tangent x up)."""
    n = len(pts)
    out = []
    for i in range(n):
        a, b = pts[(i - 1) % n], pts[(i + 1) % n]
        tx, tz = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(tx, tz) or 1
        nx, nz = -tz / ln, tx / ln
        out.append((pts[i][0] + nx * d, pts[i][1] + nz * d))
    return out


def ribbon(mb, left, right, y, mat, group, thick=0.15):
    """Fläche zwischen zwei geschlossenen Kurven (Asphalt, Randstreifen)."""
    import bmesh
    bm = bmesh.new()
    n = len(left)
    top_l = [bm.verts.new((p[0], y, p[1])) for p in left]
    top_r = [bm.verts.new((p[0], y, p[1])) for p in right]
    bot_l = [bm.verts.new((p[0], y - thick, p[1])) for p in left]
    bot_r = [bm.verts.new((p[0], y - thick, p[1])) for p in right]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([top_l[i], top_r[i], top_r[j], top_l[j]])
        bm.faces.new([bot_l[j], bot_r[j], bot_r[i], bot_l[i]])
        bm.faces.new([top_l[j], bot_l[j], bot_l[i], top_l[i]])
        bm.faces.new([top_r[i], bot_r[i], bot_r[j], top_r[j]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mb.add(bm, T(0, 0, 0), mat, group, uv="top")


def curvature(pts, i):
    n = len(pts)
    a, b, c = pts[(i - 2) % n], pts[i], pts[(i + 2) % n]
    v1 = (b[0] - a[0], b[1] - a[1])
    v2 = (c[0] - b[0], c[1] - b[1])
    ang = math.atan2(v1[0] * v2[1] - v1[1] * v2[0], v1[0] * v2[0] + v1[1] * v2[1])
    return abs(ang)


def default_grid():
    g = []
    for i in range(6):
        row, col = i // 2, i % 2
        g.append((-4.0 - row * 5.5 - col * 2.0, -17 + (-2.4 if col == 0 else 2.4)))
    return g


def build_KartTrack(mb):
    S = "Static"
    ctrl, W, grid = read_track()
    pts = catmull_closed(ctrl, 14)
    hw = W / 2
    # Untergrund: Rasen mit Kiesbett-Rand
    mb.box((64, 0.2, 48), T(0, 0.1, 0), m("grass", "5fae4a"), S, bevel=0.05)
    # Asphalt (Optik über den Kollisionsteilen des Spiels) + Randsteine rot/weiß in Kurven
    A = "Asphalt"
    ribbon(mb, offset_curve(pts, hw), offset_curve(pts, -hw), 0.32, m("concrete", "4a4d52"), A, thick=0.12)
    for side in (1, -1):
        edge = offset_curve(pts, side * (hw - 0.15))
        ribbon(mb, offset_curve(pts, side * (hw - 0.05)), offset_curve(pts, side * (hw - 0.25)), 0.335, m("paint", "f3f1ea"), A, thick=0.02)
        n = len(pts)
        for i in range(n):
            if curvature(pts, i) > 0.12:
                a = offset_curve(pts, side * (hw + 0.45))[i]
                b = offset_curve(pts, side * (hw + 0.45))[(i + 1) % n]
                mb.beam(V(a[0], 0.32, a[1]), V(b[0], 0.32, b[1]), 0.9, 0.18, m("paint", "e53935" if i % 2 else "f3f1ea"), A)
    # Start/Ziel: Schachbrett quer über die Strecke bei x 0
    for i in range(int(W / 0.8)):
        for j in range(2):
            z = -17 - hw + 0.4 + i * 0.8
            mb.box((0.8, 0.02, 0.8), T(-0.4 + j * 0.8, 0.345, z), m("paint", "1b1d21" if (i + j) % 2 else "f3f1ea"), A, bevel=0.0)
    # Startplätze (weiße Winkel)
    for (gx, gz) in (grid or default_grid()):
        mb.box((0.12, 0.02, 2.2), T(gx + 1.2, 0.345, gz), m("paint", "f3f1ea"), A, bevel=0.0)
        mb.box((1.0, 0.02, 0.12), T(gx + 0.7, 0.345, gz - 1.05), m("paint", "f3f1ea"), A, bevel=0.0)
    # Banden: rot-weiße Kunststoffblöcke außen + innen (1.2 hoch), Reifenstapel in engen Kurven
    B = "Barriers"
    for side in (1, -1):
        line = offset_curve(pts, side * (hw + 1.2))
        n = len(line)
        for i in range(n):
            a, b = line[i], line[(i + 1) % n]
            col = "e53935" if (i // 2) % 2 else "f3f1ea"
            mb.beam(V(a[0], 0.85, a[1]), V(b[0], 0.85, b[1]), 0.6, 1.1, m("paint", col), B)
            if i % 3 == 0:
                mb.cyl(0.18, 1.15, T(a[0], 0.85, a[1]), m("metal", "c9ccd2"), B, seg=8)
        for i in range(0, n, 4):
            if curvature(pts, i) > 0.2 and side == 1:
                p = offset_curve(pts, side * (hw + 2.3))[i]
                for k in range(3):
                    mb.torus(0.42, 0.22, T(p[0], 0.45 + k * 0.42, p[1]), m("rubber", "1d1e21"), B, seg=14, segr=6)
    # Startbrücke über der Strecke bei x 0, z -17: Lichter, Schachbrett-Banner
    gz0, gz1 = -17 - hw - 2.2, -17 + hw + 2.2
    for z in (gz0, gz1):
        mb.box((0.8, 8.0, 0.8), T(0, 4.3, z), m("metal", "34373d"), S, bevel=0.08)
        mb.box((1.6, 0.4, 1.6), T(0, 0.4, z), m("concrete", "9aa1a8"), S, bevel=0.06)
    mb.box((1.2, 1.6, gz1 - gz0 + 0.8), T(0, 8.0, -17), m("metal", "34373d"), S, bevel=0.1)
    for i in range(14):
        for j in range(2):
            z = gz0 + 0.5 + i * (gz1 - gz0 - 1.0) / 13
            mb.box((0.05, 0.7, (gz1 - gz0) / 14), T(-0.62, 7.6 + j * 0.75 - 0.35, z), m("paint", "1b1d21" if (i + j) % 2 else "f3f1ea"), S, bevel=0.0)
    for k in range(5):
        z = -17 - 2.4 + k * 1.2
        mb.box((0.3, 0.9, 0.9), T(-0.75, 9.25, z), m("metal", "1b1d21"), S, bevel=0.08)
        mb.sphere(0.6, T(-0.92, 9.25, z), m("neon", "ff3b30"), S, seg=10, rings=6)
    # Tribüne x 4..20, z -10..-3, Blick -Z: 3 Stufen, Dach, Geländer (Sitze kommen vom Spiel)
    concrete = m("concrete", "c9c4ba")
    for r in range(3):
        z = -9.2 + r * 2.2
        y = 0.6 + r * 0.9
        mb.box((16, y, 2.2), T(12, y / 2, z), concrete, S, bevel=0.05)
        mb.box((16, 0.12, 0.3), T(12, y + 0.06, z - 1.0), m("paint", "f5c63c"), S, bevel=0.02)
        for k in range(6):
            x = 5.5 + k * 2.6
            mb.box((1.6, 0.25, 1.1), T(x, y + 0.25, z + 0.1), m("paint", RAINBOW[(k + r) % 8]), S, bevel=0.08)
            mb.box((1.6, 1.0, 0.18), T(x, y + 0.8, z + 0.65) @ RX(-0.12), m("paint", RAINBOW[(k + r) % 8]), S, bevel=0.06)
    for x in (4.3, 19.7):
        mb.box((0.4, 7.5, 0.4), T(x, 3.75, -3.3), m("metal", "34373d"), S, bevel=0.05)
        mb.box((0.25, 5.5, 0.25), T(x, 2.75, -10.2), m("metal", "34373d"), S, bevel=0.04)
    mb.box((16.6, 0.3, 8.4), T(12, 6.6, -6.8) @ RX(-0.12), m("paint", "1e88e5"), S, bevel=0.1)
    for k in range(8):
        mb.box((2.0, 0.05, 8.5), T(4.95 + k * 2.0, 6.78, -6.8) @ RX(-0.12), m("paint", "f3f1ea" if k % 2 else "1e88e5"), S, bevel=0.0)
    mb.tube([V(4.2, 1.6, -10.4), V(19.8, 1.6, -10.4)], 0.08, m("metal", "c9ccd2"), S, seg=6)
    # Boxengasse mit 3 Garagen x -20..-4, z -10..-5; Mitte = Tuning-Werkstatt (Prompt-Teil TuningShop bei -12, -8)
    for k, (x, label_col) in enumerate(((-17.4, "e53935"), (-12, "fdd835"), (-6.6, "1e88e5"))):
        wall = m("paint", "eef0f3")
        mb.box((5.2, 0.2, 5.0), T(x, 0.3, -7.5), m("concrete", "8a8f96"), S, bevel=0.02)
        mb.box((5.2, 4.2, 0.3), T(x, 2.3, -5.15), wall, S, bevel=0.04)
        for sx in (-1, 1):
            mb.box((0.3, 4.2, 5.0), T(x + sx * 2.45, 2.3, -7.5), wall, S, bevel=0.04)
        mb.box((5.6, 0.35, 5.4), T(x, 4.55, -7.5), m("paint", "34373d"), S, bevel=0.06)
        mb.box((5.0, 0.9, 0.15), T(x, 3.9, -10.05), m("paint", label_col), S, bevel=0.04)
        # Rolltor oben eingerollt
        mb.cyl(0.5, 4.6, T(x, 3.3, -9.9) @ RZ(math.pi / 2), m("metal", "9aa1a8"), S, seg=12)
        # Werkzeugwand und Reifenstapel
        mb.box((3.6, 2.0, 0.12), T(x, 2.0, -5.4), m("planks", "b07a4a"), S, bevel=0.02)
        for t in range(5):
            mb.box((0.12, 0.5, 0.06), T(x - 1.4 + t * 0.7, 2.2, -5.5), m("metal", "c9ccd2"), S, bevel=0.01)
        for t in range(3):
            mb.torus(0.4, 0.2, T(x + 1.7, 0.6 + t * 0.4, -6.2), m("rubber", "1d1e21"), S, seg=14, segr=6)
        if k == 1:
            # Tuning: Hebebühne, Motor auf Ständer, Leuchtschrift
            mb.box((2.2, 0.2, 3.0), T(x - 0.6, 0.9, -7.8), m("metal", "f5c63c"), S, bevel=0.04)
            for sx in (-1, 1):
                mb.box((0.25, 0.6, 0.25), T(x - 0.6 + sx * 0.9, 0.6, -7.8), m("metal", "34373d"), S, bevel=0.03)
            mb.box((0.7, 0.7, 0.8), T(x + 1.5, 1.3, -8.4), m("metal", "8a8f96"), S, bevel=0.08)
            mb.rod(V(x + 1.5, 0.4, -8.4), V(x + 1.5, 0.95, -8.4), 0.12, m("metal", "34373d"), S)
            mb.box((3.4, 0.6, 0.12), T(x, 5.1, -10.0), m("neon", "ff4fc8"), S, bevel=0.04)
    # Bestzeiten-Tafel (Teil 10 x 5 bei 12, 5, 2 vom Spiel) – Rahmen und Pfosten, Vorderseite frei
    frame = m("metal", "34373d")
    for x in (6.6, 17.4):
        mb.box((0.5, 8.0, 0.5), T(x, 4.0, 2.4), frame, S, bevel=0.06)
    mb.box((11.2, 0.4, 0.4), T(12, 7.7, 2.3), frame, S, bevel=0.06)
    mb.box((11.2, 0.4, 0.4), T(12, 2.3, 2.3), frame, S, bevel=0.06)
    mb.box((10.8, 5.4, 0.15), T(12, 5.0, 2.45), m("paint", "1b1d21"), S, bevel=0.02)
    for i in range(14):
        mb.box((0.8, 0.5, 0.06), T(6.8 + i * 0.8, 8.15, 2.3), m("paint", "1b1d21" if i % 2 else "f3f1ea"), S, bevel=0.0)
    mb.sphere(0.4, T(6.6, 8.3, 2.4), m("neon", "fdd835"), S, seg=8, rings=5)
    mb.sphere(0.4, T(17.4, 8.3, 2.4), m("neon", "fdd835"), S, seg=8, rings=5)
    # Fahnen im Innenfeld
    for k, (x, z) in enumerate(((-2, 4), (2, 4), (-6, 4))):
        mb.cyl(0.12, 6.0, T(x, 3.0, z), m("metal", "c9ccd2"), S, seg=6)
        for i in range(3):
            for j in range(2):
                mb.box((0.5, 0.5, 0.04), T(x + 0.3 + i * 0.5, 5.6 - j * 0.5, z), m("paint", "1b1d21" if (i + j + k) % 2 else "f3f1ea"), S, bevel=0.0)
    entrance_post(mb, 29, 21, "red")
    # 6 Karts in Startaufstellung (Blick +X)
    for i, (gx, gz) in enumerate(grid or default_grid()):
        cf = look_at(V(gx, 0.3, gz), V(gx + 1, 0.3, gz))
        kart(mb, cf, "Kart%d" % (i + 1), KART_COLORS[i], i + 1)


KART = {
    "KartTrack": (build_KartTrack, {"yaw": 215, "pitch": 34}),
}
