"""Zweite Modell-Welle: Rutschen, Wildwasserbahn, Café, Restaurant, Bowling, Hausmeister-Häuschen.
Maße und Gruppen-Namen passen zu den Platzhaltern in ModelFactory.lua und den Track-Modulen."""

import math

from common import P, RAINBOW, bulbs_line, entrance_post, flower, bush, m, railing
from lib import RX, RY, RZ, T, V, look_at


def clamp(x, a, b):
    return max(a, min(b, x))


# ---------------------------------------------------------------------------
# Riesenrutsche (5 x 12 Felder) – Form wie src/shared/SlideTrack.lua
# ---------------------------------------------------------------------------
GS_LANES, GS_W, GS_TOP, GS_ZT, GS_ZB = 5, 4.0, 20.0, -17.0, 19.0


def gs_lane_x(lane):
    return (lane - (GS_LANES + 1) / 2) * GS_W


def gs_point(lane, u):
    u = clamp(u, 0, 1)
    z = GS_ZT + (GS_ZB - GS_ZT) * u
    drop = (1 - u) ** 1.6
    waves = math.sin(u * math.pi * 5) * 0.9 * clamp(u / 0.2, 0, 1) * (1 - u)
    y = 1.2 + (GS_TOP - 1.2) * drop + waves
    return V(gs_lane_x(lane), max(1.2, y), z)


def gs_cframe(lane, u):
    a = gs_point(lane, u)
    b = gs_point(lane, min(1, u + 0.01))
    if u >= 0.99:
        b = a + V(0, 0, 1)
    return look_at(a, b)


def slide_profile(w, depth=0.9, thick=0.18, seg=10):
    """U-Rinne: Innenkante oben links -> Boden -> oben rechts, dann außen zurück (geschlossen)."""
    inner, outer = [], []
    r = w / 2
    for i in range(seg + 1):
        a = math.pi + math.pi * i / seg  # 180..360 Grad
        inner.append((math.cos(a) * r, depth + math.sin(a) * depth))
        outer.append((math.cos(a) * (r + thick), depth + math.sin(a) * (depth + thick)))
    return inner + list(reversed(outer))


def build_GiantSlide(mb):
    S = "Static"
    halfW = GS_LANES * GS_W / 2
    lane_cols = ["red", "orange", "yellow", "teal", "purple"]
    zt = GS_ZT
    # Fundament
    mb.box((halfW * 2 + 2, 0.3, 8), T(0, 0.15, zt - 3.5), m("concrete", "c9c4b8"), S, bevel=0.05)
    # Turm: 4 Stahlstützen + Fachwerk
    steel = m("metal", "f3f1ea")
    for x in (-halfW, halfW):
        for z in (zt - 6, zt - 1):
            mb.box((0.7, GS_TOP, 0.7), T(x, GS_TOP / 2, z), steel, S, bevel=0.06)
            mb.box((1.3, 0.3, 1.3), T(x, 0.3, z), m("metal", "darkgrey"), S, bevel=0.05)
    for h in range(4, int(GS_TOP) - 1, 5):
        for z in (zt - 6, zt - 1):
            mb.beam(V(-halfW, h, z), V(halfW, h, z), 0.3, 0.3, m("metal", "blue"), S)
            mb.beam(V(-halfW, h, z), V(halfW, h + 4.6, z), 0.22, 0.22, m("metal", "blue"), S)
        for x in (-halfW, halfW):
            mb.beam(V(x, h, zt - 6), V(x, h + 4.6, zt - 1), 0.22, 0.22, m("metal", "blue"), S)
            mb.beam(V(x, h, zt - 6), V(x, h, zt - 1), 0.3, 0.3, m("metal", "blue"), S)
    # Plattform aus Holzbohlen
    mb.box((halfW * 2 + 1, 0.5, 6), T(0, GS_TOP - 0.25, zt - 3.5), m("planks", "lightwood"), S, bevel=0.04)
    mb.box((halfW * 2 + 1.2, 0.35, 6.2), T(0, GS_TOP - 0.7, zt - 3.5), m("metal", "blue"), S, bevel=0.03)
    # Geländer hinten + seitlich
    railing(mb, [V(-halfW - 0.4, GS_TOP, zt - 0.6), V(-halfW - 0.4, GS_TOP, zt - 6.4), V(halfW + 0.4, GS_TOP, zt - 6.4), V(halfW + 0.4, GS_TOP, zt - 0.6)], h=1.2, color="white", kind="metal")
    # Startgatter zwischen den Bahnen
    for i in range(GS_LANES + 1):
        x = -halfW + i * GS_W
        mb.box((0.25, 1.1, 0.25), T(x, GS_TOP + 0.55, zt - 0.4), m("paint", "white"), S, bevel=0.04)
    # Zeltdach: 5 bunte Streifen, Masten
    for i in range(GS_LANES):
        x = gs_lane_x(i + 1)
        c = lane_cols[i]
        mb.box((GS_W, 0.18, 6.6), T(x, GS_TOP + 5.5, zt - 3.2) @ RX(math.radians(12)), m("fabric", c), S, bevel=0.03)
        mb.box((GS_W, 0.5, 0.1), T(x, GS_TOP + 4.95, zt - 0.05) @ RX(math.radians(12)), m("fabric", "white" if i % 2 else c), S, bevel=0.02)
    for x in (-halfW, halfW):
        for z in (zt - 0.6, zt - 6.2):
            mb.cyl(0.3, 6.6 if z > zt - 1 else 5.0, T(x, GS_TOP + (3.3 if z > zt - 1 else 2.5), z), m("metal", "white"), S, seg=10)
    bulbs_line(mb, V(-halfW, GS_TOP + 5.0, zt - 0.1), V(halfW, GS_TOP + 5.0, zt - 0.1), 12, colors=("yellow", "red", "teal"))
    # Schild (Platzhalter 10 x 2 x 0.3 bei (0, top+7.5, zt-3))
    mb.box((10, 2, 0.22), T(0, GS_TOP + 7.5, zt - 3), m("paint", "pink"), S, bevel=0.04)
    for dy in (-1.08, 1.08):
        mb.box((10.5, 0.18, 0.34), T(0, GS_TOP + 7.5 + dy, zt - 3), m("paint", "gold"), S, bevel=0.03)
    for dx in (-5.15, 5.15):
        mb.box((0.18, 2.3, 0.34), T(dx, GS_TOP + 7.5, zt - 3), m("paint", "gold"), S, bevel=0.03)
    for x in (-4, 4):
        mb.cyl(0.2, 1.4, T(x, GS_TOP + 6.0, zt - 3), m("metal", "white"), S, seg=8)
    # Leiter hinten (wie Platzhalter bei x = halfW-2, z = zt-7)
    lx, lz = halfW - 2, zt - 6.6
    for x in (lx - 1.2, lx + 1.2):
        mb.box((0.2, GS_TOP + 1.2, 0.25), T(x, (GS_TOP + 1.2) / 2, lz), m("metal", "steel"), S, bevel=0.03)
    h = 1.0
    while h < GS_TOP:
        mb.cyl(0.16, 2.4, T(lx, h, lz) @ RZ(math.pi / 2), m("metal", "steel"), S, seg=8, bevel=0)
        h += 1.0
    # Bahnen: glänzende Rinnen + Stützen
    samples = 64
    for lane in range(1, GS_LANES + 1):
        pts = [gs_point(lane, k / samples) for k in range(samples + 1)]
        pts = [p + V(0, -0.85, 0) for p in pts]
        mb.sweep(pts, slide_profile(GS_W - 0.5, depth=0.9, thick=0.16), m("paint", lane_cols[lane - 1]), S)
        # Rand-Wulst links/rechts
        for side in (-1, 1):
            mb.tube([p + V(side * (GS_W / 2 - 0.08), 0.06, 0) for p in pts], 0.14, m("paint", "white"), S, seg=6)
        # Stützen
        for k in range(3, samples - 1, 7):
            p = gs_point(lane, k / samples)
            if p.y > 2.4:
                mb.cyl(0.35, p.y - 0.9, T(p.x, (p.y - 0.9) / 2, p.z), m("metal", "steel"), S, seg=10)
                mb.box((GS_W - 0.6, 0.25, 0.4), T(p.x, p.y - 0.95, p.z), m("metal", "steel"), S, bevel=0.03)
                mb.cyl(0.8, 0.25, T(p.x, 0.12, p.z), m("concrete", "c9c4b8"), S, seg=10)
        # Rutschmatte (Jutesack) am Start
        cf = gs_cframe(lane, 0)
        g = "Mat%d" % lane
        mb.box((2.4, 0.22, 3.4), cf @ T(0, -0.1, 0), m("fabric", "d9b77a"), g, bevel=0.1)
        mb.box((2.2, 0.08, 0.5), cf @ T(0, 0.04, -1.5), m("fabric", lane_cols[lane - 1]), g, bevel=0.03)
        mb.tube([cf @ V(-0.9, 0.1, -1.6), cf @ V(-0.6, 0.35, -1.85), cf @ V(0.6, 0.35, -1.85), cf @ V(0.9, 0.1, -1.6)], 0.06, m("fabric", "brown"), g, seg=5)
    # Landekissen
    mb.box((halfW * 2, 0.8, 4), T(0, 0.5, GS_ZB + 2.5), m("fabric", "blue"), S, bevel=0.3, segments=3)
    for i in range(5):
        mb.box((halfW * 2 / 5 - 0.2, 0.1, 3.8), T(gs_lane_x(i + 1), 0.92, GS_ZB + 2.5), m("fabric", "4f9be8" if i % 2 else "2f7fd8"), S, bevel=0.04)
    # Blumen am Turm
    for i, x in enumerate((-halfW - 1.2, halfW + 1.2)):
        bush(mb, V(x, 0, zt - 3.5), 1.6, 300 + i)
    entrance_post(mb, halfW - 1.5, GS_ZB + 4.5, "pink", roof_color="blue")


# ---------------------------------------------------------------------------
# Hausmeister-Häuschen (2 x 2)
# ---------------------------------------------------------------------------
def build_JanitorHut(mb):
    S = "Static"
    mb.box((7, 0.4, 7), T(0, 0.2, 0), m("concrete", "d8d2c4"), S, bevel=0.05)
    # Hütte mit Holzverschalung
    mb.box((5.6, 4.2, 4.6), T(0, 2.5, -0.6), m("planksV", "2fb3a8"), S, bevel=0.05)
    for x in (-2.8, 2.8):
        for z in (-2.9, 1.7):
            mb.box((0.3, 4.4, 0.3), T(x, 2.6, z), m("paint", "white"), S, bevel=0.04)
    mb.box((5.9, 0.25, 4.9), T(0, 0.55, -0.6), m("stone", "darkstone"), S, bevel=0.04)
    # Pultdach mit Dachrinne
    mb.box((6.4, 0.3, 5.6), T(0, 4.9, -0.6) @ RX(math.radians(-10)), m("shingles", "orange"), S, bevel=0.04)
    mb.cyl(0.25, 6.4, T(0, 4.35, 2.2) @ RZ(math.pi / 2), m("metal", "steel"), S, seg=8)
    # Tür mit Fenster und Klinke
    mb.box((1.6, 3, 0.2), T(-1.2, 1.9, 1.75), m("planksV", "wood"), S, bevel=0.04)
    mb.box((1.9, 0.18, 0.3), T(-1.2, 3.45, 1.78), m("paint", "white"), S, bevel=0.03)
    mb.sphere(0.18, T(-0.65, 1.9, 1.9), m("metal", "brass"), S, seg=8, rings=5)
    mb.box((0.8, 0.6, 0.06), T(-1.2, 2.7, 1.87), m("glass", "c8ebff"), S, bevel=0.01)
    # Fenster mit Rahmen + Blumenkasten
    mb.box((1.4, 1.2, 0.08), T(1.4, 2.8, 1.72), m("glass", "c8ebff"), S, bevel=0.01)
    for dy in (-0.68, 0.68):
        mb.box((1.7, 0.16, 0.2), T(1.4, 2.8 + dy, 1.75), m("paint", "white"), S, bevel=0.03)
    for dx in (-0.78, 0.78):
        mb.box((0.16, 1.5, 0.2), T(1.4 + dx, 2.8, 1.75), m("paint", "white"), S, bevel=0.03)
    mb.box((1.7, 0.4, 0.45), T(1.4, 2.0, 1.95), m("planks", "darkwood"), S, bevel=0.04)
    for k, c in enumerate(("red", "yellow", "pink")):
        flower(mb, V(1.0 + k * 0.4, 2.2, 1.95), c, s=0.6)
    # Schild (Platzhalter "Sign" 3 x 0.9 bei (0, 4.1, 1.75))
    mb.box((3, 0.9, 0.12), T(0, 4.1, 1.8), m("paint", "white"), S, bevel=0.03)
    # Besen an der Wand
    mb.cyl(0.14, 3.6, T(2.4, 2.2, 2.2) @ RZ(math.radians(-8)), m("wood", "lightwood"), S, seg=8)
    mb.box((1.0, 0.5, 0.35), T(2.66, 0.55, 2.2), m("fabric", "yellow"), S, bevel=0.08)
    # Mülltonnen mit Deckel
    for i, (x, c) in enumerate(((-3.0, "green"), (-2.0, "blue"))):
        mb.cyl(1.0, 1.4, T(x, 0.9, 2.6), m("rubber", c), S, seg=16, d2=1.15)
        mb.cyl(1.25, 0.2, T(x, 1.7, 2.6), m("rubber", "darkgreen" if c == "green" else "navy"), S, seg=16)
    # Eimer
    mb.cyl(0.6, 0.6, T(2.0, 0.7, -3.3), m("metal", "steel"), S, seg=12, d2=0.75)


# ---------------------------------------------------------------------------
# Café (2 x 2) – Standard-Kiosk wie die anderen Stände, Kaffeetasse auf dem Dach
# ---------------------------------------------------------------------------
def build_Cafe(mb):
    from buildings import ROOF_PROP, kiosk
    kiosk(mb, "f4e6d4", "6b3e26", "6b3e26", roof="shingles", roof_color="6b3e26", siding="planksV")
    S = "Static"
    x, y, z = ROOF_PROP
    # Große Kaffeetasse mit Untertasse, Schaumhaube und Dampf
    mb.cyl(3.0, 0.25, T(x, y + 0.12, z), m("paint", "fffaf2"), S, seg=24, d2=2.6)
    mb.lathe([(0, 0.2), (1.0, 0.2), (1.25, 0.6), (1.4, 2.0), (1.3, 2.0), (1.15, 0.7), (0, 0.7)], T(x, y, z), m("paint", "fffaf2"), S, seg=24)
    mb.cyl(2.55, 0.12, T(x, y + 1.85, z), m("paint", "8a5a3a"), S, seg=24)
    mb.torus(0.5, 0.13, T(x + 1.55, y + 1.2, z) @ RX(math.pi / 2), m("paint", "fffaf2"), S, seg=14, segr=6)
    # Herz im Milchschaum
    for dx in (-0.18, 0.18):
        mb.cyl(0.42, 0.04, T(x + dx, y + 1.93, z - 0.1), m("paint", "f3e2c8"), S, seg=12)
    mb.prism([(-0.38, -0.05), (0.38, -0.05), (0, 0.45)], 0.04, T(x, y + 1.93, z + 0.12), m("paint", "f3e2c8"), S)
    for i, dx in enumerate((-0.5, 0.1, 0.6)):
        mb.tube([V(x + dx, y + 2.1, z), V(x + dx + 0.25, y + 2.7, z), V(x + dx - 0.2, y + 3.3, z), V(x + dx + 0.1, y + 3.9, z)], 0.09, m("glass", "ffffff"), S, seg=6)
    # Theke: Siebträger-Maschine, Tassen, Kuchenvitrine
    mb.box((1.3, 0.9, 0.7), T(-1.9, 3.75, 1.4), m("metal", "chrome"), S, bevel=0.08)
    mb.box((1.1, 0.15, 0.5), T(-1.9, 4.27, 1.4), m("metal", "b23a2a"), S, bevel=0.04)
    for k in range(2):
        mb.cyl(0.14, 0.3, T(-2.2 + k * 0.6, 3.25, 1.55), m("metal", "black"), S, seg=8)
        mb.cyl(0.3, 0.25, T(-2.2 + k * 0.6, 3.42, 1.72), m("paint", "fffaf2"), S, seg=10)
    mb.box((1.6, 0.8, 0.8), T(0.9, 3.7, 1.35), m("glass", "eaf6ff"), S, bevel=0.04)
    for k, c in enumerate(("e8a2b8", "6b3e26", "f5c63c")):
        mb.cyl(0.42, 0.3, T(0.4 + k * 0.5, 3.5, 1.35), m("paint", c), S, seg=12)
    # Terrasse vorne: 2 Bistrotische mit Stühlen und Sonnenschirm
    for i, tx in enumerate((-2.2, 2.2)):
        tz = 3.0
        mb.cyl(1.0, 0.08, T(tx, 1.3, tz), m("marble", "f4f1ea"), S, seg=16)
        mb.cyl(0.12, 1.25, T(tx, 0.65, tz), m("metal", "black"), S, seg=8)
        mb.cyl(0.6, 0.06, T(tx, 0.05, tz), m("metal", "black"), S, seg=12)
        for sx in (-0.85, 0.85):
            mb.cyl(0.6, 0.08, T(tx + sx, 0.85, tz), m("wood", "lightwood"), S, seg=12)
            for lx in (-0.18, 0.18):
                mb.cyl(0.07, 0.85, T(tx + sx + lx, 0.42, tz), m("metal", "black"), S, seg=6, bevel=0)
            mb.box((0.08, 0.7, 0.55), T(tx + sx * 1.3, 1.25, tz), m("metal", "black"), S, bevel=0.02)
        mb.cyl(0.1, 2.4, T(tx, 2.4, tz), m("metal", "white"), S, seg=8)
        mb.cyl(2.6, 0.6, T(tx, 3.7, tz), m("fabric", "fffaf2" if i else "6b3e26"), S, seg=8, d2=0.2)



# ---------------------------------------------------------------------------
# Wasserrutsche (4 x 10) – SlideTrack "WaterSlide": 2 Schlangen-Bahnen ins Becken
# ---------------------------------------------------------------------------
WS = dict(lanes=2, width=6.0, top=18.0, zt=-15.0, zb=11.0, poolZ=15.5)


def ws_point(lane, u):
    u = clamp(u, 0, 1)
    z = WS["zt"] + (WS["zb"] - WS["zt"]) * u
    x = (lane - (WS["lanes"] + 1) / 2) * WS["width"]
    env = clamp(u / 0.12, 0, 1) * clamp((1 - u) / 0.15, 0, 1)
    x = x + math.sin((u - 0.12) / 0.73 * math.pi * 2.5) * 2.4 * env
    y = 1.6 + (WS["top"] - 1.6) * (1 - u) ** 1.3
    return V(x, max(1.6, y), z)


def ws_cframe(lane, u):
    a = ws_point(lane, u)
    b = ws_point(lane, min(1, u + 0.01))
    if u >= 0.99:
        b = a + V(0, 0, 1)
    return look_at(a, b)


def build_WaterSlide(mb):
    S = "Static"
    top, zt = WS["top"], WS["zt"]
    cols = ["teal", "yellow"]
    # Turm hinten: Plattform 14 x 5, Stützen bei x ±6.5, z zt-4.6 / zt-0.4
    mb.box((15, 0.3, 6.5), T(0, 0.15, zt - 2.5), m("concrete", "c9c4b8"), S, bevel=0.05)
    for x in (-6.5, 6.5):
        for z in (zt - 4.6, zt - 0.4):
            mb.cyl(0.8, top, T(x, top / 2, z), m("metal", "blue"), S, seg=12)
            mb.cyl(1.4, 0.3, T(x, 0.3, z), m("metal", "darkgrey"), S, seg=12)
    for h in range(3, int(top) - 1, 4):
        for z in (zt - 4.6, zt - 0.4):
            mb.beam(V(-6.5, h, z), V(6.5, h + 3.6, z), 0.22, 0.22, m("metal", "white"), S)
            mb.beam(V(-6.5, h, z), V(6.5, h, z), 0.26, 0.26, m("metal", "white"), S)
        for x in (-6.5, 6.5):
            mb.beam(V(x, h, zt - 4.6), V(x, h + 3.6, zt - 0.4), 0.22, 0.22, m("metal", "white"), S)
    mb.box((14, 0.5, 5), T(0, top - 0.25, zt - 2.5), m("planks", "lightwood"), S, bevel=0.04)
    mb.box((14.2, 0.4, 5.2), T(0, top - 0.7, zt - 2.5), m("metal", "blue"), S, bevel=0.03)
    railing(mb, [V(-7, top, zt - 0.2), V(-7, top, zt - 4.9), V(7, top, zt - 4.9), V(7, top, zt - 0.2)], h=1.1, color="white", kind="metal")
    # Sonnendach: 4 Streifen teal/weiß, Pfosten
    for i in range(4):
        mb.box((3.5, 0.18, 5.4), T(-5.25 + i * 3.5, top + 4.5, zt - 2.5), m("fabric", "teal" if i % 2 == 0 else "white"), S, bevel=0.03)
        mb.box((3.5, 0.5, 0.08), T(-5.25 + i * 3.5, top + 4.15, zt + 0.2), m("fabric", "white" if i % 2 == 0 else "teal"), S, bevel=0.02)
    for x in (-6.8, 6.8):
        for z in (zt - 0.4, zt - 4.6):
            mb.cyl(0.25, 4.4, T(x, top + 2.3, z), m("metal", "white"), S, seg=8)
    # Schild (Platzhalter 8 x 1.6 bei (0, top+6, zt-2.5))
    mb.box((8, 1.6, 0.22), T(0, top + 6, zt - 2.5), m("paint", "blue"), S, bevel=0.04)
    for dy in (-0.88, 0.88):
        mb.box((8.5, 0.16, 0.34), T(0, top + 6 + dy, zt - 2.5), m("paint", "white"), S, bevel=0.03)
    for x in (-3, 3):
        mb.cyl(0.18, 1.4, T(x, top + 5.0, zt - 2.5), m("metal", "white"), S, seg=8)
    # Leiter hinten
    lx, lz = 4.5, zt - 4.9
    for x in (lx - 1.0, lx + 1.0):
        mb.box((0.18, top + 1.1, 0.22), T(x, (top + 1.1) / 2, lz), m("metal", "steel"), S, bevel=0.03)
    h = 1.0
    while h < top:
        mb.cyl(0.14, 2.0, T(lx, h, lz) @ RZ(math.pi / 2), m("metal", "steel"), S, seg=8, bevel=0)
        h += 1.0
    # Bahnen: tiefe Halbröhren mit Wasserfilm und Stützen
    samples = 72
    for lane in (1, 2):
        pts = [ws_point(lane, k / samples) + V(0, -0.9, 0) for k in range(samples + 1)]
        mb.sweep(pts, slide_profile(3.0, depth=1.2, thick=0.18, seg=12), m("paint", cols[lane - 1]), S)
        for side in (-1, 1):
            mb.tube([p + V(side * 1.55, 1.25, 0) for p in pts], 0.12, m("paint", "white"), S, seg=6)
        mb.sweep([p + V(0, 0.16, 0) for p in pts], [(-0.9, 0.0), (0.9, 0.0), (0.9, 0.06), (-0.9, 0.06)], m("water", "6cc4f5"), S)
        for k in range(4, samples - 2, 6):
            pnt = ws_point(lane, k / samples)
            if pnt.y > 3:
                mb.cyl(0.45, pnt.y - 1.0, T(pnt.x, (pnt.y - 1.0) / 2, pnt.z), m("metal", "white"), S, seg=10)
                mb.cyl(0.9, 0.25, T(pnt.x, 0.12, pnt.z), m("concrete", "c9c4b8"), S, seg=10)
                mb.box((3.2, 0.25, 0.4), T(pnt.x, pnt.y - 1.05, pnt.z), m("metal", "white"), S, bevel=0.03)
        # Schwimmreifen (bewegt sich) am Start
        cf = ws_cframe(lane, 0)
        g = "Mat%d" % lane
        mb.torus(1.0, 0.42, cf @ T(0, -0.1, 0), m("rubber", "red" if lane == 1 else "orange"), g, seg=24, segr=10)
        mb.cyl(1.4, 0.12, cf @ T(0, -0.25, 0), m("rubber", "darkgrey"), g, seg=16)
        for k in range(4):
            a = k * math.pi / 2 + math.pi / 4
            mb.box((0.12, 0.3, 0.6), cf @ RY(a) @ T(0, 0.3, 1.0), m("rubber", "black"), g, bevel=0.04)
    # Becken vorne: Fliesenrand + Wasser
    pz = WS["poolZ"]
    mb.box((12.6, 0.4, 9), T(0, 0.2, pz), m("tiles", "e8f4f8"), S, bevel=0.04)
    mb.box((11.6, 0.08, 8), T(0, 1.15, pz), m("water", "4aa8e8"), S, bevel=0.0)
    for side in (-1, 1):
        mb.box((0.6, 1.6, 9), T(side * 6.1, 0.8, pz), m("tiles", "ffffff"), S, bevel=0.06)
    mb.box((12.6, 1.6, 0.6), T(0, 0.8, pz + 4.3), m("tiles", "ffffff"), S, bevel=0.06)
    mb.box((12.8, 0.15, 0.8), T(0, 1.65, pz + 4.3), m("stone", "stone"), S, bevel=0.03)
    for side in (-1, 1):
        mb.box((0.8, 0.15, 9.2), T(side * 6.1, 1.65, pz), m("stone", "stone"), S, bevel=0.03)
    # Badeleiter + Schwimmnudel-Deko
    for dx in (-0.4, 0.4):
        mb.tube([V(-4 + dx, 0.6, pz + 3.9), V(-4 + dx, 2.1, pz + 3.9), V(-4 + dx, 2.3, pz + 4.4), V(-4 + dx, 1.8, pz + 4.6)], 0.07, m("metal", "chrome"), S, seg=6)
    for i, c in enumerate(("pink", "lime", "orange")):
        mb.cyl(0.25, 3.0, T(2 + i * 0.6, 1.25, pz + 1.5 + i * 0.7) @ RZ(math.pi / 2) @ RX(0.3 * i), m("rubber", c), S, seg=8)
    # Palmen-Deko neben dem Becken
    for x in (-7.2, 7.2):
        bush(mb, V(x, 0, pz - 6), 1.5, 410 + int(x))
    entrance_post(mb, 6.8, 19.2, "teal", roof_color="blue")


# ---------------------------------------------------------------------------
# Wildwasserbahn (10 x 12) – FlumeTrack.lua: geschlossene Schleife, Boote Boat1..3
# ---------------------------------------------------------------------------
FLUME_CONTROL = [
    (-12, 1.5, 18), (-15, 1.5, 8), (-15, 1.5, -4), (-14, 4, -12), (-9, 10, -18), (0, 13, -19),
    (9, 13, -18), (14, 12.5, -12), (15, 11, -6), (15, 5, 2), (15, 1.5, 9), (12, 1.5, 17), (4, 1.5, 20), (-5, 1.5, 20),
]
FLUME_SPLASH = 11
FLUME_BOATS, FLUME_SPACING = 3, 8


def _catmull(p0, p1, p2, p3, t):
    t2, t3 = t * t, t * t * t
    return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2 + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)


def flume_samples():
    pts = [V(*p) for p in FLUME_CONTROL]
    n = len(pts)
    out = []
    dist = 0.0
    prev = None
    for i in range(n):
        p0, p1, p2, p3 = pts[(i - 1) % n], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        for k in range(12):
            p = _catmull(p0, p1, p2, p3, k / 12)
            if prev is not None:
                dist += (p - prev).length
            out.append((p, dist, i + 1))
            prev = p
    total = dist + (out[0][0] - prev).length
    return out, total


def flume_at(s):
    lst, total = flume_samples()
    s = s % total
    lo, hi = 0, len(lst) - 1
    while hi - lo > 1:
        mid = (lo + hi) // 2
        if lst[mid][1] <= s:
            lo = mid
        else:
            hi = mid
    a = lst[lo]
    b = lst[lo + 1] if lo + 1 < len(lst) else (lst[0][0], total, 1)
    f = (s - a[1]) / max(0.001, b[1] - a[1])
    pos = a[0].lerp(b[0], f)
    d = b[0] - a[0]
    if d.length < 0.001:
        d = V(0, 0, -1)
    return pos, d.normalized()


def flume_cframe(s):
    pos, d = flume_at(s)
    return look_at(pos, pos + d)


def log_boat(mb, cf, g):
    wood = m("bark", "7a4f30")
    # ausgehöhlter Baumstamm entlang lokaler Z-Achse, Mitte auf Wasserhöhe
    mb.lathe([(0, -3.0), (0.9, -2.9), (1.4, -2.5), (1.6, -1.6), (1.6, 1.8), (1.45, 2.7), (1.0, 3.0), (0, 3.05)],
             cf @ RX(math.pi / 2), wood, g, seg=16)
    mb.box((2.5, 0.2, 4.8), cf @ T(0, 0.95, 0), m("planks", "lightwood"), g, bevel=0.04)
    mb.box((2.7, 0.3, 5.2), cf @ T(0, 1.05, 0.05), m("wood", "darkwood"), g, bevel=0.05)
    # Bug als Baumstumpf mit Jahresringen
    mb.cyl(2.6, 0.15, cf @ T(0, 0, -3.02) @ RX(math.pi / 2), m("wood", "d8b07a"), g, seg=16)
    for r in (0.6, 1.0):
        mb.torus(r, 0.04, cf @ T(0, 0, -3.1) @ RX(math.pi / 2), m("wood", "9a6a3e"), g, seg=16, segr=4)
    # Sitzbänke + Haltegriffe
    for z in (-1.0, 1.2):
        mb.box((2.3, 0.35, 0.9), cf @ T(0, 1.25, z), m("rubber", "red"), g, bevel=0.1)
        mb.box((2.3, 0.9, 0.2), cf @ T(0, 1.7, z + 0.55), m("rubber", "red"), g, bevel=0.08)
        mb.tube([cf @ V(-0.9, 1.6, z - 0.6), cf @ V(-0.9, 2.0, z - 0.6), cf @ V(0.9, 2.0, z - 0.6), cf @ V(0.9, 1.6, z - 0.6)], 0.06, m("metal", "chrome"), g, seg=6)
    # Moos-Flecken
    mb.blob(0.7, cf @ T(1.2, 0.8, 1.6), m("leaves", "5f8f3a"), g, subdiv=1, noise=0.2, seed=7)


def build_LogFlume(mb):
    S = "Static"
    lst, total = flume_samples()
    pts = [p for (p, _, _) in lst] + [lst[0][0]]
    # Kanal: Holzrinne mit Wasser (Wasser-Oberkante 0.3 unter Bootsmitte)
    trough = [(-2.5, -1.1), (2.5, -1.1), (2.5, 0.6), (2.1, 0.6), (2.1, -0.75), (-2.1, -0.75), (-2.1, 0.6), (-2.5, 0.6)]
    mb.sweep(pts, trough, m("planks", "8a5a36"), S, caps=False)
    mb.sweep(pts, [(-2.1, -0.4), (2.1, -0.4), (2.1, -0.3), (-2.1, -0.3)], m("water", "3f9fe0"), S, caps=False)
    # Holzlatten-Bänder am Rand
    for side in (-1, 1):
        mb.tube([p + V(0, 0.65, 0) + (V(side * 2.3, 0, 0)) for p in pts], 0.12, m("wood", "darkwood"), S, seg=5)
    # Lift: Kettenband in der Rinne
    lift = [p for p in pts if p.y > 2 and p.z < -4 and p.x < 10]
    for k in range(0, len(lift) - 1):
        a, b = lift[k], lift[k + 1]
        if b.y > a.y + 0.05:
            mb.beam(a + V(0, -0.65, 0), b + V(0, -0.65, 0), 1.0, 0.12, m("metal", "darkgrey"), S)
    # Holzstützen unter erhöhten Stellen (Fachwerk-Böcke)
    for k in range(0, len(lst), 3):
        p = lst[k][0]
        if p.y > 2.6:
            for side in (-1, 1):
                mb.box((0.45, p.y - 1.1, 0.45), T(p.x + side * 1.9, (p.y - 1.1) / 2, p.z), m("wood", "6e4528"), S, bevel=0.04)
            mb.box((4.4, 0.35, 0.45), T(p.x, p.y - 1.3, p.z), m("wood", "6e4528"), S, bevel=0.04)
            if p.y > 5:
                mb.beam(V(p.x - 1.9, 0.4, p.z), V(p.x + 1.9, p.y - 1.4, p.z), 0.25, 0.25, m("wood", "6e4528"), S)
    # Felsenberg unter dem Lift (wie Platzhalter)
    for i, (x, z, d) in enumerate(((-6, -16, 9), (2, -17, 11), (10, -15, 9), (-12, -10, 6), (15, -8, 8))):
        mb.blob(d, T(x, d / 2 - 1, z), m("rock", "8c8378"), S, subdiv=2, noise=0.22, seed=500 + i)
        mb.blob(d * 0.55, T(x + d * 0.25, d * 0.62 - 1, z + 1), m("rock", "9a9186"), S, subdiv=2, noise=0.25, seed=520 + i)
    mb.blob(6, T(0, 7, -21), m("leaves", "3f9b46"), S, subdiv=2, noise=0.2, seed=540)
    mb.blob(5, T(-17, 3, -18), m("leaves", "2c6b34"), S, subdiv=2, noise=0.2, seed=541)
    # Tannen auf dem Berg
    for i, (x, z, hgt) in enumerate(((-17, -14, 7), (17, -16, 8), (-3, -21, 6), (12, -21, 7))):
        mb.cyl(0.6, 2, T(x, 1, z), m("bark", "6e4528"), S, seg=8)
        for k in range(3):
            mb.cyl(3.4 - k * 0.9, 2.2, T(x, 2.6 + k * 1.6, z), m("leaves", "2c6b34"), S, seg=10, d2=0.4)
    # Kleiner Wasserfall neben der Abfahrt
    mb.box((1.6, 6, 0.3), T(18.2, 3.5, -2) @ RY(0.2), m("water", "8fd0f5"), S, bevel=0.1)
    rocks = [V(18, 0.8, -1), V(18.6, 2.2, -2.4)]
    for i, rp in enumerate(rocks):
        mb.blob(2.2, T(*rp), m("rock", "7f776d"), S, subdiv=1, noise=0.25, seed=560 + i)
    # Platsch-Becken: Gischt-Steine
    sp = V(*FLUME_CONTROL[FLUME_SPLASH - 1])
    for i in range(5):
        a = i * 1.2
        mb.blob(1.3, T(sp.x + math.cos(a) * 3.4, 0.5, sp.z + math.sin(a) * 3.4), m("rock", "8c8378"), S, subdiv=1, noise=0.25, seed=580 + i)
    # Station: Holzsteg + Blockhaus-Dach
    mb.box((4, 1, 12), T(-8, 0.9, 16), m("planks", "b07a4a"), S, bevel=0.05)
    for z in (10.5, 21.5):
        for x in (-7.5, -12.5):
            mb.box((0.5, 5.2, 0.5), T(x, 3.5, z), m("bark", "6e4528"), S, bevel=0.06)
    for side in (-1, 1):
        mb.box((3.8, 0.3, 13.2), T(-10 + side * 1.75, 6.25, 16) @ RZ(side * -0.45), m("shingles", "9e1f27"), S, bevel=0.04)
    mb.box((0.4, 0.4, 13.4), T(-10, 7.05, 16), m("wood", "darkwood"), S, bevel=0.05)
    railing(mb, [V(-6.1, 1.4, 10.2), V(-6.1, 1.4, 21.8)], h=1.0, color="darkwood", kind="wood", post_every=2.0)
    # Schild hinten am Berg (Platzhalter 10 x 2 bei (0, 17, -19))
    mb.box((10, 2, 0.22), T(0, 17, -19), m("planks", "7a4f30"), S, bevel=0.05)
    for x in (-4, 4):
        mb.box((0.4, 4, 0.4), T(x, 15, -19.3), m("bark", "6e4528"), S, bevel=0.05)
    # Boote
    for k in range(1, FLUME_BOATS + 1):
        log_boat(mb, flume_cframe(-(k - 1) * FLUME_SPACING), "Boat%d" % k)
    entrance_post(mb, -5.5, 22.5, "brown", roof_color="darkgreen")


# ---------------------------------------------------------------------------
# Restaurant (5 x 5) – begehbar, Tür vorne Mitte, 4 Tische mit je 2 Stühlen (DineSeat)
# ---------------------------------------------------------------------------
def _wall_x(mb, x, z0, z1, y0, y1, holes, mat, th=0.5):
    """Wand in der YZ-Ebene bei x mit rechteckigen Öffnungen [(zc, w, yc, h)]."""
    zs = sorted([z0, z1] + [hz - hw / 2 for (hz, hw, _, _) in holes] + [hz + hw / 2 for (hz, hw, _, _) in holes])
    for a, b in zip(zs[:-1], zs[1:]):
        if b - a < 1e-3:
            continue
        mid = (a + b) / 2
        hole = next((hl for hl in holes if abs(hl[0] - mid) < hl[1] / 2), None)
        if hole is None:
            mb.box((th, y1 - y0, b - a), T(x, (y0 + y1) / 2, mid), mat, "Static", bevel=0.02)
        else:
            _, _, yc, h = hole
            if yc - h / 2 > y0:
                mb.box((th, yc - h / 2 - y0, b - a), T(x, (y0 + yc - h / 2) / 2, mid), mat, "Static", bevel=0.02)
            if yc + h / 2 < y1:
                mb.box((th, y1 - yc - h / 2, b - a), T(x, (yc + h / 2 + y1) / 2, mid), mat, "Static", bevel=0.02)


def _window(mb, cf, w, h, frame="white"):
    mb.box((w, h, 0.08), cf, m("glass", "cfeeff"), "Static", bevel=0.01)
    for dy in (-h / 2, h / 2):
        mb.box((w + 0.3, 0.2, 0.7), cf @ T(0, dy, 0), m("paint", frame), "Static", bevel=0.03)
    for dx in (-w / 2, 0, w / 2):
        mb.box((0.16 if dx == 0 else 0.2, h, 0.62 if dx else 0.2), cf @ T(dx, 0, 0), m("paint", frame), "Static", bevel=0.03)
    mb.box((w + 0.5, 0.18, 0.5), cf @ T(0, -h / 2 - 0.15, 0.25), m("stone", "stone"), "Static", bevel=0.03)


def build_Restaurant(mb):
    S = "Static"
    h = 7.0
    stucco = m("paint", "fbe3c4")
    brick = m("brick", "b85a3c")
    # Boden: Holzdielen innen, Stein-Sockel außen
    mb.box((20.4, 0.25, 20.4), T(0, 0.12, 0), m("stone", "darkstone"), S, bevel=0.04)
    mb.box((19.0, 0.4, 19.0), T(0, 0.2, 0), m("planks", "b07a4a"), S, bevel=0.02)
    # Seitenwände mit Fenstern (z -3 und 4, 3.2 breit, y 2.8..5.2)
    for x in (-9.55, 9.55):
        _wall_x(mb, x, -9.8, 9.8, 0.4, h + 0.4, [(-3, 3.2, 4, 2.4), (4, 3.2, 4, 2.4)], stucco)
        mb.box((0.62, 1.6, 19.8), T(x, 1.2, 0), brick, S, bevel=0.03)
        for z in (-3, 4):
            _window(mb, T(x, 4, z) @ RY(math.pi / 2), 3.2, 2.4)
    # Rückwand
    mb.box((19.6, h, 0.5), T(0, h / 2 + 0.4, -9.55), stucco, S, bevel=0.02)
    mb.box((19.8, 1.6, 0.62), T(0, 1.2, -9.55), brick, S, bevel=0.03)
    # Vorderwand: Tür Mitte (x -2.2..2.2, bis y 5.4), Fenster bei x ±6 (4 breit, y 2.7..5.3)
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 2.2, sx * 9.8))
        # Stücke links/rechts vom Fenster
        for a, b in ((x0, sx * 6 - 2 if sx > 0 else sx * 6 - 2), ):
            pass
        segs = [(min(sx * 2.2, sx * 4), max(sx * 2.2, sx * 4)), (min(sx * 8, sx * 9.8), max(sx * 8, sx * 9.8))]
        for a, b in segs:
            mb.box((b - a, h, 0.5), T((a + b) / 2, h / 2 + 0.4, 9.55), stucco, S, bevel=0.02)
        mb.box((4, 2.3, 0.5), T(sx * 6, 1.55, 9.55), stucco, S, bevel=0.02)
        mb.box((4, h + 0.4 - 5.3, 0.5), T(sx * 6, (5.3 + h + 0.4) / 2, 9.55), stucco, S, bevel=0.02)
        mb.box((7.6, 1.6, 0.62), T(sx * 6, 1.2, 9.55), brick, S, bevel=0.03)
        _window(mb, T(sx * 6, 4, 9.55), 4, 2.6)
        # Blumenkasten
        mb.box((4.2, 0.5, 0.6), T(sx * 6, 2.3, 10.1), m("planks", "darkwood"), S, bevel=0.04)
        for k, c in enumerate(("red", "pink", "yellow", "red", "purple")):
            flower(mb, V(sx * 6 - 1.6 + k * 0.8, 2.55, 10.1), c, s=0.6)
    mb.box((4.4, 2, 0.5), T(0, h - 0.6, 9.55), stucco, S, bevel=0.02)
    # Türrahmen + offene Doppeltür (Flügel nach innen geklappt)
    for x in (-2.3, 2.3):
        mb.box((0.3, 5.2, 0.7), T(x, 2.9, 9.55), m("paint", "6b3e26"), S, bevel=0.04)
    mb.box((4.9, 0.35, 0.7), T(0, 5.5, 9.55), m("paint", "6b3e26"), S, bevel=0.04)
    for sx in (-1, 1):
        mb.box((0.15, 4.8, 2.1), T(sx * 2.1, 2.9, 8.2), m("planksV", "6b3e26"), S, bevel=0.03)
        mb.box((0.06, 2.2, 1.4), T(sx * 2.0, 3.6, 8.2), m("glass", "cfeeff"), S, bevel=0.01)
    # Fußmatte
    mb.box((3.6, 0.05, 1.6), T(0, 0.43, 10.6), m("fabric", "9e1f27"), S, bevel=0.02)
    # Dach: flaches Dach mit Gesims und Ziegel-Attika
    mb.box((20.4, 0.6, 20.4), T(0, h + 0.7, 0), m("concrete", "d8d2c4"), S, bevel=0.06)
    mb.box((21.0, 0.35, 21.0), T(0, h + 0.3, 0), m("paint", "9e1f27"), S, bevel=0.06)
    for (sx, sz, w, d) in ((0, 10.2, 21, 0.5), (0, -10.2, 21, 0.5), (10.2, 0, 0.5, 20), (-10.2, 0, 0.5, 20)):
        mb.box((w, 0.9, d), T(sx, h + 1.4, sz), brick, S, bevel=0.04)
    # Markise vorne (8 Streifen rot/weiß, wie Platzhalter)
    for i in range(8):
        mb.box((2.5, 0.12, 3), T(-8.75 + i * 2.5, h - 0.2, 11) @ RX(math.radians(-18)), m("fabric", "red" if i % 2 == 0 else "white"), S, bevel=0.03)
    mb.cyl(0.18, 20.2, T(0, h - 0.66, 12.4) @ RZ(math.pi / 2), m("metal", "6b3e26"), S, seg=8)
    # Schild (Platzhalter 9 x 1.8 bei (0, h+2, 9.8))
    mb.box((9, 1.8, 0.22), T(0, h + 2, 9.9), m("paint", "red"), S, bevel=0.04)
    for dy in (-0.98, 0.98):
        mb.box((9.4, 0.16, 0.34), T(0, h + 2 + dy, 9.9), m("paint", "gold"), S, bevel=0.03)
    # Innen: Küche hinten mit Theke
    mb.box((12, 0.2, 3), T(0, 0.5, -7.6), m("tiles", "f3f1ea"), S, bevel=0.02)
    mb.box((12.4, 0.4, 1.6), T(0, 3.2, -5.6), m("marble", "f4f1ea"), S, bevel=0.05)
    mb.box((12, 2.8, 1.0), T(0, 1.8, -5.6), m("planksV", "6b3e26"), S, bevel=0.03)
    mb.box((12.2, 0.2, 1.1), T(0, 0.5, -5.6), m("metal", "gold"), S, bevel=0.02)
    # Herd, Dunstabzug, Pizzaofen, Regal mit Gläsern
    mb.box((3, 2.4, 1.2), T(-3.8, 1.6, -8.8), m("metal", "chrome"), S, bevel=0.06)
    for k in range(2):
        mb.cyl(0.9, 0.5, T(-4.4 + k * 1.2, 3.1, -8.8), m("metal", "darkgrey"), S, seg=12)
    mb.cyl(3.6, 1.2, T(-3.8, 6.2, -8.9), m("metal", "steel"), S, seg=4, d2=1.2)
    mb.lathe([(0, 0), (2.0, 0), (2.0, 0.6), (1.6, 1.8), (0.9, 2.6), (0.4, 3.0), (0, 3.05)], T(4.2, 0.6, -8.4), m("brick", "c4683f"), S, seg=20)
    mb.box((1.4, 1.0, 0.3), T(4.2, 1.5, -6.45), m("neon", "ff8a2c"), S, bevel=0.1)
    mb.box((10, 0.3, 0.8), T(0, 5, -9.1), m("wood", "lightwood"), S, bevel=0.04)
    for i in range(6):
        mb.cyl(0.45, 0.9, T(-3.0 + i * 1.2, 5.6, -9.1), m("glass", ["f5c63c", "8fcf4a", "d8343a", "efe3c6", "8a52c8", "2fb3a8"][i]), S, seg=10)
    # Tische + Stühle (Positionen wie Platzhalter, Sitze bleiben die Spiel-Sitze)
    for (tx, tz) in ((-5, -1), (5, -1), (-5, 5), (5, 5)):
        mb.cyl(3.2, 0.22, T(tx, 2.6, tz), m("wood", "6e4528"), S, seg=24)
        mb.cyl(3.0, 0.04, T(tx, 2.73, tz), m("fabric", "f3f1ea"), S, seg=24)
        mb.box((2.6, 0.05, 2.6), T(tx, 2.75, tz) @ RY(math.pi / 4), m("fabric", "d8343a"), S, bevel=0.0)
        mb.cyl(0.4, 2.2, T(tx, 1.4, tz), m("metal", "black"), S, seg=10)
        mb.cyl(1.4, 0.12, T(tx, 0.46, tz), m("metal", "black"), S, seg=14)
        # Gedeck + Kerze
        mb.cyl(0.25, 0.4, T(tx, 3.0, tz), m("glass", "fff4d8"), S, seg=8)
        mb.sphere(0.14, T(tx, 3.28, tz), m("neon", "ffcf6a"), S, seg=6, rings=4)
        for sd in (-1, 1):
            mb.cyl(0.8, 0.05, T(tx + sd * 0.95, 2.78, tz), m("paint", "ffffff"), S, seg=14)
            pos = V(tx + sd * 2.6, 1.5, tz)
            cf = look_at(pos, V(tx, 1.5, tz))
            mb.box((1.8, 0.3, 1.8), cf @ T(0, 0.02, 0), m("fabric", "c0392b"), S, bevel=0.12)
            mb.box((1.8, 0.12, 1.8), cf @ T(0, -0.18, 0), m("wood", "6e4528"), S, bevel=0.03)
            mb.box((1.8, 2.0, 0.22), cf @ T(0, 1.1, 0.82), m("wood", "6e4528"), S, bevel=0.05)
            mb.box((1.4, 1.2, 0.1), cf @ T(0, 1.2, 0.7), m("fabric", "c0392b"), S, bevel=0.04)
            for lx in (-0.7, 0.7):
                for lz in (-0.7, 0.7):
                    mb.box((0.2, 1.3, 0.2), cf @ T(lx, -0.85, lz), m("wood", "6e4528"), S, bevel=0.03)
    # Hängelampen (Licht kommt vom Spiel)
    for (lx, lz) in ((-5, 2), (5, 2)):
        mb.cyl(0.06, 1.0, T(lx, h - 0.1, lz), m("metal", "black"), S, seg=6, bevel=0)
        mb.lathe([(0.2, 0.0), (1.0, -0.6), (1.05, -0.7), (0, -0.7)], T(lx, h - 0.55, lz), m("metal", "2c6b34"), S, seg=16)
        mb.sphere(0.5, T(lx, h - 1.3, lz), m("neon", "ffe2a0"), S, seg=10, rings=6)
    # Pflanzen in den Ecken
    for (x, z) in ((-8.4, 8.4), (8.4, 8.4)):
        mb.cyl(1.0, 1.0, T(x, 0.9, z), m("paint", "f3f1ea"), S, seg=12, d2=0.8)
        bush(mb, V(x, 1.4, z), 1.3, 600 + int(x))


# ---------------------------------------------------------------------------
# Bowlingbahn (6 x 10) – 2 Bahnen; Pins/Kugeln als "Each"-Gruppen (an jedes Spiel-Teil geschweißt)
# ---------------------------------------------------------------------------
def build_BowlingAlley(mb):
    S = "Static"
    # Boden: Teppich mit Retro-Muster
    mb.box((23.6, 0.4, 39.6), T(0, 0.2, 0), m("fabric", "3a2a5c"), S, bevel=0.03)
    # Wände: Holzpaneele unten, Lila oben, Neonband
    for x in (-11.6, 11.6):
        mb.box((0.4, 6, 39.6), T(x, 3.4, 0), m("paint", "6a3fa0"), S, bevel=0.03)
        mb.box((0.5, 2.0, 39.6), T(x, 1.4, 0), m("planksV", "8a5a36"), S, bevel=0.03)
        mb.box((0.5, 0.35, 39.6), T(x, 6.5, 0), m("neon", "ef7fb4"), S, bevel=0.05)
    mb.box((23.6, 9, 0.4), T(0, 4.9, -19.6), m("paint", "232428"), S, bevel=0.03)
    # Dach mit Neonstreifen
    mb.box((24.4, 0.5, 35), T(0, 9.6, -2.5), m("metal", "4a2f7a"), S, bevel=0.05)
    for i in range(6):
        mb.box((24.0, 0.2, 0.5), T(0, 9.25, -18 + i * 5.5), m("neon", P[RAINBOW[i]]), S, bevel=0.05)
    # Stützen vorne
    for x in (-11.6, 11.6):
        for z in (10, 14.6):
            mb.box((0.6, 9.4, 0.6), T(x, 4.9, z), m("paint", "6a3fa0"), S, bevel=0.05)
    mb.box((24.2, 0.6, 0.6), T(0, 9.3, 14.6), m("paint", "6a3fa0"), S, bevel=0.05)
    for lane_x in (-5.5, 5.5):
        # Ahorn-Bahn mit Pfeilen und Punkten
        mb.box((4, 0.2, 30), T(lane_x, 0.5, -1.5), m("planks", "e6c08a"), S, bevel=0.01, uv_rot=True)
        for k in range(5):
            dx = (k - 2) * 0.7
            mb.prism([(-0.15, 0.35), (0.15, 0.35), (0, -0.25)], 0.02, T(lane_x + dx, 0.61, 6 - abs(k - 2) * 0.6), m("paint", "6b3e26"), S)
        for side in (-1, 1):
            # Rinnen (Halbrohre) + Bumper
            mb.sweep([V(lane_x + side * 2.4, 0.62, -16.5), V(lane_x + side * 2.4, 0.62, 13.5)], slide_profile(0.7, depth=0.3, thick=0.06, seg=6), m("metal", "steel"), S)
            mb.box((0.3, 0.8, 30), T(lane_x + side * 3, 0.8, -1.5), m("paint", "f3f1ea"), S, bevel=0.06)
        # Foullinie
        mb.box((4.6, 0.06, 0.2), T(lane_x, 0.62, 13), m("neon", "d8343a"), S, bevel=0.0)
        # Anlauf
        mb.box((4.6, 0.2, 4), T(lane_x, 0.5, 15.5), m("planks", "d4a870"), S, bevel=0.02)
        # Pin-Deck dunkler + Pinsetter-Haube (über den Pins, ab y 3.5)
        mb.box((4, 0.21, 4), T(lane_x, 0.505, -14.5), m("planks", "c99a60"), S, bevel=0.01)
        mb.box((6.2, 3.0, 4.6), T(lane_x, 5.0, -16.8), m("metal", "2c2c34"), S, bevel=0.08)
        mb.box((6.4, 0.9, 0.3), T(lane_x, 4.0, -14.4), m("neon", "2fb3a8" if lane_x < 0 else "ef7fb4"), S, bevel=0.06)
        mb.box((5.0, 2.2, 0.2), T(lane_x, 1.6, -18.6), m("rubber", "111111"), S, bevel=0.04)
        # Rahmen um die Anzeigetafel (Platzhalter 7 x 4 bei y 7, z -19.2)
        for dy in (-2.15, 2.15):
            mb.box((7.6, 0.3, 0.4), T(lane_x, 7 + dy, -19.25), m("metal", "chrome"), S, bevel=0.04)
        for dx in (-3.65, 3.65):
            mb.box((0.3, 4.6, 0.4), T(lane_x + dx, 7, -19.25), m("metal", "chrome"), S, bevel=0.04)
        # Startfeld (LaneStart) als Teppich-Markierung
        mb.box((4, 0.05, 3), T(lane_x, 0.62, 16.5), m("fabric", "f5c63c"), S, bevel=0.0)
    # Kugelrückgabe (Platzhalter 2 x 1.2 x 4 bei (0, 1, 16)) mit Kugeln
    mb.box((2, 1.0, 4), T(0, 0.9, 16), m("metal", "2c2c34"), S, bevel=0.15)
    mb.sweep([V(0, 1.35, 14.2), V(0, 1.35, 17.8)], slide_profile(1.3, depth=0.4, thick=0.08, seg=6), m("metal", "chrome"), S)
    mb.lathe([(0.9, 0), (1.0, 0.4), (0.9, 1.2), (0.6, 1.6), (0, 1.7)], T(0, 1.4, 14.2), m("metal", "6a3fa0"), S, seg=16)
    for k, c in enumerate(("2f7fd8", "ef7fb4", "8fcf4a")):
        mb.sphere(1.0, T(0, 1.75, 15.2 + k * 1.05), m("marble", c), S, seg=14, rings=10)
    # Sitzbänke (Platzhalter 4 x 1 x 1.6 bei (±8, 0.9, 18.6)) + Tische
    for x in (-8, 8):
        mb.box((4.2, 0.6, 1.6), T(x, 0.9, 18.6), m("rubber", "d8343a"), S, bevel=0.2)
        mb.box((4.2, 1.4, 0.4), T(x, 1.6, 19.3), m("rubber", "d8343a"), S, bevel=0.15)
        mb.box((4.4, 0.4, 1.8), T(x, 0.5, 18.6), m("metal", "chrome"), S, bevel=0.05)
    # Kugelregal an der Wand
    for sx in (-1, 1):
        mb.box((0.6, 0.2, 6), T(sx * 10.9, 1.6, 12), m("metal", "chrome"), S, bevel=0.03)
        for k in range(5):
            mb.sphere(1.0, T(sx * 10.9, 2.2, 9.6 + k * 1.2), m("marble", P[RAINBOW[(k + (sx > 0) * 3) % 8]]), S, seg=12, rings=8)
    # Schild (Platzhalter 10 x 2 bei (0, 11, 14)) + Riesen-Pin
    mb.box((10, 2, 0.22), T(0, 11, 14), m("paint", "pink"), S, bevel=0.04)
    for dy in (-1.08, 1.08):
        mb.box((10.5, 0.18, 0.34), T(0, 11 + dy, 14), m("neon", "ffe7a0"), S, bevel=0.03)
    for x in (-4, 4):
        mb.box((0.3, 1.0, 0.3), T(x, 10.1, 14), m("metal", "chrome"), S, bevel=0.03)
    pin_profile = [(0, 0), (0.5, 0.0), (0.62, 0.35), (0.7, 1.1), (0.5, 1.9), (0.28, 2.4), (0.32, 2.85), (0.3, 3.15), (0.15, 3.35), (0, 3.4)]
    for i, px in enumerate((-8.5, 8.5)):
        mb.lathe(pin_profile, T(px, 9.85, 12.5) @ _sc(1.2), m("paint", "ffffff"), S, seg=18)
        for yy in (2.35, 2.6):
            mb.torus(0.31 * 1.2, 0.06, T(px, 9.85 + yy * 1.2, 12.5), m("paint", "d8343a"), S, seg=16, segr=4)
    # Each-Gruppen: Pin (Höhe 1.5, Mitte im Ursprung) und Kugel (d 1.1, Mitte im Ursprung)
    sc = 1.5 / 3.4
    mb.lathe([(r * sc * 0.85, y * sc - 0.75) for (r, y) in pin_profile], T(0, 0, 0), m("paint", "fbfbf8"), "EachBowlingPin", seg=16)
    for yy in (2.35, 2.55):
        mb.torus(0.3 * sc * 0.95, 0.025, T(0, yy * sc - 0.75, 0), m("paint", "d8343a"), "EachBowlingPin", seg=14, segr=4)
    mb.sphere(1.1, T(0, 0, 0), m("marble", "5a2fb0"), "EachBowlingBall", seg=18, rings=12)
    for (dx, dz) in ((-0.12, -0.12), (0.12, -0.12), (0, 0.14)):
        mb.cyl(0.12, 0.08, T(dx, 0.53, dz), m("rubber", "111111"), "EachBowlingBall", seg=8, bevel=0)


def _sc(s):
    from mathutils import Matrix
    return Matrix.Diagonal((s, s, s, 1.0))


def preview_bowling(objs):
    """Vorschau: Each-Teile auf Pin-/Kugelposition der linken Bahn setzen (FBX bleibt unverändert)."""
    for ob in objs:
        name = ob.name.split("__")[0]
        if name == "EachBowlingPin":
            ob.matrix_world = RX(math.pi / 2) @ T(-5.5, 1.35, -12.5) @ RX(-math.pi / 2)
        elif name == "EachBowlingBall":
            ob.matrix_world = RX(math.pi / 2) @ T(-5.5, 1.15, 15.5) @ RX(-math.pi / 2)



# ---------------------------------------------------------------------------
# Luftballonstand (2 x 2) – Standard-Kiosk, Ballontraube auf dem Dach
# ---------------------------------------------------------------------------
def balloon(mb, pos, color, group="Static", d=1.2, string_to=None):
    mb.sphere(d, T(pos.x, pos.y, pos.z) @ _scale_y(1.18), m("paint", color), group, seg=16, rings=12)
    mb.cyl(0.18, 0.2, T(pos.x, pos.y - d * 0.62, pos.z), m("paint", color), group, seg=8, d2=0.05)
    if string_to is not None:
        mid = (pos + string_to) * 0.5 + V(0.15, 0, 0.1)
        mb.tube([pos - V(0, d * 0.7, 0), mid, string_to], 0.025, m("paint", "f3f1ea"), group, seg=4, caps=False)


def _scale_y(sy):
    from mathutils import Matrix
    return Matrix.Diagonal((1.0, sy, 1.0, 1.0))


def build_BalloonStall(mb):
    from buildings import ROOF_PROP, kiosk
    kiosk(mb, "e8f4ff", "2f7fd8", "ef7fb4", roof="shingles", roof_color="8a52c8", siding="planksV")
    S = "Static"
    x, y, z = ROOF_PROP
    anchor = V(x, y + 0.3, z)
    mb.cyl(0.5, 0.5, T(x, y + 0.2, z), m("metal", "brass"), S, seg=10)
    import random
    rnd = random.Random(77)
    cols = ["d8343a", "f5c63c", "2f7fd8", "8fcf4a", "ef7fb4", "8a52c8", "f08a2c", "2fb3a8"]
    for i in range(11):
        a = i * 2.4
        r = 0.4 + (i % 4) * 0.45
        pos = V(x + math.cos(a) * r, y + 3.2 + (i % 3) * 0.9 + rnd.uniform(0, 0.4), z + math.sin(a) * r)
        balloon(mb, pos, cols[i % len(cols)], S, d=1.3, string_to=anchor)
    # Seitliche Ballon-Bündel an den Pfosten
    for sx in (-1, 1):
        base = V(sx * 3.15, 4.6, 2.0)
        for k in range(3):
            pos = base + V(sx * 0.3 + (k - 1) * 0.35, 1.6 + k * 0.5, (k - 1) * 0.3)
            balloon(mb, pos, cols[(k + (sx > 0) * 3) % len(cols)], S, d=0.9, string_to=base)
    # Theke: Heliumflasche + Ballons im Eimer
    mb.cyl(0.7, 2.2, T(-2.1, 4.4, -2.4), m("metal", "9aa1a8"), S, seg=12)
    mb.sphere(0.7, T(-2.1, 5.5, -2.4), m("metal", "9aa1a8"), S, seg=10, rings=6)
    mb.cyl(0.25, 0.4, T(-2.1, 5.95, -2.4), m("metal", "chrome"), S, seg=8)
    mb.cyl(0.9, 0.6, T(2.0, 3.6, 1.4), m("metal", "steel"), S, seg=12, d2=1.1)
    for k, c in enumerate(cols[:4]):
        balloon(mb, V(1.7 + (k % 2) * 0.6, 4.9 + (k // 2) * 0.6, 1.25 + (k % 2) * 0.3), c, S, d=0.7, string_to=V(2.0, 3.8, 1.4))


# ---------------------------------------------------------------------------
# Maskottchen (eigene Figuren). Gruppen Torso/Head/ArmL/ArmR/LegL/LegR, Füße auf y=0, Blick -Z.
# Gelenke: Hüfte y 2.2 (x ±0.8), Schultern y 4.6 (x ±1.6), Hals y 5.4.
# ---------------------------------------------------------------------------
def _eyes(mb, g, y, z, dx=0.42, d=0.55, look=0.0):
    for sx in (-1, 1):
        mb.sphere(d, T(sx * dx, y, z), m("paint", "ffffff"), g, seg=12, rings=8, squash=1.15)
        mb.sphere(d * 0.55, T(sx * dx + look, y - 0.03, z - d * 0.36), m("paint", "1d1d24"), g, seg=10, rings=6)
        mb.sphere(d * 0.18, T(sx * dx + 0.08, y + 0.1, z - d * 0.55), m("paint", "ffffff"), g, seg=6, rings=4)


def _limbs(mb, color, hand_color, shoe_color, kind="paint", arm_len=1.9, leg_len=2.0, mitten=True):
    for sx, g in ((-1, "ArmL"), (1, "ArmR")):
        sh = V(sx * 1.6, 4.6, 0)
        hand = sh + V(sx * 0.55, -arm_len, -0.1)
        mb.tube([sh, sh + V(sx * 0.3, -arm_len * 0.5, 0), hand], 0.36, m(kind, color), g, seg=16)
        mb.sphere(0.85 if mitten else 0.7, T(hand.x, hand.y - 0.2, hand.z), m("paint", hand_color), g, seg=12, rings=8)
    for sx, g in ((-1, "LegL"), (1, "LegR")):
        hip = V(sx * 0.8, 2.2, 0)
        foot = V(sx * 0.85, 0.45, 0)
        mb.tube([hip, foot], 0.42, m(kind, color), g, seg=16)
        mb.sphere(1.25, T(sx * 0.9, 0.42, -0.3) @ _scale_y(0.55), m("rubber", shoe_color), g, seg=14, rings=8)


def build_MascotSunny(mb):
    mb.all_smooth = True
    """Sunny: rundes Sonnen-Küken mit Strahlen-Kamm und Parkmütze."""
    _limbs(mb, "f5c63c", "ffd95a", "f08a2c", kind="fabric")
    g = "Torso"
    mb.sphere(3.6, T(0, 3.6, 0) @ _scale_y(0.95), m("fabric", "f5c63c"), g, seg=24, rings=16)
    mb.sphere(2.4, T(0, 3.3, -0.75) @ _scale_y(1.05), m("fabric", "fff1a8"), g, seg=20, rings=12)
    for sx in (-1, 1):  # kleine Flügel-Stummel
        mb.sphere(1.1, T(sx * 1.85, 4.0, 0.3) @ RZ(sx * 0.5) @ _scale_y(1.5), m("fabric", "f0b52a"), g, seg=12, rings=8)
    h = "Head"
    mb.sphere(3.0, T(0, 6.7, 0), m("fabric", "f5c63c"), h, seg=24, rings=16)
    _eyes(mb, h, 6.9, -1.25, dx=0.55, d=0.75)
    mb.cyl(0.9, 0.5, T(0, 6.3, -1.45) @ RX(math.pi / 2), m("paint", "f08a2c"), h, seg=12, d2=0.1)
    for sx in (-1, 1):
        mb.sphere(0.5, T(sx * 0.95, 6.25, -1.25) @ _scale_y(0.6), m("paint", "ff9aa8"), h, seg=8, rings=6)
    for i in range(7):  # Sonnenstrahlen-Kamm
        a = math.radians(-60 + i * 20)
        mb.cyl(0.55, 1.2, T(math.sin(a) * 1.4, 8.1 + math.cos(a) * 0.3, 0.2) @ RZ(-a), m("paint", "f08a2c"), h, seg=8, d2=0.12)
    mb.cyl(2.2, 0.35, T(0, 8.05, 0.1), m("fabric", "d8343a"), h, seg=20)
    mb.box((1.4, 0.12, 0.9), T(0, 7.95, -1.0) @ RX(-0.25), m("fabric", "d8343a"), h, bevel=0.05)


def build_MascotBruno(mb):
    mb.all_smooth = True
    """Bruno: freundlicher Bär mit Fliege und Latzhose."""
    _limbs(mb, "8a5a36", "c9925e", "232428", kind="fabric")
    g = "Torso"
    mb.sphere(3.4, T(0, 3.7, 0) @ _scale_y(1.0), m("fabric", "8a5a36"), g, seg=24, rings=16)
    mb.sphere(2.2, T(0, 3.4, -0.85), m("fabric", "d9b07a"), g, seg=20, rings=12)
    mb.box((3.0, 1.8, 3.0), T(0, 2.6, 0), m("fabric", "2f7fd8"), g, bevel=0.6, segments=3)
    for sx in (-1, 1):
        mb.box((0.35, 2.0, 0.15), T(sx * 0.7, 4.0, -1.55) @ RX(0.1), m("fabric", "2f7fd8"), g, bevel=0.05)
        mb.sphere(0.3, T(sx * 0.7, 3.2, -1.65), m("metal", "gold"), g, seg=8, rings=6)
    # Fliege
    for sx in (-1, 1):
        mb.prism([(0, 0), (sx * 0.8, 0.45), (sx * 0.8, -0.45)], 0.25, T(0, 5.15, -1.2) @ RX(math.pi / 2), m("fabric", "d8343a"), g)
    mb.sphere(0.4, T(0, 5.15, -1.3), m("fabric", "9e1f27"), g, seg=8, rings=6)
    h = "Head"
    mb.sphere(2.8, T(0, 6.6, 0), m("fabric", "8a5a36"), h, seg=24, rings=16)
    for sx in (-1, 1):
        mb.sphere(1.0, T(sx * 1.15, 7.85, 0.1), m("fabric", "8a5a36"), h, seg=12, rings=8)
        mb.sphere(0.6, T(sx * 1.15, 7.85, -0.2), m("fabric", "d9b07a"), h, seg=10, rings=6)
    mb.sphere(1.4, T(0, 6.15, -1.05) @ _scale_y(0.8), m("fabric", "d9b07a"), h, seg=14, rings=10)
    mb.sphere(0.5, T(0, 6.45, -1.7) @ _scale_y(0.75), m("rubber", "232428"), h, seg=10, rings=6)
    mb.torus(0.32, 0.06, T(0, 5.95, -1.62) @ RX(math.pi / 2) , m("paint", "4a2a1a"), h, seg=12, segr=4, arc=math.pi)
    _eyes(mb, h, 7.0, -1.15, dx=0.55, d=0.55)


def build_MascotCloudy(mb):
    mb.all_smooth = True
    """Cloudy: rosa Zuckerwatte-Wölkchen mit Waffelhörnchen-Füßen und Regenbogen-Schal."""
    _limbs(mb, "f7b6d2", "ffd6e8", "c8873a", kind="fabric", mitten=False)
    g = "Torso"
    puffs = [(0, 3.6, 0, 3.0), (-1.1, 4.0, 0.2, 1.8), (1.1, 4.0, 0.2, 1.8), (0, 2.6, 0.1, 2.2), (-0.8, 3.0, -0.6, 1.6), (0.8, 3.0, -0.6, 1.6)]
    for i, (px, py, pz, d) in enumerate(puffs):
        mb.blob(d, T(px, py, pz), m("fabric", "f7b6d2" if i % 2 == 0 else "f9c6de"), g, subdiv=2, noise=0.08, seed=900 + i)
    for i, c in enumerate(("d8343a", "f5c63c", "8fcf4a", "2f7fd8")):
        mb.torus(1.25, 0.13, T(0, 4.85 + i * 0.0, 0) @ RX(0.1) @ _scale_y(1) @ T(0, i * 0.14 - 0.2, 0), m("fabric", c), g, seg=24, segr=6)
    mb.box((0.5, 1.4, 0.15), T(0.9, 4.0, -1.25) @ RZ(0.2), m("fabric", "2f7fd8"), g, bevel=0.05)
    h = "Head"
    for i, (px, py, pz, d) in enumerate([(0, 6.6, 0, 2.9), (-1.2, 7.3, 0.2, 1.6), (1.2, 7.3, 0.2, 1.6), (0, 7.9, 0.2, 1.8), (-0.6, 8.2, 0.5, 1.2)]):
        mb.blob(d, T(px, py, pz), m("fabric", "f7b6d2" if i % 2 == 0 else "f9c6de"), h, subdiv=2, noise=0.08, seed=920 + i)
    _eyes(mb, h, 6.8, -1.2, dx=0.5, d=0.65)
    mb.torus(0.35, 0.07, T(0, 6.2, -1.32) @ RX(math.pi / 2), m("paint", "9e1f27"), h, seg=12, segr=4, arc=math.pi)
    for sx in (-1, 1):
        mb.sphere(0.45, T(sx * 0.95, 6.3, -1.2) @ _scale_y(0.6), m("paint", "ff7f9a"), h, seg=8, rings=6)
    # Streusel
    import random
    rnd = random.Random(5)
    for k in range(14):
        a = rnd.uniform(0, 2 * math.pi)
        yy = rnd.uniform(7.2, 8.6)
        mb.cyl(0.08, 0.3, T(math.cos(a) * 1.05, yy, math.sin(a) * 1.05 + 0.2) @ RZ(rnd.uniform(0, 3)), m("paint", ["f5c63c", "2f7fd8", "8fcf4a", "ffffff"][k % 4]), h, seg=5, bevel=0)


# ---------------------------------------------------------------------------
# Hand-Items: Griff (Handle) bei y = 0
# ---------------------------------------------------------------------------
def build_ItemBalloon(mb):
    """Griff (Static, y 0) + Ballon als Gruppe "Balloon" (Kugel d 1.8, Mitte y 4.6).
    Die Schnur ist im Spiel ein RopeConstraint, der Ballon schwebt per Auftrieb und pendelt."""
    mb.all_smooth = True
    mb.cyl(0.3, 0.25, T(0, 0, 0), m("rubber", "f3f1ea"), "Static", seg=12)
    mb.torus(0.16, 0.04, T(0, 0.16, 0), m("rubber", "f3f1ea"), "Static", seg=12, segr=5)
    g = "Balloon"
    mb.sphere(1.8, T(0, 4.6, 0) @ _scale_y(1.15), m("paint", "d8343a"), g, seg=24, rings=16)
    mb.cyl(0.26, 0.22, T(0, 3.5, 0), m("paint", "b52a30"), g, seg=10, d2=0.08)
    mb.sphere(0.45, T(-0.42, 5.25, -0.6) @ _scale_y(1.3), m("paint", "ff9a9a"), g, seg=10, rings=6)


def build_ItemCottonCandy(mb):
    g = "Static"
    mb.cyl(0.18, 2.4, T(0, 0.6, 0), m("wood", "e8d2a8"), g, seg=8)
    for i, (px, py, pz, d) in enumerate([(0, 2.4, 0, 1.8), (-0.4, 2.8, 0.2, 1.2), (0.4, 2.9, -0.1, 1.3), (0, 3.2, 0, 1.1)]):
        mb.blob(d, T(px, py, pz), m("fabric", "f7b6d2" if i % 2 == 0 else "c8a6f0"), g, subdiv=2, noise=0.15, seed=960 + i)

EXTRAS = {
    "ItemBalloon": (build_ItemBalloon, {"yaw": 30, "pitch": 10}),
    "GiantSlide": (build_GiantSlide, {"yaw": 35, "pitch": 22}),
    "JanitorHut": (build_JanitorHut, {"yaw": 30, "pitch": 20}),
    "Cafe": (build_Cafe, {"yaw": 30, "pitch": 18}),
    "BalloonStall": (build_BalloonStall, {"yaw": 30, "pitch": 16}),
    "MascotSunny": (build_MascotSunny, {"yaw": 205, "pitch": 10, "dist": 1.35}),
    "MascotBruno": (build_MascotBruno, {"yaw": 205, "pitch": 10, "dist": 1.35}),
    "MascotCloudy": (build_MascotCloudy, {"yaw": 205, "pitch": 10, "dist": 1.35}),
    "WaterSlide": (build_WaterSlide, {"yaw": 35, "pitch": 22}),
    "LogFlume": (build_LogFlume, {"yaw": 30, "pitch": 32}),
    "Restaurant": (build_Restaurant, {"yaw": 25, "pitch": 28, "cutaway": 6.2}),
    "BowlingAlley": (build_BowlingAlley, {"yaw": 25, "pitch": 18, "preview": preview_bowling, "cutaway": 8.6}),
}
