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
def kart_wheel(mb, cf, d, w, g, side, bucket=0):
    # Eigener Bucket je Rad: ein Reifen- und ein Felgen-Teil pro Rad, Mittelpunkt auf der Achse
    # (KartService.rigWheels gruppiert sie zum nächsten Radpunkt und dreht sie).
    prev, mb.bucket = mb.bucket, bucket
    mb.cyl(d, w, cf @ RZ(math.pi / 2), m("tire", "1d1e21"), g, seg=18, bevel=0.12)
    mb.cyl(d * 0.62, w + 0.04, cf @ RZ(math.pi / 2), m("rim", "c9ccd2"), g, seg=16, bevel=0.03)
    mb.cyl(d * 0.2, w + 0.1, cf @ RZ(math.pi / 2), m("metal", "34373d"), g, seg=8, bevel=0.02)
    for k in range(5):
        a = 2 * math.pi * k / 5
        mb.box((0.06, d * 0.22, 0.1), cf @ T(side * (w / 2 + 0.03), 0, 0) @ RX(a) @ T(0, d * 0.14, 0), m("rim", "c9ccd2"), g, bevel=0.01)
    mb.bucket = prev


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
    mb.rod(cf @ V(-1.6, 0.6, 1.8), cf @ V(1.6, 0.6, 1.8), 0.16, chrome, g, seg=8)
    mb.rod(cf @ V(-1.6, 0.55, -1.7), cf @ V(1.6, 0.55, -1.7), 0.12, chrome, g, seg=8)
    # Frontspoiler / Nase, Seitenkästen, Heckstoßfänger (Lack)
    mb.box((2.3, 0.35, 0.5), cf @ T(0, 0.45, -2.3), paint, g, bevel=0.15)
    mb.box((1.3, 0.55, 1.0), cf @ T(0, 0.65, -1.85) @ RX(0.25), paint, g, bevel=0.2)
    for sx in (-1, 1):
        mb.box((0.55, 0.45, 2.0), cf @ T(sx * 0.95, 0.55, 0.05), paint, g, bevel=0.18)
        mb.box((0.06, 0.2, 1.6), cf @ T(sx * 1.235, 0.62, 0.05), m("paint", "ffffff"), g, bevel=0.02)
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
        kart_wheel(mb, cf @ T(sx * 1.6, 0.55, -1.7), 1.1, 0.6, g, sx, bucket=1 if sx < 0 else 2)
        kart_wheel(mb, cf @ T(sx * 1.6, 0.6, 1.8), 1.2, 0.75, g, sx, bucket=3 if sx < 0 else 4)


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


class V3:
    def __init__(self, x, y, z):
        self.x, self.y, self.z = float(x), float(y), float(z)

    def __add__(self, o):
        return V3(self.x + o.x, self.y + o.y, self.z + o.z)

    def __sub__(self, o):
        return V3(self.x - o.x, self.y - o.y, self.z - o.z)

    def __mul__(self, k):
        return V3(self.x * k, self.y * k, self.z * k)

    __rmul__ = __mul__

    def t(self):
        return (self.x, self.y, self.z)


def _lua_header():
    """Wertet den Kopf von KartTrack.lua (bis 'local STEPS') in Python aus: Zahlen, Vector3, Tabellen."""
    if not os.path.exists(TRACK_LUA):
        return {}, 1.0
    src = open(TRACK_LUA, encoding="utf-8").read()
    head = src.split("local STEPS")[0]
    head = re.sub(r"--\[\[.*?\]\]", "", head, flags=re.S)
    head = re.sub(r"--[^\n]*", "", head)
    head = head.replace("local KartTrack = {}", "").replace("local ", "")
    head = head.replace("Vector3.new(", "V3(")
    head = re.sub(r"KartTrack\.(\w+)\s*=", r"KT['\1'] =", head)
    # Tabellen: { k = v, ... } -> dict(...), { a, b } -> [a, b]
    head = re.sub(r"\{([^{}]*=[^{}]*)\}", r"dict(\1)", head)
    head = head.replace("{", "[").replace("}", "]")
    env = {"V3": V3, "KT": {}, "dict": dict}
    exec(compile(head, "KartTrack.lua", "exec"), env)
    return env["KT"], env.get("SCALE", 1.0)


def lua_info():
    KT, scale = _lua_header()
    src = open(TRACK_LUA, encoding="utf-8").read() if os.path.exists(TRACK_LUA) else ""
    slots = [(-4, -2.4), (-4, 2.4), (-10, -2.4), (-10, 2.4), (-16, -2.4), (-16, 2.4)]
    ms = re.search(r"local slots\s*=\s*\{(.*?)\}\s*\n", src, re.S)
    if ms:
        found = re.findall(r"\{\s*(-?[\d.]+)\s*,\s*(-?[\d.]+)\s*\}", ms.group(1))
        if len(found) == 6:
            slots = [(float(x), float(y)) for x, y in found]
    k = scale if "* SCALE" in src.split("local slots")[-1][:400] else 1.0
    g = lambda name, d: KT[name].t() if name in KT else d
    return {
        "control": [(v.x, v.z) for v in KT.get("CONTROL", [])] or FALLBACK_CONTROL,
        "width": float(KT.get("WIDTH", 10.0)),
        "gap": float(KT.get("BARRIER_GAP", 0.6)),
        "surface": float(KT.get("SURFACE_Y", 0.35)),
        "size": g("SIZE", (64, 0, 48)),
        "tuning": g("TUNING_SHOP", (-12, 0, -8)),
        "pit": KT.get("PIT_GARAGE", {"minX": -20, "maxX": -4, "minZ": -10, "maxZ": -5}),
        "stand": KT.get("GRANDSTAND", {"minX": 4, "maxX": 20, "minZ": -10, "maxZ": -3, "rows": 3, "perRow": 6}),
        "board": g("LEADERBOARD", (12, 5, 2)),
        "board_size": float(KT.get("LEADERBOARD_SIZE", 0) or 0),
        "entrance": g("ENTRANCE", (29, 0, 21)),
        "kiosk": g("TUNING_KIOSK", None),
        "slots": [(a * k, b * k) for a, b in slots],
    }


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


def offset_clean(pts, d):
    """Parallelkurve ohne Schleifen: wo die Kurve an Innenkurven umklappen würde, bleibt der Punkt stehen."""
    raw = offset_curve(pts, d)
    n = len(pts)
    out = list(raw)
    for _ in range(3):
        for i in range(n):
            a, b = out[i - 1], out[i]
            ca, cb = pts[i - 1], pts[i]
            tx, tz = cb[0] - ca[0], cb[1] - ca[1]
            if (b[0] - a[0]) * tx + (b[1] - a[1]) * tz < 0.05 * (tx * tx + tz * tz):
                out[i] = a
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


def track_samples(ctrl):
    """wie KartTrack.lua: 10 Schritte je Kurvenstück, Bogenlänge s"""
    pts = catmull_closed(ctrl, 10)
    out, s = [], 0.0
    n = len(pts)
    for i, p in enumerate(pts):
        q = pts[(i + 1) % n]
        d = math.hypot(q[0] - p[0], q[1] - p[1])
        out.append((p, ((q[0] - p[0]) / d, (q[1] - p[1]) / d), s, d))
        s += d
    return out, s


def track_at(samples, length, s):
    s %= length
    lo = 0
    for i, smp in enumerate(samples):
        if smp[2] <= s:
            lo = i
    p, d, s0, ln = samples[lo]
    q, d2, _, _ = samples[(lo + 1) % len(samples)]
    t = (s - s0) / ln if ln > 0 else 0
    pos = (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)
    dx, dz = d[0] + (d2[0] - d[0]) * t, d[1] + (d2[1] - d[1]) * t
    l2 = math.hypot(dx, dz) or 1
    return pos, (dx / l2, dz / l2)


def grid_from_lua(ctrl, slots):
    """KartTrack.GRID: Slots (s, seitlich) hinter der Startlinie, Normal = (-dir.z, dir.x)"""
    samples, length = track_samples(ctrl)
    out = []
    for (sv, side) in slots:
        pos, d = track_at(samples, length, sv)
        nx, nz = -d[1], d[0]
        out.append(((pos[0] + nx * side, pos[1] + nz * side), d))
    return out


def build_KartTrack(mb):
    S = "Static"
    info = lua_info()
    ctrl, W = info["control"], info["width"]
    pts = catmull_closed(ctrl, 14)
    hw = W / 2
    ys = info["surface"]
    bgap = info["gap"]
    sx_, _, sz_ = info["size"]
    mb.box((sx_, 0.2, sz_), T(0, 0.1, 0), m("grass", "5fae4a"), S, bevel=0.05)
    # Asphalt + weiße Randlinie + rot/weiße Curbs an der Fahrbahnkante (in Kurven)
    A = "Asphalt"
    ribbon(mb, offset_clean(pts, hw), offset_clean(pts, -hw), ys + 0.02, m("concrete", "4a4d52"), A, thick=0.1)
    n = len(pts)
    for side in (1, -1):
        ribbon(mb, offset_clean(pts, side * (hw - 0.75)), offset_clean(pts, side * (hw - 0.95)), ys + 0.03, m("paint", "f3f1ea"), A, thick=0.02)
        line = offset_clean(pts, side * (hw - 0.3))
        for i in range(n):
            if curvature(pts, i) > 0.1:
                a, b = line[i], line[(i + 1) % n]
                if math.hypot(b[0] - a[0], b[1] - a[1]) < 0.05:
                    continue
                mb.beam(V(a[0], ys + 0.05, a[1]), V(b[0], ys + 0.05, b[1]), 0.6, 0.1, m("paint", "e53935" if i % 2 else "f3f1ea"), A)
    # Start/Ziel am ersten Kontrollpunkt (Fahrtrichtung +X): Schachbrett quer über die Fahrbahn
    x0, z0 = ctrl[0]
    cells = int(round(W))
    for i in range(cells):
        for j in range(2):
            mb.box((0.6, 0.02, W / cells), T(x0 - 0.3 + j * 0.6, ys + 0.04, z0 - hw + (i + 0.5) * W / cells), m("paint", "1b1d21" if (i + j) % 2 else "f3f1ea"), A, bevel=0.0)
    grid = grid_from_lua(ctrl, info["slots"])
    for (gp, d) in grid:
        cf = look_at(V(gp[0], ys + 0.04, gp[1]), V(gp[0] + d[0], ys + 0.04, gp[1] + d[1]))
        mb.box((2.4, 0.02, 0.12), cf @ T(0, 0, -2.6), m("paint", "f3f1ea"), A, bevel=0.0)
        for sx in (-1, 1):
            mb.box((0.12, 0.02, 0.8), cf @ T(sx * 1.2, 0, -2.25), m("paint", "f3f1ea"), A, bevel=0.0)
    # Banden wie die Kollisionsteile (Mitte hw + gap, 0.8 breit, 1.6 hoch)
    B = "Barriers"
    for side in (1, -1):
        line = offset_clean(pts, side * (hw + bgap))
        for i in range(n):
            a, b = line[i], line[(i + 1) % n]
            if math.hypot(b[0] - a[0], b[1] - a[1]) < 0.05:
                continue
            col = "e53935" if (i // 2) % 2 else "f3f1ea"
            mb.beam(V(a[0], 0.95, a[1]), V(b[0], 0.95, b[1]), 0.85, 1.6, m("paint", col), B)
            if i % 3 == 0:
                mb.cyl(0.2, 1.7, T(a[0], 0.95, a[1]), m("metal", "c9ccd2"), B, seg=8)
        if side == -1:
            for i in range(0, n, 5):
                if curvature(pts, i) > 0.18:
                    p = offset_clean(pts, side * (hw + 1.8))[i]
                    if abs(p[0]) < sx_ / 2 - 1 and abs(p[1]) < sz_ / 2 - 1:
                        for k in range(3):
                            mb.torus(0.42, 0.22, T(p[0], 0.45 + k * 0.42, p[1]), m("rubber", "1d1e21"), B, seg=14, segr=6)
    # Startbrücke (Pfeiler +-(W/2 + 1.4), Balken y 6.6; Ampel StartLight1-3 vom Spiel)
    for z in (z0 - hw - 1.4, z0 + hw + 1.4):
        mb.box((0.7, 7.0, 0.7), T(x0, 3.5, z), m("metal", "34373d"), S, bevel=0.08)
        mb.box((1.4, 0.4, 1.4), T(x0, 0.4, z), m("concrete", "9aa1a8"), S, bevel=0.06)
    span = W + 3.4
    mb.box((0.9, 1.3, span), T(x0, 6.6, z0), m("metal", "34373d"), S, bevel=0.1)
    cells = int(span)
    for i in range(cells):
        for j in range(2):
            for xx in (-0.47, 0.47):
                mb.box((0.04, 0.55, span / cells), T(x0 + xx, 6.33 + j * 0.55, z0 - span / 2 + (i + 0.5) * span / cells), m("paint", "1b1d21" if (i + j) % 2 else "f3f1ea"), S, bevel=0.0)
    mb.box((0.6, 0.6, 4.6), T(x0 - 0.75, 6.6, z0), m("metal", "1b1d21"), S, bevel=0.08)  # Ampelkasten hinter den Lichtern
    # Tribüne (Stufen und Sitzplätze wie die Platzhalter)
    gs = info["stand"]
    gx0, gx1, gz0, gz1 = gs["minX"], gs["maxX"], gs["minZ"], gs["maxZ"]
    gw = gx1 - gx0
    gcx = (gx0 + gx1) / 2
    rows, per = int(gs.get("rows", 3)), int(gs.get("perRow", 6))
    concrete = m("concrete", "c9c4ba")
    for r in range(rows):
        z = gz0 + 1 + r * 2.2
        h = 0.6 + r * 1.1
        depth = 2.2 if r < rows - 1 else max(2.2, (gz1 - (z - 1.1)))
        mb.box((gw, h + 0.2, depth), T(gcx, (h + 0.2) / 2, z - 1.1 + depth / 2), concrete, S, bevel=0.05)
        mb.box((gw, 0.1, 0.25), T(gcx, h + 0.25, z - 1.0), m("paint", "f5c63c"), S, bevel=0.02)
        for c in range(per):
            x = gx0 + 1.4 + c * ((gw - 2.8) / (per - 1))
            col = RAINBOW[(c + r) % 8]
            mb.box((1.5, 0.22, 1.2), T(x, h + 0.42, z - 0.2), m("paint", col), S, bevel=0.08)
            mb.box((1.5, 1.0, 0.16), T(x, h + 0.95, z + 0.45) @ RX(-0.12), m("paint", col), S, bevel=0.06)
    for x in (gx0, gx1):
        mb.box((0.45, 6.6, 0.45), T(x, 3.4, gz1), m("metal", "34373d"), S, bevel=0.05)
    rd = gz1 - gz0 + 1
    mb.box((gw + 1, 0.3, rd), T(gcx, 6.8, (gz0 + gz1) / 2) @ RX(-0.14), m("paint", "1e88e5"), S, bevel=0.1)
    stripes = int(gw / 2)
    for k in range(stripes):
        mb.box((gw / stripes, 0.05, rd + 0.1), T(gx0 + (k + 0.5) * gw / stripes, 6.98, (gz0 + gz1) / 2) @ RX(-0.14), m("paint", "f3f1ea" if k % 2 else "1e88e5"), S, bevel=0.0)
    mb.tube([V(gx0 + 0.2, 1.5, gz0 - 0.2), V(gx1 - 0.2, 1.5, gz0 - 0.2)], 0.08, m("metal", "c9ccd2"), S, seg=6)
    # Boxengasse: 3 Garagen offen nach -Z; Garage mit dem Tuning-Teil = Werkstatt
    pit = info["pit"]
    px0, px1, pz0, pz1 = pit["minX"], pit["maxX"], pit["minZ"], pit["maxZ"]
    bw = (px1 - px0) / 3
    pd = pz1 - pz0
    pcz = (pz0 + pz1) / 2
    tx, _, tz = info["tuning"]
    for k, label_col in enumerate(("e53935", "fdd835", "1e88e5")):
        x = px0 + (k + 0.5) * bw
        wall = m("paint", "eef0f3")
        mb.box((bw, 0.3, pd), T(x, 0.35, pcz), m("concrete", "8a8f96"), S, bevel=0.02)
        mb.box((bw, 4.6, 0.4), T(x, 2.5, pz1 - 0.2), wall, S, bevel=0.04)
        for sx in (-1, 1):
            mb.box((0.35, 4.6, pd), T(x + sx * (bw / 2 - 0.05), 2.5, pcz), wall, S, bevel=0.04)
        mb.box((bw + 0.4, 0.5, pd + 0.8), T(x, 5.0, pcz - 0.2), m("paint", "34373d"), S, bevel=0.06)
        mb.box((bw - 1, 0.6, 0.15), T(x, 4.3, pz0 - 0.1), m("paint", label_col), S, bevel=0.04)
        mb.cyl(0.45, bw - 0.8, T(x, 3.6, pz0 + 0.15) @ RZ(math.pi / 2), m("metal", "9aa1a8"), S, seg=12)
        mb.box((bw * 0.6, 2.0, 0.12), T(x, 2.3, pz1 - 0.45), m("planks", "b07a4a"), S, bevel=0.02)
        for t in range(5):
            mb.box((0.12, 0.5, 0.06), T(x - bw * 0.25 + t * bw * 0.125, 2.4, pz1 - 0.55), m("metal", "c9ccd2"), S, bevel=0.01)
        if abs(x - tx) > bw / 2:
            for t in range(3):
                mb.torus(0.4, 0.2, T(x + bw / 2 - 1.0, 0.7 + t * 0.4, pz1 - 1.2), m("rubber", "1d1e21"), S, seg=14, segr=6)
        else:
            # Werkbank am TuningShop-Teil (tx, 1.6, tz + 1), Motor, Reifen, Leuchtschrift
            mb.box((3.4, 0.2, 1.6), T(tx, 2.8, tz + 1), m("planks", "8a5a36"), S, bevel=0.04)
            for sx in (-1, 1):
                mb.box((0.2, 2.3, 1.4), T(tx + sx * 1.6, 1.65, tz + 1), m("metal", "e53935"), S, bevel=0.03)
            mb.box((0.7, 0.6, 0.6), T(tx - 0.8, 3.2, tz + 1), m("metal", "8a8f96"), S, bevel=0.08)
            mb.torus(0.35, 0.15, T(tx + 0.8, 3.05, tz + 1) @ RX(math.pi / 2), m("tire", "1d1e21"), S, seg=14, segr=6)
            mb.box((bw - 1.4, 0.6, 0.12), T(x, 5.45, pz0 - 0.4), m("neon", "ff4fc8"), S, bevel=0.04)
    # Tuning-Kiosk vorne (Prompt-Teil TuningKiosk 2.4 x 2.6 x 1.4)
    if info["kiosk"]:
        kx, _, kz = info["kiosk"]
        mb.box((2.8, 2.9, 1.8), T(kx, 1.45, kz + 0.3), m("paint", "fb8c00"), S, bevel=0.12)
        mb.box((3.4, 0.3, 2.4), T(kx, 3.05, kz + 0.1), m("paint", "1b1d21"), S, bevel=0.08)
        mb.box((2.2, 1.2, 0.08), T(kx, 1.9, kz - 0.62), m("neon", "5fb8ff"), S, bevel=0.03)
        for i in range(6):
            mb.box((0.55, 0.4, 0.05), T(kx - 1.4 + i * 0.56, 3.4, kz - 1.12), m("paint", "1b1d21" if i % 2 else "f3f1ea"), S, bevel=0.0)
    # Bestzeiten-Würfel auf dem Mast: Kantenrahmen, Mast, Lichter; die 4 Flächen bleiben frei
    bx, by, bz = info["board"]
    cs = info["board_size"] or 7.0
    frame = m("metal", "34373d")
    bottom = by - cs / 2
    mb.cyl(1.0, bottom, T(bx, bottom / 2, bz), frame, S, seg=16, bevel=0.05)
    mb.cyl(2.4, 0.6, T(bx, 0.3, bz), m("concrete", "9aa1a8"), S, seg=16, bevel=0.06)
    e = cs / 2 + 0.12
    for sx in (-1, 1):
        for sz in (-1, 1):
            mb.box((0.3, cs + 0.5, 0.3), T(bx + sx * e, by, bz + sz * e), frame, S, bevel=0.05)
    for yy in (-1, 1):
        for (lx, lz, ax) in ((0, -e, "x"), (0, e, "x"), (-e, 0, "z"), (e, 0, "z")):
            size = (cs + 0.5, 0.3, 0.3) if ax == "x" else (0.3, 0.3, cs + 0.5)
            mb.box(size, T(bx + lx, by + yy * e, bz + lz), frame, S, bevel=0.05)
    mb.box((cs + 0.6, 0.25, cs + 0.6), T(bx, by + e + 0.2, bz), m("paint", "e53935"), S, bevel=0.08)
    for i in range(int(cs)):
        for (lx, lz, rot) in ((0, -e - 0.05, False), (0, e + 0.05, False), (-e - 0.05, 0, True), (e + 0.05, 0, True)):
            o = -cs / 2 + 0.5 + i
            pos = (bx + (0 if rot else o) + lx, by + e + 0.55, bz + (o if rot else 0) + lz)
            mb.box((0.06, 0.45, 1.0) if rot else (1.0, 0.45, 0.06), T(*pos), m("paint", "1b1d21" if i % 2 else "f3f1ea"), S, bevel=0.0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            mb.sphere(0.45, T(bx + sx * e, by + e + 0.5, bz + sz * e), m("neon", "fdd835"), S, seg=8, rings=5)
    # Fahnen im Innenfeld
    cx, cz = (px0 + px1) / 2, pz1 + 6
    for k, (x, z) in enumerate(((cx - 4, cz), (cx, cz), (cx + 4, cz))):
        mb.cyl(0.12, 6.0, T(x, 3.0, z), m("metal", "c9ccd2"), S, seg=6)
        for i in range(3):
            for j in range(2):
                mb.box((0.5, 0.5, 0.04), T(x + 0.3 + i * 0.5, 5.6 - j * 0.5, z), m("paint", "1b1d21" if (i + j + k) % 2 else "f3f1ea"), S, bevel=0.0)
    ex, _, ez = info["entrance"]
    entrance_post(mb, ex, ez, "red")
    # 6 Karts in Startaufstellung: Mesh-Ursprung = Boden unter dem Chassis (GRID * (0, 0.05, 0))
    for i, (gp, d) in enumerate(grid):
        cf = look_at(V(gp[0], ys + 0.05, gp[1]), V(gp[0] + d[0], ys + 0.05, gp[1] + d[1]))
        kart(mb, cf, "Kart%d" % (i + 1), KART_COLORS[i], i + 1)


KART = {
    "KartTrack": (build_KartTrack, {"yaw": 200, "pitch": 34}),
}
