#!/usr/bin/env python3
"""
Erzeugt die Parkwelt (Grundstücke, Straßen, Parkplätze, Wald, Berge, Tour-Route) als Daten
und prüft sie auf Überschneidungen. Einzige Quelle für die Weltgeometrie.

Aufruf:  python3 tools/world/build_layout.py
Ausgabe: src/shared/WorldLayout.lua  (wird vom Spiel gelesen)
         tools/world/out/map.png     (Übersichtskarte zur Kontrolle)

Koordinaten wie in Roblox: x = Osten, z = Süden, Einheit Studs. 1 Baufeld = 4 Studs.
Drehung q (Vierteldrehungen): Vorderseite (Eingang) zeigt bei q=0 nach +Z (Süden), 1 = +X (Osten),
2 = -Z (Norden), 3 = -X (Westen). Entspricht CFrame.Angles(0, q * pi/2, 0).
"""

import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT_LUA = os.path.join(ROOT, "src", "shared", "WorldLayout.lua")
OUT_PNG = os.path.join(HERE, "out", "map.png")

CELL = 4
ROAD_W = 40          # Straße gesamt (Fahrbahn 28 + 2 x Gehweg 6)
ASPHALT_W = 28
RING = 600           # Mittellinie der Ringstraße
RING_R = 60          # Kurvenradius (Mittellinie)
PLAZA = 140          # halbe Kantenlänge des zentralen Platzes
OUTER_END = 860      # Straßen enden an den Tunneln
WALL = 840           # unsichtbare Weltgrenze
LANE = 7             # Abstand Fahrspur-Mitte zur Straßenmitte

# ---------------------------------------------------------------------------
# Grundstücksformen (in Baufeldern). Vorderseite = z = d (Straße), Eingang mittig im Kern.
# Kern = das 40x40-Standardgrundstück; größere Formen enthalten den Kern an Position core.
# ---------------------------------------------------------------------------


def arc(cx, cz, r, a0, a1, steps=8):
    pts = []
    for i in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * i / steps)
        pts.append((cx + math.cos(a) * r, cz + math.sin(a) * r))
    return pts


def rounded(points):
    out = []
    for p in points:
        if isinstance(p, list):
            out.extend(p)
        else:
            out.append(p)
    # doppelte Punkte entfernen
    clean = []
    for p in out:
        p = (round(p[0], 4), round(p[1], 4))
        if not clean or (abs(clean[-1][0] - p[0]) > 1e-6 or abs(clean[-1][1] - p[1]) > 1e-6):
            clean.append(p)
    if clean[0] == clean[-1]:
        clean.pop()
    return clean


# Rundungen je Form (Mittelpunkt, Radius) für den Boden (Zylinder)
SHAPE_ARCS = {"S": [], "L": [(50, 10, 10), (14, 14, 14)], "XL": [(64, 16, 16), (16, 16, 16)]}

SHAPES = {
    "S": {
        "w": 40, "d": 40, "core": (0, 0),
        "outline": [(0, 0), (40, 0), (40, 40), (0, 40)],
    },
    # Groß: L-Form, vorne links ausgespart (dort biegt die Ringstraße um die Ecke), hinten runde Ecken
    "L": {
        "w": 60, "d": 50, "core": (20, 10),
        "outline": rounded([
            (20, 50), (60, 50),
            arc(50, 10, 10, 0, -90),
            arc(14, 14, 14, -90, -180),
            (0, 40), (20, 40),
        ]),
    },
    # Riesig: große L-Form mit zwei weiten Rundungen hinten
    "XL": {
        "w": 80, "d": 70, "core": (20, 30),
        "outline": rounded([
            (20, 70), (80, 70),
            arc(64, 16, 16, 0, -90),
            arc(16, 16, 16, -90, -180),
            (0, 60), (20, 60),
        ]),
    },
}
TIER_ORDER = ["S", "L", "XL"]
ENTRANCE_CORE = (18, 38, 4, 2)  # wie Config.ENTRANCE


def point_in_poly(x, z, poly):
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, zi = poly[i]
        xj, zj = poly[j]
        if (zi > z) != (zj > z):
            xc = xi + (z - zi) * (xj - xi) / (zj - zi)
            if x < xc:
                inside = not inside
        j = i
    return inside


def shape_mask(tier):
    s = SHAPES[tier]
    poly = s["outline"]
    cells = set()
    e = 0.02
    for x in range(s["w"]):
        for z in range(s["d"]):
            corners = [(x + e, z + e), (x + 1 - e, z + e), (x + e, z + 1 - e), (x + 1 - e, z + 1 - e)]
            if all(point_in_poly(cx, cz, poly) for cx, cz in corners):
                cells.add((x, z))
    return cells


MASKS = {t: shape_mask(t) for t in SHAPES}


def check_shapes():
    # Kern vollständig enthalten, Formen ineinander verschachtelt (S in L in XL bei Kern-Ausrichtung)
    for t, s in SHAPES.items():
        cx, cz = s["core"]
        for x in range(40):
            for z in range(40):
                assert (x + cx, z + cz) in MASKS[t], "Kern nicht in %s: %d,%d" % (t, x, z)
        assert cz + 40 == s["d"], "Kern muss vorne an der Straße liegen: " + t
    for small, big in (("S", "L"), ("L", "XL"), ("S", "XL")):
        sx, sz = SHAPES[small]["core"]
        bx, bz = SHAPES[big]["core"]
        for (x, z) in MASKS[small]:
            assert (x - sx + bx, z - sz + bz) in MASKS[big], "%s passt nicht in %s" % (small, big)
    for t in SHAPES:
        print("Form %-2s  %2dx%2d Felder, nutzbar %4d (%.2fx Standard)" % (
            t, SHAPES[t]["w"], SHAPES[t]["d"], len(MASKS[t]), len(MASKS[t]) / 1600.0))


# ---------------------------------------------------------------------------
# Welt-Layout
# ---------------------------------------------------------------------------


def rot_q(q, x, z):
    """Lokal (x, z) -> Welt bei Drehung q (wie CFrame.Angles(0, q*pi/2, 0))."""
    a = q * math.pi / 2
    c, s = round(math.cos(a)), round(math.sin(a))
    return x * c + z * s, -x * s + z * c


def rot_world(k, x, z):
    """Ganze Welt um k x 90 Grad drehen (NO -> SO -> SW -> NW)."""
    for _ in range(k):
        x, z = -z, x
    return x, z


def rot_rect(k, r):
    x1, z1, x2, z2 = r
    a = rot_world(k, x1, z1)
    b = rot_world(k, x2, z2)
    return (min(a[0], b[0]), min(a[1], b[1]), max(a[0], b[0]), max(a[1], b[1]))


# Nordost-Viertel; die anderen drei entstehen durch Drehung.
NE_PLOTS = [
    # (Form, Mittelpunkt x, z, q)
    ("BIG", None, None, 2),
    ("S", 100, -500, 2),
    ("S", 500, -180, 1),
]
BIG = {"XL": (420, -440), "L": (460, -480)}
QUADRANT_BIG = ["XL", "L", "XL", "L"]  # NO, SO, SW, NW

NE_LOTS = [
    # Parkplatz: Rechteck, Zufahrt-Seite, Belegung
    {"rect": (180, -580, 260, -420), "access": "N", "fill": 0.45},
    {"rect": (24, -380, 140, -184), "access": "W", "fill": 0.3},
]
NE_LAKE = (300, -170, 58)


def plot_world(tier, cx, cz, q):
    s = SHAPES[tier]
    w, d = s["w"] * CELL, s["d"] * CELL
    return {"tier": tier, "cx": cx, "cz": cz, "q": q, "W": w, "D": d}


def plot_local_to_world(p, lx, lz):
    """lx/lz in Studs ab der Rasterecke (Feld 0,0)."""
    ox, oz = rot_q(p["q"], lx - p["W"] / 2, lz - p["D"] / 2)
    return p["cx"] + ox, p["cz"] + oz


def plot_bbox(p):
    pts = [plot_local_to_world(p, a, b) for a in (0, p["W"]) for b in (0, p["D"])]
    xs = [a for a, _ in pts]
    zs = [b for _, b in pts]
    return (min(xs), min(zs), max(xs), max(zs))


def plot_gate(p):
    s = SHAPES[p["tier"]]
    ex, ez, ew, ed = ENTRANCE_CORE
    gx = (s["core"][0] + ex + ew / 2) * CELL
    gz = s["d"] * CELL
    return plot_local_to_world(p, gx, gz)


def build_layout():
    plots = []
    lots = []
    lakes = []
    for k in range(4):
        big = QUADRANT_BIG[k]
        for (tier, x, z, q) in NE_PLOTS:
            if tier == "BIG":
                tier = big
                x, z = BIG[big]
            wx, wz = rot_world(k, x, z)
            plots.append(plot_world(tier, wx, wz, (q - k) % 4))
        for lot in NE_LOTS:
            rr = rot_rect(k, lot["rect"])
            dirs = "NESW"
            access = dirs[(dirs.index(lot["access"]) + k) % 4]
            lots.append({"rect": rr, "access": access, "fill": lot["fill"], "quadrant": k})
        lx, lz = rot_world(k, NE_LAKE[0], NE_LAKE[1])
        lakes.append((lx, lz, NE_LAKE[2]))
    # Reihenfolge: Riesig/Groß zuerst? Nein: im Uhrzeigersinn ab Norden, wie die Tour fährt
    def tour_angle(p):
        gx, gz = plot_gate(p)
        # Winkel im Uhrzeigersinn ab Norden
        return (math.atan2(gx, -gz) + 2 * math.pi) % (2 * math.pi)
    plots.sort(key=tour_angle)
    for i, p in enumerate(plots):
        p["index"] = i + 1
    return plots, lots, lakes


# ---------------------------------------------------------------------------
# Straßen
# ---------------------------------------------------------------------------


def build_roads():
    straights = []  # (x1, z1, x2, z2) Mittellinie, achsparallel
    junctions = []  # Mittelpunkte der Kreuzungs-Quadrate
    arcs = []       # (cx, cz, r, a0, a1) Mittellinie, Grad
    h = ROAD_W / 2
    a = RING - RING_R
    for k in range(4):
        # Ring-Nordseite (wird gedreht): von der Ecke bis zur Kreuzung, Kreuzung, weiter
        for (x1, x2) in ((-a, -h), (h, a)):
            p1 = rot_world(k, x1, -RING)
            p2 = rot_world(k, x2, -RING)
            straights.append((p1[0], p1[1], p2[0], p2[1], "ring"))
        jx, jz = rot_world(k, 0, -RING)
        junctions.append((jx, jz))
        # Ecke Nordost
        cx, cz = rot_world(k, a, -a)
        base = -90 + 90 * k
        arcs.append((cx, cz, RING_R, base, base + 90))
        # Zubringer vom Platz zum Ring und hinaus zum Tunnel
        p1 = rot_world(k, 0, -PLAZA)
        p2 = rot_world(k, 0, -RING + h)
        straights.append((p1[0], p1[1], p2[0], p2[1], "radial"))
        p1 = rot_world(k, 0, -RING - h)
        p2 = rot_world(k, 0, -OUTER_END)
        straights.append((p1[0], p1[1], p2[0], p2[1], "outer"))
    return straights, junctions, arcs


def road_rects(straights, junctions, arcs):
    """Fahrbahn-Rechtecke zur Kollisionsprüfung (inkl. Gehweg)."""
    rects = []
    h = ROAD_W / 2
    for (x1, z1, x2, z2, _) in straights:
        rects.append((min(x1, x2) - (h if x1 == x2 else 0), min(z1, z2) - (h if z1 == z2 else 0),
                      max(x1, x2) + (h if x1 == x2 else 0), max(z1, z2) + (h if z1 == z2 else 0)))
    for (x, z) in junctions:
        rects.append((x - h, z - h, x + h, z + h))
    return rects


# ---------------------------------------------------------------------------
# Raster zur Kollisionsprüfung (2 Studs)
# ---------------------------------------------------------------------------
RES = 2
EXT = 1400


class Grid:
    def __init__(self):
        self.n = EXT * 2 // RES
        self.cells = {}

    def idx(self, x, z):
        return int(math.floor((x + EXT) / RES)), int(math.floor((z + EXT) / RES))

    def mark_rect(self, r, tag, check=True, shrink=0.01):
        x1, z1, x2, z2 = r
        i1, j1 = self.idx(x1 + shrink, z1 + shrink)
        i2, j2 = self.idx(x2 - shrink, z2 - shrink)
        clashes = set()
        for i in range(i1, i2 + 1):
            for j in range(j1, j2 + 1):
                old = self.cells.get((i, j))
                if old and old != tag and check:
                    clashes.add(old)
                self.cells[(i, j)] = tag
        return clashes

    def mark_points(self, pts, tag, check=True):
        clashes = set()
        for (x, z) in pts:
            key = self.idx(x, z)
            old = self.cells.get(key)
            if old and old != tag and check:
                clashes.add(old)
            self.cells[key] = tag
        return clashes

    def free_rect(self, r):
        x1, z1, x2, z2 = r
        i1, j1 = self.idx(x1, z1)
        i2, j2 = self.idx(x2, z2)
        for i in range(i1, i2 + 1):
            for j in range(j1, j2 + 1):
                if (i, j) in self.cells:
                    return False
        return True


def plot_cells_world(p):
    """Mittelpunkte aller Rasterpunkte (2 Studs) innerhalb der Grundstücksform + Zaun."""
    s = SHAPES[p["tier"]]
    poly = [(x * CELL, z * CELL) for x, z in s["outline"]]
    pts = []
    for lx in range(0, p["W"], RES):
        for lz in range(0, p["D"], RES):
            if point_in_poly(lx + 1, lz + 1, poly):
                pts.append(plot_local_to_world(p, lx + 1, lz + 1))
    return pts


def arc_points(cx, cz, r, a0, a1, width):
    pts = []
    steps = int(abs(a1 - a0) / 1.0)
    for i in range(steps + 1):
        a = math.radians(a0 + (a1 - a0) * i / steps)
        for k in range(int(width) * 2 - 1):
            rr = r - width / 2 + 0.5 + k * 0.5
            pts.append((cx + math.cos(a) * rr, cz + math.sin(a) * rr))
    return pts


# ---------------------------------------------------------------------------
# Parkplätze
# ---------------------------------------------------------------------------
CAR_W, CAR_L = 8, 15  # Stellplatz
ACCESS_STRIP = 16  # freier Streifen an der Zufahrtsseite eines Parkplatzes


def lot_spots(lot, rng):
    x1, z1, x2, z2 = lot["rect"]
    acc = lot["access"]
    spots = []
    lines = []
    # Stellplätze stehen senkrecht zu den Fahrgassen; Fahrgassen laufen von der Zufahrt weg
    along_x = acc in ("N", "S")  # Fahrgasse verläuft in z-Richtung -> Reihen entlang z, Autos quer (x)
    if along_x:
        width = x2 - x1
        pattern = []
        # Reihe | Gasse | Reihe Reihe | Gasse | Reihe ...
        pos = x1 + 4
        rows = []
        while True:
            if pos + CAR_L + 24 + CAR_L > x2 - 4 + 0.01:
                break
            rows.append((pos, 1))           # Auto schaut nach +x (zur Gasse)
            rows.append((pos + CAR_L + 24, -1))
            pos = pos + CAR_L + 24 + CAR_L
            if pos + CAR_L + 24 + CAR_L > x2 - 4:
                break
        # An der Zufahrt bleibt ein breiter Streifen frei (Wenden/Abbiegen zur Ausfahrt)
        za = z1 + (ACCESS_STRIP if acc == "N" else 6)
        zb = z2 - (ACCESS_STRIP if acc == "S" else 6)
        for (rx, facing) in rows:
            z = za
            while z + CAR_W <= zb:
                cx = rx + CAR_L / 2
                cz = z + CAR_W / 2
                yaw = 1 if facing > 0 else 3  # Front zur Gasse
                spots.append((cx, cz, yaw))
                lines.append((rx, z, rx + CAR_L, z))
                z += CAR_W
            lines.append((rx, z, rx + CAR_L, z))
    else:
        pos = z1 + 4
        rows = []
        while True:
            if pos + CAR_L + 24 + CAR_L > z2 - 4 + 0.01:
                break
            rows.append((pos, 1))
            rows.append((pos + CAR_L + 24, -1))
            pos = pos + CAR_L + 24 + CAR_L
        xa = x1 + (ACCESS_STRIP if acc == "W" else 6)
        xb = x2 - (ACCESS_STRIP if acc == "E" else 6)
        for (rz, facing) in rows:
            x = xa
            while x + CAR_W <= xb:
                cx = x + CAR_W / 2
                cz = rz + CAR_L / 2
                yaw = 0 if facing > 0 else 2
                spots.append((cx, cz, yaw))
                lines.append((x, rz, x, rz + CAR_L))
                x += CAR_W
            lines.append((x, rz, x, rz + CAR_L))
    cars = []
    for (cx, cz, yaw) in spots:
        if rng.random() < lot["fill"]:
            cars.append((cx, cz, yaw, rng.randrange(6)))
    return spots, lines, cars


# ---------------------------------------------------------------------------
# Tour-Route (Bus): vom Platz nach Norden, Ring im Uhrzeigersinn, zurück zum Platz
# ---------------------------------------------------------------------------


def corner_path(pts, radii):
    """Polylinie mit abgerundeten Ecken (Radius je Ecke), Punkte etwa alle 4 Studs."""
    out = [pts[0]]
    for i in range(1, len(pts) - 1):
        radius = radii[i]
        p0, p1, p2 = pts[i - 1], pts[i], pts[i + 1]
        d1 = (p1[0] - p0[0], p1[1] - p0[1])
        d2 = (p2[0] - p1[0], p2[1] - p1[1])
        l1 = math.hypot(*d1)
        l2 = math.hypot(*d2)
        r = min(radius, l1 / 2, l2 / 2)
        a = (p1[0] - d1[0] / l1 * r, p1[1] - d1[1] / l1 * r)
        b = (p1[0] + d2[0] / l2 * r, p1[1] + d2[1] / l2 * r)
        out.append(a)
        # quadratische Bezier als Rundung
        for t in [i / 8 for i in range(1, 8)]:
            x = (1 - t) ** 2 * a[0] + 2 * (1 - t) * t * p1[0] + t * t * b[0]
            z = (1 - t) ** 2 * a[1] + 2 * (1 - t) * t * p1[1] + t * t * b[1]
            out.append((x, z))
        out.append(b)
    out.append(pts[-1])
    # gleichmäßig unterteilen
    dense = [out[0]]
    for i in range(1, len(out)):
        a, b = dense[-1], out[i]
        dist = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(dist / 4))
        for k in range(1, n + 1):
            dense.append((a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n))
    return dense


def build_tour():
    inner = RING - LANE      # Innenspur im Uhrzeigersinn
    a = RING - RING_R
    pts = [(LANE, -PLAZA - 14), (LANE, -inner)]
    # Nordseite nach Osten bis zur Kurve, Kurven als Ecken mit Radius (Kurvenradius Innenspur)
    corners = [(inner, -inner), (inner, inner), (-inner, inner), (-inner, -inner)]
    pts += corners
    pts += [(-LANE, -inner), (-LANE, -PLAZA - 14)]
    # Ecken an den Kreuzungen klein runden, Ringecken groß (passend zur Straße)
    radii = [0, 12, RING_R - LANE, RING_R - LANE, RING_R - LANE, RING_R - LANE, 12, 0]
    path = corner_path(pts, radii)
    return path


def tour_stops(path, plots):
    stops = []
    for p in plots:
        gx, gz = plot_gate(p)
        best, bi = 1e9, 0
        # nur der Ring-Teil der Route (nicht der Zubringer)
        for i, (x, z) in enumerate(path):
            d = math.hypot(x - gx, z - gz)
            if d < best:
                best, bi = d, i
        stops.append((p["index"], bi, best))
    return stops


# ---------------------------------------------------------------------------
# Natur und Deko
# ---------------------------------------------------------------------------


def build_nature(grid, rng, plots, lots, lakes):
    trees = []
    rocks = []
    types = ["TreePine", "TreePine", "TreeOak", "TreeOak", "TreeCherry"]

    def try_tree(x, z, r, kind=None, scale=None):
        rect = (x - r, z - r, x + r, z + r)
        if abs(x) > WALL - 10 or abs(z) > WALL - 10:
            return False
        if grid.free_rect(rect):
            grid.mark_rect((x - r * 0.6, z - r * 0.6, x + r * 0.6, z + r * 0.6), "tree")
            trees.append((round(x, 1), round(z, 1), kind or rng.choice(types),
                          round(scale or rng.uniform(2.1, 3.0), 2), round(rng.uniform(0, 6.283), 2)))
            return True
        return False

    # Wald im Gürtel zwischen Ring und Weltgrenze
    for _ in range(1600):
        side = rng.randrange(4)
        t = rng.uniform(-WALL + 20, WALL - 20)
        d = rng.uniform(RING + ROAD_W / 2 + 12, WALL - 14)
        x, z = rot_world(side, t, -d)
        try_tree(x, z, 7)
        if len(trees) > 260:
            break
    # Bäume innerhalb des Rings in freien Flächen, Abstand zu allem
    for _ in range(4000):
        x = rng.uniform(-RING + 30, RING - 30)
        z = rng.uniform(-RING + 30, RING - 30)
        if abs(x) < PLAZA + 8 and abs(z) < PLAZA + 8:
            continue
        try_tree(x, z, 9)
        if len(trees) > 420:
            break
    # Ufer-Felsen und Schilf an den Seen
    for (lx, lz, r) in lakes:
        for i in range(7):
            a = rng.uniform(0, 6.283)
            rocks.append((round(lx + math.cos(a) * (r + 3), 1), round(lz + math.sin(a) * (r + 3), 1),
                          round(rng.uniform(2, 4.5), 1)))
    return trees, rocks


def build_mountains(rng):
    mountains = []
    # Gebirgskranz um die ganze Welt (außerhalb der Weltgrenze)
    for side in range(4):
        for t in range(-1200, 1201, 260):
            d = rng.uniform(1080, 1180)
            x, z = rot_world(side, t + rng.uniform(-60, 60), -d)
            s = rng.uniform(1.0, 1.45)
            mountains.append((round(x), round(z), round(s, 2), round(rng.uniform(0, 6.283), 2), rng.randrange(3)))
    # Vorberge mit Tunnel hinter jedem Straßenende
    tunnels = []
    for k in range(4):
        x, z = rot_world(k, 0, -OUTER_END)
        tunnels.append((x, z, (4 - k) % 4))  # Portal schaut zur Welt-Mitte
        for off in (-230, 230):
            mx, mz = rot_world(k, off, -OUTER_END - 190)
            mountains.append((round(mx), round(mz), 0.85, round(rng.uniform(0, 6.283), 2), rng.randrange(3)))
        mx, mz = rot_world(k, 0, -OUTER_END - 210)
        mountains.append((round(mx), round(mz), 0.9, 0.0, 0))
    return mountains, tunnels


def lot_drive(lot, straights):
    """Zufahrt vom Parkplatz zur Fahrbahn: Punkt an der Parkplatzkante (Mitte der ersten Fahrgasse)
    und Punkt an der Fahrbahnkante. Dazwischen liegt ein abgesenkter Bordstein (Rampe über den Gehweg)."""
    x1, z1, x2, z2 = lot["rect"]
    acc = lot["access"]
    aisle = 4 + CAR_L + 12  # Mitte der ersten Fahrgasse ab der niedrigen Kante (siehe lot_spots)
    if acc in ("N", "S"):
        ex = x1 + aisle
        ez = z1 if acc == "N" else z2
        dirx, dirz = 0, (-1 if acc == "N" else 1)
    else:
        ez = z1 + aisle
        ex = x2 if acc == "E" else x1
        dirx, dirz = (1 if acc == "E" else -1), 0
    best = None
    for (sx1, sz1, sx2, sz2, kind) in straights:
        if dirz != 0 and sz1 == sz2 and min(sx1, sx2) <= ex <= max(sx1, sx2):
            d = (sz1 - ez) * dirz
        elif dirx != 0 and sx1 == sx2 and min(sz1, sz2) <= ez <= max(sz1, sz2):
            d = (sx1 - ex) * dirx
        else:
            continue
        if d > 0 and (best is None or d < best):
            best = d
    assert best is not None, "Parkplatz %s: keine Straße in Zufahrtsrichtung" % (lot["rect"],)
    edge = best - ASPHALT_W / 2  # Abstand Parkplatzkante -> Fahrbahnkante
    assert 0 < edge <= 16, "Parkplatz %s: Zufahrt zu lang (%.1f)" % (lot["rect"], edge)
    return (ex, ez, ex + dirx * edge, ez + dirz * edge)


def lamps_along(straights, junctions, arcs, plots, grid, drives=()):
    lamps = []
    gates = [plot_gate(p) for p in plots]
    gates += [((d[0] + d[2]) / 2, (d[1] + d[3]) / 2) for d in drives]
    for (x1, z1, x2, z2, kind) in straights:
        horizontal = z1 == z2
        length = abs(x2 - x1) + abs(z2 - z1)
        n = int(length // 70)
        for i in range(n + 1):
            t = (i + 0.5) / (n + 1)
            x = x1 + (x2 - x1) * t
            z = z1 + (z2 - z1) * t
            for side in (-1, 1):
                off = ROAD_W / 2 - 1.5
                lx, lz = (x, z + side * off) if horizontal else (x + side * off, z)
                if any(math.hypot(lx - gx, lz - gz) < 16 for gx, gz in gates):
                    continue
                # Laterne zeigt zur Fahrbahn
                if horizontal:
                    q = 0 if side < 0 else 2
                else:
                    q = 1 if side < 0 else 3
                lamps.append((round(lx, 1), round(lz, 1), q))
    return lamps


# ---------------------------------------------------------------------------
# Ausgabe
# ---------------------------------------------------------------------------


def lua_num(v):
    if isinstance(v, float):
        if abs(v - round(v)) < 1e-6:
            return str(int(round(v)))
        return ("%.3f" % v).rstrip("0").rstrip(".")
    return str(v)


def lua_list(items):
    return "{ " + ", ".join(lua_num(v) if not isinstance(v, str) else '"%s"' % v for v in items) + " }"


def write_lua(plots, lots_out, lakes, straights, junctions, arcs, tour, stops, trees, rocks,
              mountains, tunnels, lamps, plaza):
    L = []
    w = L.append
    w("--[[")
    w("\tAUTOMATISCH ERZEUGT von tools/world/build_layout.py - nicht von Hand ändern!")
    w("\tParkwelt: Grundstücksformen, Grundstücke, Straßen, Parkplätze, Natur, Berge, Tour-Route.")
    w("\tKoordinaten in Studs (x = Osten, z = Süden). q = Vierteldrehungen, Vorderseite bei q=0 nach +Z.")
    w("]]")
    w("")
    w("local WorldLayout = {}")
    w("")
    w("WorldLayout.ROAD_W = %d" % ROAD_W)
    w("WorldLayout.ASPHALT_W = %d" % ASPHALT_W)
    w("WorldLayout.RING = %d" % RING)
    w("WorldLayout.RING_R = %d" % RING_R)
    w("WorldLayout.PLAZA = %d" % PLAZA)
    w("WorldLayout.WALL = %d" % WALL)
    w("WorldLayout.OUTER_END = %d" % OUTER_END)
    w("")
    w("-- Formen in Baufeldern. core = Lage des 40x40-Kerns (Standard-Grundstück, Eingang mittig vorne)")
    w("WorldLayout.Shapes = {")
    for t in TIER_ORDER:
        s = SHAPES[t]
        w('\t%s = {' % t)
        w('\t\tw = %d, d = %d, core = { %d, %d }, cells = %d,' % (s["w"], s["d"], s["core"][0], s["core"][1], len(MASKS[t])))
        w('\t\tarcs = { %s },' % ", ".join("{ %d, %d, %d }" % a for a in SHAPE_ARCS[t]))
        w('\t\toutline = {')
        for (x, z) in s["outline"]:
            w('\t\t\t{ %s, %s },' % (lua_num(float(x)), lua_num(float(z))))
        w('\t\t},')
        w('\t},')
    w("}")
    w('WorldLayout.TierOrder = { "S", "L", "XL" }')
    w("")
    w("-- Grundstücke: Mittelpunkt der Form (Begrenzungsrechteck) in der Welt und Drehung")
    w("WorldLayout.Plots = {")
    for p in plots:
        gx, gz = plot_gate(p)
        w('\t{ index = %d, tier = "%s", cx = %s, cz = %s, q = %d, gateX = %s, gateZ = %s },' % (
            p["index"], p["tier"], lua_num(float(p["cx"])), lua_num(float(p["cz"])), p["q"],
            lua_num(float(gx)), lua_num(float(gz))))
    w("}")
    w("")
    w("-- Straßen: Mittellinien. kind = ring | radial | outer")
    w("WorldLayout.Roads = {")
    for (x1, z1, x2, z2, kind) in straights:
        w('\t{ %s, %s, %s, %s, "%s" },' % (lua_num(float(x1)), lua_num(float(z1)), lua_num(float(x2)), lua_num(float(z2)), kind))
    w("}")
    w("WorldLayout.Junctions = {")
    for (x, z) in junctions:
        w("\t{ %s, %s }," % (lua_num(float(x)), lua_num(float(z))))
    w("}")
    w("-- Kurven: Mittelpunkt, Radius der Mittellinie, Winkel von/bis (Grad, 0 = +X, 90 = +Z)")
    w("WorldLayout.Curves = {")
    for (cx, cz, r, a0, a1) in arcs:
        w("\t{ %s, %s, %s, %s, %s }," % tuple(lua_num(float(v)) for v in (cx, cz, r, a0, a1)))
    w("}")
    w("")
    w("-- Parkplätze: Rechteck x1, z1, x2, z2; Linien; parkende Autos (x, z, q, Farbe)")
    w("WorldLayout.Lots = {")
    for lot in lots_out:
        w("\t{")
        w("\t\trect = %s," % lua_list([float(v) for v in lot["rect"]]))
        w('\t\taccess = "%s",' % lot["access"])
        w("\t\tdrive = %s, -- Zufahrt: Punkt an der Parkplatzkante, Punkt an der Fahrbahnkante" % lua_list([float(v) for v in lot["drive"]]))
        w("\t\tlines = {")
        for ln in lot["lines"]:
            w("\t\t\t%s," % lua_list([float(v) for v in ln]))
        w("\t\t},")
        w("\t\tcars = {")
        for c in lot["cars"]:
            w("\t\t\t%s," % lua_list([float(c[0]), float(c[1]), c[2], c[3]]))
        w("\t\t},")
        w("\t},")
    w("}")
    w("")
    w("WorldLayout.Lakes = {")
    for (x, z, r) in lakes:
        w("\t{ %s, %s, %s }," % (lua_num(float(x)), lua_num(float(z)), lua_num(float(r))))
    w("}")
    w("")
    w("-- Bäume: x, z, Art, Größe, Drehung")
    w("WorldLayout.Trees = {")
    for t in trees:
        w('\t{ %s, %s, "%s", %s, %s },' % (lua_num(t[0]), lua_num(t[1]), t[2], lua_num(t[3]), lua_num(t[4])))
    w("}")
    w("WorldLayout.Rocks = {")
    for r in rocks:
        w("\t%s," % lua_list(list(r)))
    w("}")
    w("-- Berge: x, z, Größe, Drehung, Variante (0-2)")
    w("WorldLayout.Mountains = {")
    for m_ in mountains:
        w("\t%s," % lua_list(list(m_)))
    w("}")
    w("-- Tunnelportale am Ende der Ausfallstraßen: x, z, q (Blickrichtung zur Weltmitte)")
    w("WorldLayout.Tunnels = {")
    for t in tunnels:
        w("\t%s," % lua_list([float(t[0]), float(t[1]), t[2]]))
    w("}")
    w("-- Straßenlaternen: x, z, q (Lampe zeigt zur Fahrbahn)")
    w("WorldLayout.Lamps = {")
    for l_ in lamps:
        w("\t%s," % lua_list(list(l_)))
    w("}")
    w("")
    w("-- Platz in der Mitte")
    w("WorldLayout.Plaza = {")
    for key, val in plaza.items():
        w("\t%s = %s," % (key, lua_list(list(val))))
    w("}")
    w("")
    w("-- Erkundungstour: Bus-Route (Punkte alle ~4 Studs) und Haltepunkte je Grundstück")
    w("WorldLayout.Tour = {")
    for i in range(0, len(tour), 6):
        w("\t" + ", ".join("{ %s, %s }" % (lua_num(round(x, 2)), lua_num(round(z, 2))) for x, z in tour[i:i + 6]) + ",")
    w("}")
    w("WorldLayout.TourStops = {")
    for (pi, idx, dist) in stops:
        w("\t{ plot = %d, point = %d }," % (pi, idx + 1))
    w("}")
    w("")
    w("return WorldLayout")
    with open(OUT_LUA, "w", encoding="utf-8") as f:
        f.write("\n".join(L) + "\n")
    print("Geschrieben:", OUT_LUA, "(%d KB)" % (os.path.getsize(OUT_LUA) // 1024))


def draw_map(plots, lots_out, lakes, straights, junctions, arcs, tour, stops, trees, mountains, tunnels, lamps):
    from PIL import Image, ImageDraw, ImageFont
    S = 2400
    scale = S / 2800.0

    def P(x, z):
        return ((x + 1400) * scale, (z + 1400) * scale)

    img = Image.new("RGB", (S, S), (96, 168, 84))
    d = ImageDraw.Draw(img)
    for (x, z, s, yaw, v) in mountains:
        r = 220 * s
        d.ellipse([P(x - r, z - r), P(x + r, z + r)], fill=(130, 120, 110))
        d.ellipse([P(x - r * 0.35, z - r * 0.35), P(x + r * 0.35, z + r * 0.35)], fill=(240, 240, 245))
    d.rectangle([P(-WALL, -WALL), P(WALL, WALL)], outline=(255, 0, 0), width=2)
    d.rectangle([P(-PLAZA, -PLAZA), P(PLAZA, PLAZA)], fill=(235, 220, 200))
    for (x, z, r) in lakes:
        d.ellipse([P(x - r, z - r), P(x + r, z + r)], fill=(70, 160, 220))
    h = ROAD_W / 2
    for (x1, z1, x2, z2, _) in straights:
        r = (min(x1, x2) - (h if x1 == x2 else 0), min(z1, z2) - (h if z1 == z2 else 0),
             max(x1, x2) + (h if x1 == x2 else 0), max(z1, z2) + (h if z1 == z2 else 0))
        d.rectangle([P(r[0], r[1]), P(r[2], r[3])], fill=(200, 200, 200))
        rr = (r[0] + (6 if x1 == x2 else 0), r[1] + (6 if z1 == z2 else 0), r[2] - (6 if x1 == x2 else 0), r[3] - (6 if z1 == z2 else 0))
        d.rectangle([P(rr[0], rr[1]), P(rr[2], rr[3])], fill=(70, 70, 75))
    for (x, z) in junctions:
        d.rectangle([P(x - h, z - h), P(x + h, z + h)], fill=(70, 70, 75))
    for (cx, cz, r, a0, a1) in arcs:
        pts = [P(cx + math.cos(math.radians(a)) * r, cz + math.sin(math.radians(a)) * r) for a in range(int(a0), int(a1) + 1, 3)]
        d.line(pts, fill=(200, 200, 200), width=int(ROAD_W * scale))
        d.line(pts, fill=(70, 70, 75), width=int(ASPHALT_W * scale))
    for lot in lots_out:
        x1, z1, x2, z2 = lot["rect"]
        d.rectangle([P(x1, z1), P(x2, z2)], fill=(90, 90, 95))
        for ln in lot["lines"]:
            d.line([P(ln[0], ln[1]), P(ln[2], ln[3])], fill=(255, 255, 255), width=1)
        colors = [(220, 60, 60), (60, 120, 220), (240, 200, 60), (240, 240, 240), (60, 180, 90), (40, 40, 45)]
        for (cx, cz, q, c) in lot["cars"]:
            lw, ll = (6, 13) if q % 2 == 0 else (13, 6)
            d.rectangle([P(cx - lw / 2, cz - ll / 2), P(cx + lw / 2, cz + ll / 2)], fill=colors[c])
    tier_col = {"S": (150, 225, 110), "L": (250, 210, 110), "XL": (245, 150, 190)}
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 22)
    except Exception:
        font = ImageFont.load_default()
    for p in plots:
        s = SHAPES[p["tier"]]
        poly = [P(*plot_local_to_world(p, x * CELL, z * CELL)) for x, z in s["outline"]]
        d.polygon(poly, fill=tier_col[p["tier"]], outline=(60, 60, 70))
        d.line(poly + [poly[0]], fill=(90, 95, 105), width=3)
        gx, gz = plot_gate(p)
        d.ellipse([P(gx - 8, gz - 8), P(gx + 8, gz + 8)], fill=(255, 80, 80))
        cx, cz = p["cx"], p["cz"]
        d.text(P(cx - 30, cz - 10), "%d %s" % (p["index"], p["tier"]), fill=(20, 20, 30), font=font)
    for (x, z, kind, s, yaw) in trees:
        d.ellipse([P(x - 5, z - 5), P(x + 5, z + 5)], fill=(40, 110, 50))
    for (x, z, q) in lamps:
        d.ellipse([P(x - 2, z - 2), P(x + 2, z + 2)], fill=(255, 240, 120))
    for (x, z, q) in tunnels:
        d.rectangle([P(x - 22, z - 22), P(x + 22, z + 22)], fill=(60, 50, 45))
    d.line([P(x, z) for x, z in tour], fill=(255, 140, 0), width=3)
    for (pi, idx, dist) in stops:
        x, z = tour[idx]
        d.ellipse([P(x - 7, z - 7), P(x + 7, z + 7)], fill=(255, 255, 255), outline=(255, 140, 0), width=3)
    os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)
    img.save(OUT_PNG)
    print("Karte:", OUT_PNG)


def main():
    rng = random.Random(20261209)
    check_shapes()
    plots, lots, lakes = build_layout()
    straights, junctions, arcs = build_roads()
    grid = Grid()
    errors = []
    # Straßen
    for r in road_rects(straights, junctions, arcs):
        grid.mark_rect(r, "road", check=False)
    for (cx, cz, r, a0, a1) in arcs:
        grid.mark_points(arc_points(cx, cz, r, a0, a1, ROAD_W), "road", check=False)
    grid.mark_rect((-PLAZA, -PLAZA, PLAZA, PLAZA), "plaza", check=False)
    # Grundstücke dürfen nichts überlappen
    for p in plots:
        clashes = grid.mark_points(plot_cells_world(p), "plot%d" % p["index"])
        if clashes:
            errors.append("Grundstück %d (%s) überlappt %s" % (p["index"], p["tier"], clashes))
        # Eingang muss direkt an einer Straße liegen (Gehweg-Außenkante)
        gx, gz = plot_gate(p)
        q = p["q"]
        fx, fz = rot_q(q, 0, 1)
        probe = (gx + fx * 3, gz + fz * 3)
        if grid.cells.get(grid.idx(*probe)) != "road":
            errors.append("Grundstück %d: Eingang liegt nicht an der Straße (%s)" % (p["index"], grid.cells.get(grid.idx(*probe))))
        bx1, bz1, bx2, bz2 = plot_bbox(p)
        if max(abs(bx1), abs(bx2), abs(bz1), abs(bz2)) > RING - ROAD_W / 2 + 0.01:
            errors.append("Grundstück %d ragt über den Ring hinaus" % p["index"])
    # Parkplätze
    lots_out = []
    for lot in lots:
        clashes = grid.mark_rect(lot["rect"], "lot")
        if clashes:
            errors.append("Parkplatz %s überlappt %s" % (lot["rect"], clashes))
        spots, lines, cars = lot_spots(lot, rng)
        drive = lot_drive(lot, straights)
        lot = dict(lot, lines=lines, cars=cars, spots=len(spots), drive=drive)
        # Zufahrt freihalten (keine Bäume/Laternen)
        dx1, dz1, dx2, dz2 = drive
        grid.mark_rect((min(dx1, dx2) - 8, min(dz1, dz2) - 8, max(dx1, dx2) + 8, max(dz1, dz2) + 8), "drive", check=False)
        lots_out.append(lot)
    for (x, z, r) in lakes:
        clashes = grid.mark_rect((x - r - 4, z - r - 4, x + r + 4, z + r + 4), "lake")
        if clashes:
            errors.append("See bei %d,%d überlappt %s" % (x, z, clashes))
    plaza = {
        "spawn": (0, 70),
        "fountain": (0, 0),
        "visitorCenter": (0, 100, 2),     # x, z, q (Front zeigt nach Norden zum Brunnen)
        "tourStop": (30, -150, 3),        # Haltestelle am Zubringer Nord (Ostseite), schaut nach Westen
        "tourStart": (LANE, -PLAZA - 14),
        "mapBoard": (-40, 44, 0),
    }
    # Freiraum für die Haltestelle (keine Bäume)
    grid.mark_rect((20, -176, 48, -140), "busstop", check=False)
    lamps = lamps_along(straights, junctions, arcs, plots, grid, [l["drive"] for l in lots_out])
    trees, rocks = build_nature(grid, rng, plots, lots, lakes)
    mountains, tunnels = build_mountains(rng)
    tour = build_tour()
    stops = tour_stops(tour, plots)
    for (pi, idx, dist) in stops:
        if dist > 30:
            errors.append("Tour-Halt für Grundstück %d zu weit weg (%.0f Studs)" % (pi, dist))
    # Tour-Route muss auf der Fahrbahn bleiben
    off_road = [pt for pt in tour if grid.cells.get(grid.idx(*pt)) not in ("road", "drive") and abs(pt[1]) > PLAZA + 2]
    if off_road:
        errors.append("Tour verlässt die Straße an %d Punkten, z. B. %s" % (len(off_road), off_road[:3]))
    tier_count = {}
    for p in plots:
        tier_count[p["tier"]] = tier_count.get(p["tier"], 0) + 1
    print("Grundstücke:", len(plots), tier_count)
    print("Parkplätze:", len(lots_out), "Autos:", sum(len(l["cars"]) for l in lots_out),
          "Stellplätze:", sum(l["spots"] for l in lots_out))
    print("Bäume:", len(trees), "Laternen:", len(lamps), "Berge:", len(mountains), "Tour-Punkte:", len(tour))
    if errors:
        print("FEHLER:")
        for e in errors:
            print("  -", e)
    write_lua(plots, lots_out, lakes, straights, junctions, arcs, tour, stops, trees, rocks,
              mountains, tunnels, lamps, plaza)
    draw_map(plots, lots_out, lakes, straights, junctions, arcs, tour, stops, trees, mountains, tunnels, lamps)
    if errors:
        sys.exit(1)


if __name__ == "__main__":
    main()
