"""Gemeinsame Bauteile (Farben, Geländer, Lichterketten, Schilder ...) für alle Modelle."""

import math
import random

from lib import ANG, RX, RY, RZ, T, V, look_at

# Farbpalette: kräftig, aber etwas gedeckter/realistischer als der alte Spielzeug-Look
P = {
    "red": "d8343a", "darkred": "9e1f27", "orange": "f08a2c", "yellow": "f5c63c", "gold": "d4a93c",
    "lime": "8fcf4a", "green": "3f9b46", "darkgreen": "2c6b34", "teal": "2fb3a8", "blue": "2f7fd8",
    "navy": "1f3c78", "purple": "8a52c8", "pink": "ef7fb4", "white": "f3f1ea", "cream": "efe3c6",
    "grey": "9aa1a8", "darkgrey": "4d535b", "black": "232428", "brown": "7a4f30", "wood": "b07a4a",
    "darkwood": "6e4528", "lightwood": "cfa070", "steel": "a9b2bb", "chrome": "d6dbe0", "brass": "c99a3a",
    "stone": "c2b9a8", "darkstone": "8f877b", "rock": "7f776d", "lava": "ff5a14", "skin": "f2c9a0",
}

RAINBOW = ["red", "orange", "yellow", "lime", "teal", "blue", "purple", "pink"]


def m(kind, color):
    """Materialschlüssel, z. B. m('planks', 'wood') -> 'planks_b07a4a'."""
    return "%s_%s" % (kind, P.get(color, color))


def bulb_ring(mb, center, radius, y, count, group="Static", d=0.35, colors=("yellow",), m0=None):
    for i in range(count):
        a = 2 * math.pi * i / count
        pos = (center[0] + math.cos(a) * radius, y, center[2] + math.sin(a) * radius)
        mat = m("neon", colors[i % len(colors)])
        mb.sphere(d, T(pos), mat, group, seg=8, rings=5)


def bulbs_line(mb, a, b, count, group="Static", d=0.3, colors=("yellow",)):
    a, b = V(a), V(b)
    for i in range(count):
        t = (i + 0.5) / count
        p = a + (b - a) * t
        mb.sphere(d, T(p), m("neon", colors[i % len(colors)]), group, seg=8, rings=5)


def railing(mb, pts, h=1.1, group="Static", post_every=2.0, color="white", kind="metal", post_d=0.16, rail_d=0.12, closed=False):
    """Geländer mit Pfosten, Handlauf und Mittelstange entlang einer Punktliste."""
    pts = [V(p) for p in pts]
    if closed:
        pts = pts + [pts[0]]
    mat = m(kind, color)
    mb.tube([p + V(0, h, 0) for p in pts], rail_d, mat, group, seg=8)
    mb.tube([p + V(0, h * 0.5, 0) for p in pts], rail_d * 0.7, mat, group, seg=6)
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        L = (b - a).length
        n = max(1, int(L / post_every))
        for k in range(n + (1 if i == len(pts) - 2 and not closed else 0)):
            p = a + (b - a) * (k / n)
            mb.cyl(post_d, h, T(p + V(0, h / 2, 0)), mat, group, seg=8, bevel=0)


def fence_circle(mb, center, radius, y, h=1.0, gap=None, group="Static", color="white", kind="paint", count=36):
    """Runder Zaun; gap = (winkel, breite) für den Eingang."""
    pts = []
    segs = []
    for i in range(count + 1):
        a = 2 * math.pi * i / count
        if gap and abs(((a - gap[0] + math.pi) % (2 * math.pi)) - math.pi) < gap[1] / 2:
            if len(segs) > 0 and segs[-1]:
                pts.append(segs)
            segs = []
            continue
        segs.append(V(center[0] + math.cos(a) * radius, y, center[2] + math.sin(a) * radius))
    if segs:
        pts.append(segs)
    for seg in pts:
        if len(seg) >= 2:
            railing(mb, seg, h=h, group=group, color=color, kind=kind, post_every=1.6)


def entrance_post(mb, x, z, color="yellow", group="Static", roof_color="red"):
    """Einstiegspfosten mit Schild (Text kommt vom Spiel; Schild liegt an derselben Stelle wie im Platzhalter)."""
    wood = m("wood", "darkwood")
    # Pfosten (Platzhalter: 0.6 x 4 x 0.6 bei y=2)
    mb.box((0.55, 4.4, 0.55), T(x, 2.2, z), wood, group, bevel=0.06)
    mb.box((0.9, 0.3, 0.9), T(x, 0.15, z), m("stone", "stone"), group, bevel=0.05)
    # Schild-Tafel (Platzhalter 5.4 x 1.5 x 0.3 bei y=4.6) -> Tafel etwas dünner, Rahmen außen
    mb.box((5.4, 1.5, 0.22), T(x, 4.6, z), m("paint", color), group, bevel=0.03)
    for dy in (-0.82, 0.82):
        mb.box((5.8, 0.16, 0.34), T(x, 4.6 + dy, z), m("paint", "gold"), group, bevel=0.03)
    for dx in (-2.82, 2.82):
        mb.box((0.16, 1.8, 0.34), T(x + dx, 4.6, z), m("paint", "gold"), group, bevel=0.03)
    # kleines Dach über dem Schild
    for side in (-1, 1):
        mb.box((6.2, 0.12, 0.75), T(x, 5.75, z + side * 0.28) @ RX(side * 0.5), m("shingles", roof_color), group, bevel=0.02)
    mb.sphere(0.45, T(x, 6.15, z), m("paint", "gold"), group, seg=10, rings=6)
    # Laternen links/rechts
    for dx in (-3.1, 3.1):
        mb.cyl(0.12, 0.6, T(x + dx, 5.1, z), m("metal", "black"), group, seg=6, bevel=0)
        mb.sphere(0.4, T(x + dx, 4.75, z), m("neon", "ffe7a0"), group, seg=8, rings=5)


def scallops(mb, center, radius, y, count, depth, mat, group="Static", tilt=0.0):
    """Gezackte/gerundete Volants am Dachrand (Halbkreis-Läppchen)."""
    for i in range(count):
        a = 2 * math.pi * (i + 0.5) / count
        w = 2 * math.pi * radius / count
        pos = V(center[0] + math.cos(a) * radius, y, center[2] + math.sin(a) * radius)
        mm = look_at(pos, V(center[0], y, center[2])) @ RX(math.pi / 2 + tilt)
        poly = []
        for k in range(9):
            t = math.pi * k / 8
            poly.append((math.cos(t) * w / 2, math.sin(t) * depth))
        poly.append((-w / 2, -0.05))
        poly.append((w / 2, -0.05))
        poly = [poly[-1]] + poly[:-1]
        # prism liegt in XZ-Ebene; die Läppchen hängen nach unten (-Z in der gedrehten Matrix)
        mb.prism([(px, -pz) for (px, pz) in poly], 0.08, mm, mat, group, bevel=0.0)


def rocks_cluster(mb, center, count, size, seed, mat, group="Static", spread=1.0, y=0.0):
    rnd = random.Random(seed)
    for i in range(count):
        d = size * rnd.uniform(0.6, 1.2)
        p = (center[0] + rnd.uniform(-1, 1) * spread, y + d * 0.25, center[2] + rnd.uniform(-1, 1) * spread)
        mb.blob(d, T(p) @ RY(rnd.uniform(0, 6.28)), mat, group, subdiv=1, noise=0.22, seed=seed * 31 + i, squash=0.6)


def flower(mb, pos, color, group="Static", s=1.0):
    x, y, z = pos
    mb.cyl(0.06 * s, 0.6 * s, T(x, y + 0.3 * s, z), m("paint", "green"), group, seg=5, bevel=0)
    for k in range(5):
        a = 2 * math.pi * k / 5
        mb.sphere(0.2 * s, T(x + math.cos(a) * 0.12 * s, y + 0.62 * s, z + math.sin(a) * 0.12 * s), m("paint", color), group, seg=6, rings=4, squash=0.6)
    mb.sphere(0.12 * s, T(x, y + 0.66 * s, z), m("paint", "yellow"), group, seg=6, rings=4)


def bush(mb, pos, d, seed, group="Static", color="green"):
    rnd = random.Random(seed)
    for k in range(3):
        o = V(rnd.uniform(-0.3, 0.3) * d, rnd.uniform(0, 0.2) * d, rnd.uniform(-0.3, 0.3) * d)
        mb.blob(d * rnd.uniform(0.6, 0.9), T(V(pos) + o + V(0, d * 0.35, 0)), m("leaves", color), group, subdiv=2, noise=0.15, seed=seed * 7 + k, squash=0.8)


def lattice_column(mb, base, top, width, mat, group="Static", step=3.0, d=0.18):
    """Fachwerk-Stütze (4 Eckpfosten + Diagonalen) von base nach top (senkrecht)."""
    bx, by, bz = base
    h = top - by
    hw = width / 2
    corners = [(-hw, -hw), (hw, -hw), (hw, hw), (-hw, hw)]
    for (cx, cz) in corners:
        mb.rod((bx + cx, by, bz + cz), (bx + cx, top, bz + cz), d, mat, group, seg=6)
    n = max(1, int(h / step))
    for k in range(n):
        y0 = by + h * k / n
        y1 = by + h * (k + 1) / n
        for i in range(4):
            a = corners[i]
            b = corners[(i + 1) % 4]
            mb.rod((bx + a[0], y0, bz + a[1]), (bx + b[0], y1, bz + b[1]), d * 0.7, mat, group, seg=5)
            mb.rod((bx + a[0], y1, bz + a[1]), (bx + b[0], y1, bz + b[1]), d * 0.7, mat, group, seg=5)
