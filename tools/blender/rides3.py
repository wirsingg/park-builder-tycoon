"""Runde 5: Himmels-Kettenkarussell (Special), Schaukelschiff, Frosch-Hüpfturm.
Maße und Gruppen wie die Platzhalter in src/shared/ModelFactory.lua (Pivot-Untermodelle)."""

import math

import bmesh

from common import RAINBOW, bulb_ring, entrance_post, fence_circle, m
from lib import RX, RY, RZ, T, V, look_at


# ---------------------------------------------------------------------------
# Himmels-Kettenkarussell (6 x 6 = 24 x 24): Turm 30 hoch
# Carrier: Pivot (0, 8, 0) Unterkante, fährt bis +14 hoch und dreht sich.
# Swing1..12: Pivot = Aufhängepunkt Radius 9 auf y 8, lookAt(hang, hang + tangent),
#             lokale +X zeigt nach innen, Sitz bei Pivot * (0, -5.5, 0), Blick lokal -Z.
# ---------------------------------------------------------------------------
def chain(mb, a, b, group, mat, links=10):
    a, b = V(a), V(b)
    mb.rod(a, b, 0.07, mat, group, seg=5)
    for i in range(links):
        p = a + (b - a) * ((i + 0.5) / links)
        mb.torus(0.09, 0.03, T(p) @ (RX(math.pi / 2) if i % 2 else RZ(math.pi / 2)), mat, group, seg=8, segr=4)


def build_ChainTower(mb):
    S = "Static"
    # Plattform mit Stufe und Mosaikring
    mb.cyl(22, 0.6, T(0, 0.3, 0), m("cobble", "stone"), S, seg=48)
    mb.cyl(20.4, 0.12, T(0, 0.66, 0), m("tiles", "f2e6c9"), S, seg=48, bevel=0.02)
    for k in range(12):
        a0 = 2 * math.pi * k / 12
        mb.lathe([(9.6, 0.0), (10.1, 0.0), (10.1, 0.05), (9.6, 0.05)], T(0, 0.7, 0) @ RY(-a0), m("paint", RAINBOW[k % 8]), S, seg=4, arc=2 * math.pi / 12 * 0.9)
    fence_circle(mb, (0, 0, 0), 10.7, 0.6, h=1.0, gap=(math.atan2(11, 11), 0.5), color="gold", kind="metal")
    # Turm: weiß mit Spirale aus Lichtern und Lichtringen, Spitze mit Stern
    mb.cyl(3.4, 1.2, T(0, 1.2, 0), m("paint", "purple"), S, seg=20, bevel=0.1)
    mb.cyl(2.4, 29.4, T(0, 15.3, 0), m("paint", "f6f3ee"), S, seg=24, bevel=0)
    for y in range(4, 29, 4):
        mb.torus(1.3, 0.16, T(0, y, 0), m("neon", "ffd84a"), S, seg=24, segr=6)
    for k in range(60):
        a = k * 0.42
        y = 1.8 + k * 0.45
        mb.sphere(0.22, T(math.cos(a) * 1.24, y, math.sin(a) * 1.24), m("neon", RAINBOW[k % 8]), S, seg=6, rings=4)
    mb.cyl(4.6, 0.8, T(0, 30.4, 0), m("paint", "purple"), S, seg=24, bevel=0.12)
    mb.lathe([(2.3, 30.8), (1.9, 31.6), (0.8, 32.6), (0.01, 33.2)], T(0, 0, 0), m("paint", "pink"), S, seg=24)
    mb.cyl(0.18, 1.2, T(0, 33.6, 0), m("metal", "gold"), S, seg=8)
    star = []
    for k in range(10):
        a = math.pi / 2 + k * math.pi / 5
        r = 1.1 if k % 2 == 0 else 0.45
        star.append((math.cos(a) * r, math.sin(a) * r))
    mb.prism(star, 0.3, T(0, 35.0, 0) @ RX(math.pi / 2), m("neon", "ffd84a"), S, bevel=0.03)

    # --- Träger (Carrier): Kragen, 12 Arme, bunter Schirm mit Lichterkante
    C = "Carrier"
    mb.cyl(3.6, 2.0, T(0, 9.0, 0), m("paint", "purple"), C, seg=24, bevel=0.12)
    for k in range(12):
        a = 2 * math.pi * k / 12
        d = V(math.cos(a), 0, math.sin(a))
        mb.beam(V(0, 9.4, 0) + d * 1.7, V(0, 8.35, 0) + d * 9.3, 0.3, 0.35, m("metal", "f6f3ee"), C)
        # Aufhängung
        hang = d * 9 + V(0, 8, 0)
        mb.cyl(0.5, 0.5, T(hang + V(0, 0.3, 0)), m("metal", "gold"), C, seg=10)
    segs = 24
    for k in range(segs):
        col = RAINBOW[(k // 2) % 8] if k % 2 == 0 else "white"
        prof = [(10.4, 9.0), (8.0, 10.0), (4.0, 11.4), (1.8, 11.9)]
        mb.lathe(prof, RY(-2 * math.pi * k / segs), m("fabric", col), C, seg=3, arc=2 * math.pi / segs)
        prof_in = [(1.8, 11.75), (4.0, 11.25), (8.0, 9.85), (10.3, 8.85)]
        mb.lathe(prof_in, RY(-2 * math.pi * k / segs), m("fabric", col), C, seg=3, arc=2 * math.pi / segs)
    mb.torus(10.4, 0.22, T(0, 9.0, 0), m("paint", "gold"), C, seg=64, segr=6)
    bulb_ring(mb, (0, 0, 0), 10.45, 8.75, 48, C, d=0.26, colors=("fff1b0", "ff8fc8"))
    # Volants
    for k in range(36):
        a = 2 * math.pi * (k + 0.5) / 36
        pos = V(math.cos(a) * 10.35, 8.45, math.sin(a) * 10.35)
        mm = look_at(pos, pos + V(math.cos(a), 0, math.sin(a)))
        mb.cyl(1.6, 0.06, mm @ RX(math.pi / 2), m("fabric", RAINBOW[k % 8]), C, seg=12, bevel=0)
    mb.cyl(4.0, 0.6, T(0, 12.0, 0), m("paint", "gold"), C, seg=24, bevel=0.1)

    # --- 12 Gondeln an Ketten
    for i in range(1, 13):
        a = (i - 1) / 12 * math.pi * 2
        hang = V(math.cos(a) * 9, 8, math.sin(a) * 9)
        tangent = V(-math.sin(a), 0, math.cos(a))
        pv = look_at(hang, hang + tangent)
        g = "Swing%d" % i
        col = RAINBOW[(i - 1) % 8]
        steel = m("metal", "c9ccd2")
        for x in (-0.55, 0.55):
            chain(mb, pv @ V(x, 0, 0), pv @ V(x, -4.3, 0.25), g, steel, links=9)
            mb.rod(pv @ V(x, -4.3, 0.25), pv @ V(x, -5.25, -0.4), 0.12, steel, g, seg=6)
            mb.rod(pv @ V(x, -4.3, 0.25), pv @ V(x, -4.3, 0.8), 0.12, steel, g, seg=6)
        # Schalensitz (Sitzfläche ~ y -5.15, Lehne hinten +Z)
        mb.box((1.5, 0.28, 1.45), pv @ T(0, -5.25, -0.05), m("paint", col), g, bevel=0.12)
        mb.box((1.5, 1.5, 0.25), pv @ T(0, -4.55, 0.72) @ RX(-0.12), m("paint", col), g, bevel=0.1)
        mb.box((1.3, 0.12, 1.2), pv @ T(0, -5.08, -0.05), m("fabric", "2f3340"), g, bevel=0.04)
        # Sicherheitsbügel und Fußstütze
        mb.rod(pv @ V(-0.6, -4.6, -0.55), pv @ V(0.6, -4.6, -0.55), 0.12, m("paint", "f6f3ee"), g, seg=6)
        mb.box((0.9, 0.12, 0.35), pv @ T(0, -5.75, -0.95), m("metal", "darkgrey"), g, bevel=0.03)
        mb.rod(pv @ V(0, -5.35, -0.6), pv @ V(0, -5.75, -0.95), 0.1, m("metal", "darkgrey"), g, seg=6)
    entrance_post(mb, 11, 11, "purple")


# ---------------------------------------------------------------------------
# Schaukelschiff (4 x 6 = 16 X x 24 Z): Achse entlang X auf y 14, Boot = Gruppe "Boat"
# ---------------------------------------------------------------------------
AX_Y = 14.0
HULL_R = 12.5  # Kiel bleibt auf einem Kreis um die Achse -> nichts schleift beim Schwingen


def hull_bottom(z):
    return AX_Y - math.sqrt(max(0.0, HULL_R ** 2 - z ** 2))


def loft_shell(mb, sections, mat, group, th=0.25):
    """Hohle Bootsschale aus Querschnitten: sections = [(z, [(x, y), ...] offen, links -> rechts)]."""
    bm = bmesh.new()
    outer, inner = [], []
    for (z, pts) in sections:
        outer.append([bm.verts.new((x, y, z)) for (x, y) in pts])
        ins = []
        n = len(pts)
        for i, (x, y) in enumerate(pts):
            pa = pts[max(0, i - 1)]
            pb = pts[min(n - 1, i + 1)]
            tx, ty = pb[0] - pa[0], pb[1] - pa[1]
            ln = math.hypot(tx, ty) or 1.0
            nx, ny = -ty / ln, tx / ln  # nach innen (Profil läuft links -> unten -> rechts)
            ins.append(bm.verts.new((x + nx * th, y + ny * th, z)))
        inner.append(ins)
    for s in range(len(sections) - 1):
        o0, o1, i0, i1 = outer[s], outer[s + 1], inner[s], inner[s + 1]
        for k in range(len(o0) - 1):
            bm.faces.new([o0[k], o0[k + 1], o1[k + 1], o1[k]])
            bm.faces.new([i0[k], i1[k], i1[k + 1], i0[k + 1]])
        for k in (0, len(o0) - 1):
            bm.faces.new([o0[k], o1[k], i1[k], i0[k]])
    for s in (0, len(sections) - 1):
        ring = outer[s] + list(reversed(inner[s]))
        bm.faces.new(ring)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mb.add(bm, T(0, 0, 0), mat, group)


def hull_section(z, half=8.6):
    t = min(1.0, abs(z) / half)
    hw = 2.55 * math.sqrt(max(0.0, 1 - t ** 2.4)) + 0.12
    yb = hull_bottom(z)
    yt = 4.6 + 2.6 * t ** 2.6
    pts = []
    K = 8
    for k in range(K + 1):
        u = -math.pi / 2 + math.pi * k / K
        x = math.sin(u) * hw
        y = yb + (yt - yb) * (1 - math.cos(u) ** 0.6)
        pts.append((x, y))
    # Bordwand oben gerade
    return [(-hw, yt)] + pts[1:-1] + [(hw, yt)]


def build_SwingShip(mb):
    S = "Static"
    mb.box((16, 0.4, 24), T(0, 0.2, 0), m("planks", "lightwood"), S, bevel=0.05)
    mb.box((15.2, 0.1, 23.2), T(0, 0.42, 0), m("tiles", "dfe8f2"), S, bevel=0.02)
    # Einstiegsbühne unter dem Boot (unter dem Kiel, der auf y 1.5 bleibt)
    mb.box((7.0, 0.5, 9.0), T(0, 0.65, 0), m("planks", "b07a4a"), S, bevel=0.06)
    for x in (-3.6, 3.6):
        mb.tube([V(x, 0.9, -4.4), V(x, 0.9, 4.4)], 0.08, m("metal", "gold"), S, seg=6)
    # A-Gestelle in Rot mit Querstreben
    red = m("paint", "d8343a")
    for x in (-7, 7):
        for z in (-6, 6):
            mb.beam(V(x, 0.4, z), V(x, AX_Y, 0), 0.8, 0.8, red, S)
            mb.box((1.4, 0.4, 1.4), T(x, 0.6, z), m("stone", "stone"), S, bevel=0.06)
        mb.beam(V(x, 5.0, -4.0), V(x, 5.0, 4.0), 0.45, 0.45, red, S)
        mb.beam(V(x, 5.0, -4.0), V(x, 9.5, 2.0), 0.3, 0.3, m("metal", "f6f3ee"), S)
        mb.beam(V(x, 5.0, 4.0), V(x, 9.5, -2.0), 0.3, 0.3, m("metal", "f6f3ee"), S)
        mb.cyl(1.6, 1.4, T(x, AX_Y, 0) @ RZ(math.pi / 2), m("paint", "f5c63c"), S, seg=20, bevel=0.1)
        mb.sphere(0.8, T(x * 1.08, AX_Y, 0), m("neon", "ffd84a"), S, seg=10, rings=6)
        for k in range(8):
            y = 1.5 + k * 1.5
            zz = 6 - 6 * (y - 0.4) / (AX_Y - 0.4)
            for zs in (-1, 1):
                mb.sphere(0.25, T(x, y, zs * zz), m("neon", "fff1b0" if k % 2 else "ff8fc8"), S, seg=6, rings=4)
    mb.cyl(0.6, 14, T(0, AX_Y, 0) @ RZ(math.pi / 2), m("metal", "c9ccd2"), S, seg=14, bevel=0)
    fence = m("metal", "gold")
    for (a, b) in (((-7.6, 0.4, -11.6), (7.6, 0.4, -11.6)), ((-7.6, 0.4, 11.6), (5.6, 0.4, 11.6)),
                   ((-7.6, 0.4, -11.6), (-7.6, 0.4, 11.6)), ((7.6, 0.4, -11.6), (7.6, 0.4, 9.4))):
        mb.tube([V(a) + V(0, 1.0, 0), V(b) + V(0, 1.0, 0)], 0.09, fence, S, seg=6)
        n = int((V(b) - V(a)).length / 2) + 1
        for i in range(n + 1):
            p = V(a) + (V(b) - V(a)) * (i / n)
            mb.cyl(0.14, 1.0, T(p + V(0, 0.5, 0)), fence, S, seg=6)

    # --- Boot (Gruppe "Boat", Pivot = Achse)
    B = "Boat"
    zs = [-8.6 + 17.2 * i / 24 for i in range(25)]
    loft_shell(mb, [(z, hull_section(z)) for z in zs], m("paint", "2f7fd8"), B, th=0.22)
    # Zierstreifen und Bullaugen
    for z0, z1 in zip(zs[:-1], zs[1:]):
        for side in (-1, 1):
            s0, s1 = hull_section(z0), hull_section(z1)
            p0 = V(s0[-1][0] * side * 1.02 if side > 0 else s0[0][0] * 1.02, s0[-1][1] - 0.55, z0)
            p1 = V(s1[-1][0] * side * 1.02 if side > 0 else s1[0][0] * 1.02, s1[-1][1] - 0.55, z1)
            mb.beam(p0, p1, 0.06, 0.35, m("paint", "f3f1ea"), B)
    for side in (-1, 1):
        for z in (-4.5, -1.5, 1.5, 4.5):
            sec = hull_section(z)
            x = sec[-1][0] * side + side * 0.05
            mb.cyl(0.7, 0.1, T(x, sec[-1][1] - 1.3, z) @ RZ(math.pi / 2), m("metal", "gold"), B, seg=14, bevel=0.02)
            mb.cyl(0.5, 0.12, T(x, sec[-1][1] - 1.3, z) @ RZ(math.pi / 2), m("glass", "bfe3ff"), B, seg=14, bevel=0)
    # Boden innen und Sitzreihen (Sitze bei z -6,-3,3,6, x ±1.2, y 3.3, Blick zur Mitte)
    mb.box((4.4, 0.25, 15.0), T(0, 2.45, 0), m("planks", "b07a4a"), B, bevel=0.03)
    for z in (-6, -3, 3, 6):
        sgn = -1 if z < 0 else 1
        mb.box((4.5, 0.45, 1.3), T(0, 2.95, z + sgn * 0.05), m("planks", "lightwood"), B, bevel=0.08)
        mb.box((4.5, 1.6, 0.3), T(0, 3.8, z + sgn * 0.75) @ RX(sgn * 0.12), m("paint", "d8343a"), B, bevel=0.08)
        mb.box((4.0, 0.12, 1.0), T(0, 3.2, z), m("fabric", "2f3340"), B, bevel=0.04)
        # Haltebügel vor der Reihe
        mb.tube([V(-2.1, 3.0, z - sgn * 0.9), V(-2.1, 4.1, z - sgn * 0.9), V(2.1, 4.1, z - sgn * 0.9), V(2.1, 3.0, z - sgn * 0.9)], 0.08, m("metal", "f5c63c"), B, seg=6)
    # Arme zur Achse und Naben
    for x in (-2, 2):
        for z in (-6, 6):
            mb.beam(V(x, 3.0, z), V(x * 2.2, AX_Y, 0), 0.5, 0.5, m("metal", "c9ccd2"), B)
        mb.cyl(1.2, 0.9, T(x * 2.2, AX_Y, 0) @ RZ(math.pi / 2), m("paint", "f5c63c"), B, seg=16, bevel=0.08)
    mb.beam(V(-2, 3.0, 0), V(2, 3.0, 0), 0.4, 0.4, m("metal", "c9ccd2"), B)
    # Bug und Heck: Sterne und Wimpel
    for z, col in ((-8.9, "ffd84a"), (8.9, "ff8fc8")):
        sec = hull_section(z * 0.97)
        star = []
        for k in range(10):
            a = math.pi / 2 + k * math.pi / 5
            r = 0.95 if k % 2 == 0 else 0.4
            star.append((math.cos(a) * r, math.sin(a) * r))
        mb.prism(star, 0.25, T(0, sec[-1][1] + 0.6, z) @ RX(math.pi / 2), m("neon", col), B, bevel=0.03)
    mb.cyl(0.15, 4.0, T(0, 6.6, 0.9), m("wood", "darkwood"), B, seg=8)
    mb.prism([(0, 0), (1.6, 0.5), (0, 1.0)], 0.06, T(0.05, 7.8, 0.9) @ RX(math.pi / 2) @ T(0, 0, 0), m("fabric", "f5c63c"), B, bevel=0)
    entrance_post(mb, 7, 11, "blue")


# ---------------------------------------------------------------------------
# Frosch-Hüpfturm (3 x 3 = 12 x 12): Mast bis y 14, Ring = Pivot (0, 1.5, 0), 6 Sitze Blick nach außen
# ---------------------------------------------------------------------------
def build_JumpTower(mb):
    S = "Static"
    mb.cyl(11, 0.6, T(0, 0.3, 0), m("paint", "7ccf4f"), S, seg=40, bevel=0.08)
    mb.cyl(10.2, 0.08, T(0, 0.63, 0), m("water", "5cc3e8"), S, seg=40, bevel=0)
    for i in range(5):
        a = i / 5 * math.pi * 2 + 0.4
        r = 4.3 if i % 2 else 4.7
        pad = []
        for k in range(14):
            t = 0.35 + (2 * math.pi - 0.7) * k / 13
            pad.append((math.cos(t) * 0.95, math.sin(t) * 0.95))
        pad.append((0, 0))
        mb.prism(pad, 0.08, T(math.cos(a) * r, 0.72, math.sin(a) * r) @ RY(a * 1.7), m("leaves", "3f9a3c"), S, bevel=0.02)
        if i % 2 == 0:
            for k in range(6):
                b = k / 6 * math.pi * 2
                mb.sphere(0.32, T(math.cos(a) * r + math.cos(b) * 0.18, 0.95, math.sin(a) * r + math.sin(b) * 0.18) @ RY(-b), m("paint", "f7b6d2"), S, seg=6, rings=4, squash=0.6)
    fence_circle(mb, (0, 0, 0), 5.4, 0.6, h=0.9, gap=(math.atan2(5, 5), 0.6), color="lime", kind="paint", count=28)
    # Mast mit Spiralstreifen
    mb.cyl(1.6, 13.4, T(0, 7.3, 0), m("paint", "4fae3a"), S, seg=20, bevel=0)
    for k in range(26):
        mb.torus(0.82, 0.07, T(0, 1.2 + k * 0.5, 0) @ RX(0.25), m("paint", "f5c63c"), S, seg=16, segr=4)
    mb.cyl(2.6, 0.6, T(0, 0.9, 0), m("paint", "f5c63c"), S, seg=20, bevel=0.1)
    # Froschkopf oben
    mb.sphere(3.6, T(0, 15.0, 0), m("paint", "7ccf4f"), S, seg=24, rings=14, squash=0.82)
    mb.sphere(3.0, T(0, 14.6, -0.4), m("paint", "a8e27c"), S, seg=20, rings=12, squash=0.7)
    for x in (-0.95, 0.95):
        mb.sphere(1.35, T(x, 16.5, -0.7), m("paint", "7ccf4f"), S, seg=16, rings=10)
        mb.sphere(1.0, T(x, 16.6, -1.2), m("paint", "ffffff"), S, seg=14, rings=8)
        mb.sphere(0.5, T(x, 16.6, -1.65), m("paint", "1b1d21"), S, seg=10, rings=6)
        mb.sphere(0.16, T(x + 0.12, 16.78, -1.88), m("paint", "ffffff"), S, seg=6, rings=4)
        mb.sphere(0.45, T(x * 1.4, 14.3, -1.35), m("paint", "ff9fb8"), S, seg=10, rings=6, squash=0.5)
    mb.torus(0.9, 0.09, T(0, 14.35, -1.62) @ RX(math.pi / 2 - 0.1), m("paint", "d8343a"), S, seg=16, segr=5, arc=math.pi)
    # Krone
    for k in range(5):
        a = k / 5 * math.pi * 2
        mb.cyl(0.4, 0.8, T(math.cos(a) * 0.7, 16.8 + 0.6, math.sin(a) * 0.7 + 0.4), m("paint", "f5c63c"), S, seg=6, d2=0.05)
    mb.torus(0.8, 0.12, T(0, 17.1, 0.4), m("paint", "f5c63c"), S, seg=16, segr=5)

    # --- Sitzring (Gruppe "Ring")
    R = "Ring"
    mb.cyl(2.6, 1.6, T(0, 1.5, 0), m("paint", "f5c63c"), R, seg=24, bevel=0.15)
    mb.torus(1.32, 0.12, T(0, 2.3, 0), m("neon", "fff1b0"), R, seg=24, segr=5)
    for i in range(6):
        a = i / 6 * math.pi * 2
        d = V(math.cos(a), 0, math.sin(a))
        pos = V(0, 1.5, 0) + d * 3.2
        cf = look_at(pos, pos + d)
        col = RAINBOW[i % 8]
        mb.beam(V(0, 1.5, 0) + d * 1.2, pos - d * 0.3, 0.35, 0.35, m("metal", "c9ccd2"), R)
        # Seerosen-Sitz: Schale, Blatt-Lehne innen (+Z lokal), Bügel vorne
        mb.cyl(1.7, 0.35, cf @ T(0, -0.35, -0.05), m("leaves", "3f9a3c"), R, seg=18, bevel=0.1)
        mb.box((1.4, 0.2, 1.2), cf @ T(0, -0.1, -0.05), m("fabric", col), R, bevel=0.08)
        leaf = []
        for k in range(16):
            t = math.pi * k / 15
            leaf.append((math.cos(t) * 0.85, math.sin(t) * 1.0))
        mb.prism(leaf, 0.2, cf @ T(0, 0.0, 0.7) @ RX(math.pi / 2 - 0.15), m("paint", "a8e27c"), R, bevel=0.05)
        mb.tube([cf @ V(-0.65, 0.0, -0.4), cf @ V(-0.65, 0.75, -0.75), cf @ V(0.65, 0.75, -0.75), cf @ V(0.65, 0.0, -0.4)], 0.08, m("paint", "d8343a"), R, seg=6)
        mb.sphere(0.3, cf @ T(0, 1.25, 0.72), m("neon", "fff1b0"), R, seg=8, rings=5)
    entrance_post(mb, 5, 5, "lime")


def preview_chaintower(objs):
    """Vorschau in Fahrt: Träger oben (+14) und gedreht, Gondeln 30° ausgeschwungen (FBX bleibt in Ruhelage)."""
    rot = RX(math.pi / 2)
    inv = rot.inverted()
    mc = T(0, 14, 0) @ RY(0.35)
    for ob in objs:
        g = ob.name.split("__")[0]
        if g == "Carrier":
            ob.matrix_world = rot @ mc @ inv
        elif g.startswith("Swing"):
            i = int(g[5:])
            a = (i - 1) / 12 * math.pi * 2
            hang = V(math.cos(a) * 9, 8, math.sin(a) * 9)
            pv = look_at(hang, hang + V(-math.sin(a), 0, math.cos(a)))
            ob.matrix_world = rot @ mc @ pv @ RZ(-math.radians(30)) @ pv.inverted() @ inv


RIDES3 = {
    "ChainTower": (build_ChainTower, {"yaw": 35, "pitch": 12, "dist": 1.1, "preview": preview_chaintower}),
    "SwingShip": (build_SwingShip, {"yaw": 60, "pitch": 16}),
    "JumpTower": (build_JumpTower, {"yaw": 200, "pitch": 14}),
}


# ---------------------------------------------------------------------------
# Hausmeister (R15-Figur): je Körperteil eine Each-Gruppe, gebaut um die Teilmitte in Nenngröße
# (MeshLibrary.EACH_NOMINAL skaliert auf die echte Größe). Blick -Z.
# ---------------------------------------------------------------------------
JAN_SKIN = "e8b48c"
JAN_SHIRT = "4f7fbf"
JAN_VEST = "ff8a1f"
JAN_PANTS = "2f4a7a"
JAN_BOOT = "5a3a22"
JAN_CAP = "3f9a4a"
REFLECT = "e9eef2"

R15_REST = {  # Mitte jedes Teils in Ruhepose (nur für die Vorschau)
    "Head": (0, 5.35, 0), "UpperTorso": (0, 3.9, 0), "LowerTorso": (0, 2.9, 0),
    "LeftUpperArm": (-1.5, 4.1, 0), "LeftLowerArm": (-1.5, 3.0, 0), "LeftHand": (-1.5, 2.3, 0),
    "RightUpperArm": (1.5, 4.1, 0), "RightLowerArm": (1.5, 3.0, 0), "RightHand": (1.5, 2.3, 0),
    "LeftUpperLeg": (-0.5, 2.1, 0), "LeftLowerLeg": (-0.5, 0.9, 0), "LeftFoot": (-0.5, 0.15, 0),
    "RightUpperLeg": (0.5, 2.1, 0), "RightLowerLeg": (0.5, 0.9, 0), "RightFoot": (0.5, 0.15, 0),
    "BroomStick": (-1.5, 1.7, -0.3),
}


def build_Janitor(mb):
    mb.all_smooth = True
    skin = m("paint", JAN_SKIN)
    # Kopf (Nenngröße 1.2): runder Kopf, Schnurrbart, Knollennase, Mütze mit Schirm
    g = "EachHead"
    mb.sphere(1.15, T(0, -0.02, 0) @ _sy(1.05), skin, g, seg=24, rings=16)
    for sx in (-1, 1):
        mb.sphere(0.28, T(sx * 0.57, 0.0, 0.05) @ _sy(1.2), skin, g, seg=10, rings=6)
        mb.sphere(0.2, T(sx * 0.22, 0.08, -0.5), m("paint", "ffffff"), g, seg=10, rings=6)
        mb.sphere(0.11, T(sx * 0.22, 0.08, -0.59), m("paint", "2a1d14"), g, seg=8, rings=5)
        mb.box((0.22, 0.05, 0.05), T(sx * 0.22, 0.27, -0.53) @ RZ(sx * 0.15), m("paint", "8a8f96"), g, bevel=0.02)
        mb.sphere(0.24, T(sx * 0.16, -0.25, -0.53) @ _sy(0.6) @ RZ(sx * 0.4), m("paint", "9aa0a8"), g, seg=10, rings=6)
        mb.sphere(0.16, T(sx * 0.33, -0.12, -0.45) @ _sy(0.6), m("paint", "f19a8c"), g, seg=8, rings=5)
    mb.sphere(0.26, T(0, -0.08, -0.6), m("paint", "e39a78"), g, seg=12, rings=8)
    mb.torus(0.12, 0.03, T(0, -0.4, -0.52) @ RX(math.pi / 2), m("paint", "7a3a2a"), g, seg=10, segr=4, arc=math.pi)
    cap = m("fabric", JAN_CAP)
    mb.lathe([(0.0, 0.62), (0.32, 0.6), (0.52, 0.5), (0.6, 0.32), (0.61, 0.25), (0.0, 0.25)], T(0, 0, 0), cap, g, seg=24)
    mb.cyl(1.0, 0.06, T(0, 0.27, -0.42) @ _sz(0.8), cap, g, seg=20, bevel=0.02)
    mb.sphere(0.12, T(0, 0.63, 0), cap, g, seg=8, rings=5)
    mb.box((0.35, 0.2, 0.04), T(0, 0.45, -0.58) @ RX(-0.3), m("paint", "ffffff"), g, bevel=0.02)

    # Oberkörper (2 x 1.6 x 1): Hemd, Warnweste mit Reflektorstreifen, Namensschild
    g = "EachUpperTorso"
    mb.box((1.9, 1.55, 0.95), T(0, 0, 0), m("fabric", JAN_SHIRT), g, bevel=0.3, segments=3)
    mb.box((1.98, 1.35, 1.03), T(0, -0.08, 0), m("fabric", JAN_VEST), g, bevel=0.3, segments=3)
    for y in (-0.35, 0.05):
        mb.box((2.0, 0.13, 1.05), T(0, y, 0), m("paint", REFLECT), g, bevel=0.05)
    mb.box((0.5, 0.16, 0.06), T(0.45, 0.4, -0.53), m("paint", "ffffff"), g, bevel=0.02)
    mb.box((0.45, 0.35, 0.08), T(-0.5, -0.55, -0.53), m("fabric", "e0761a"), g, bevel=0.04)
    mb.box((0.6, 0.18, 0.4), T(0, 0.72, -0.25), m("fabric", JAN_SHIRT), g, bevel=0.08)
    # Unterkörper: Gürtel mit Schnalle und Werkzeugtasche
    g = "EachLowerTorso"
    mb.box((1.95, 0.42, 0.98), T(0, 0, 0), m("fabric", JAN_PANTS), g, bevel=0.15)
    mb.box((2.0, 0.16, 1.02), T(0, 0.08, 0), m("paint", "3a2a1e"), g, bevel=0.04)
    mb.box((0.25, 0.18, 0.05), T(0, 0.08, -0.53), m("metal", "d4a93c"), g, bevel=0.02)
    mb.box((0.45, 0.45, 0.3), T(0.85, -0.12, -0.15), m("paint", "6b4a2e"), g, bevel=0.08)
    mb.cyl(0.08, 0.5, T(0.75, 0.2, -0.15), m("metal", "c9ccd2"), g, seg=8)
    # Arme: Oberarm Hemd (hochgekrempelt), Unterarm Haut, Hand Arbeitshandschuh
    for side in ("Left", "Right"):
        mb.box((0.95, 1.15, 0.95), T(0, 0.02, 0), m("fabric", JAN_SHIRT), "Each%sUpperArm" % side, bevel=0.35, segments=3)
        mb.torus(0.44, 0.1, T(0, -0.48, 0), m("fabric", JAN_SHIRT), "Each%sUpperArm" % side, seg=16, segr=6)
        mb.cyl(0.78, 1.05, T(0, 0, 0), skin, "Each%sLowerArm" % side, seg=16, bevel=0.2, d2=0.86)
        mb.box((0.9, 0.42, 0.9), T(0, -0.02, 0), m("fabric", "f5c63c"), "Each%sHand" % side, bevel=0.18, segments=3)
        mb.cyl(0.92, 0.12, T(0, 0.2, 0), m("fabric", "e0a92a"), "Each%sHand" % side, seg=16)
        # Beine: Arbeitshose mit Kniepolster, Stiefel
        mb.box((0.95, 1.2, 0.95), T(0, 0, 0), m("fabric", JAN_PANTS), "Each%sUpperLeg" % side, bevel=0.3, segments=3)
        mb.box((0.92, 1.2, 0.92), T(0, 0, 0), m("fabric", JAN_PANTS), "Each%sLowerLeg" % side, bevel=0.3, segments=3)
        mb.box((0.6, 0.5, 0.12), T(0, 0.3, -0.48), m("rubber", "2b2e34"), "Each%sLowerLeg" % side, bevel=0.08)
        mb.box((0.95, 0.4, 1.25), T(0, 0.02, -0.12), m("rubber", JAN_BOOT), "Each%sFoot" % side, bevel=0.15, segments=3)
        mb.box((0.97, 0.1, 1.3), T(0, -0.15, -0.12), m("rubber", "2b2e34"), "Each%sFoot" % side, bevel=0.03)
    # Besen (Mitte = Stiel-Platzhalter in der linken Hand), Kopf unten vorne
    g = "EachBroomStick"
    bottom = V(0, -1.6, -0.6)
    top = V(0, 1.6, 0.6)
    mb.rod(bottom, top, 0.16, m("wood", "b07a4a"), g, seg=8)
    mb.sphere(0.22, T(top), m("paint", "d8343a"), g, seg=8, rings=5)
    head = look_at(bottom, bottom + (top - bottom))
    mb.box((1.3, 0.35, 0.45), T(bottom) @ RX(-0.36), m("paint", "d8343a"), g, bevel=0.08)
    for k in range(12):
        x = -0.55 + k * 0.1
        mb.box((0.06, 0.45, 0.32), T(bottom) @ RX(-0.36) @ T(x, -0.38, 0), m("fabric", "f5d76b"), g, bevel=0.0)


def _sy(s):
    from mathutils import Matrix
    return Matrix.Diagonal((1.0, s, 1.0, 1.0))


def _sz(s):
    from mathutils import Matrix
    return Matrix.Diagonal((1.0, 1.0, s, 1.0))


def preview_janitor(objs):
    rot = RX(math.pi / 2)
    inv = rot.inverted()
    for ob in objs:
        g = ob.name.split("__")[0]
        if g.startswith("Each") and g[4:] in R15_REST:
            ob.data.transform(rot @ T(R15_REST[g[4:]]) @ inv)  # Daten verschieben, damit die Kamera alles erfasst
            ob.data.update()


RIDES3["Janitor"] = (build_Janitor, {"yaw": 205, "pitch": 8, "dist": 1.3, "preview": preview_janitor})
