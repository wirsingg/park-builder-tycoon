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


EXTRAS = {
    "GiantSlide": (build_GiantSlide, {"yaw": 35, "pitch": 22}),
    "JanitorHut": (build_JanitorHut, {"yaw": 30, "pitch": 20}),
    "Cafe": (build_Cafe, {"yaw": 30, "pitch": 18}),
}
