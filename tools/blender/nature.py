"""Bäume, Pflanzen, Möbel, Wasser, Brücken und Wege (Maße = Platzhalter inkl. Deko-Skalierung)."""

import math
import random

import numpy as np

import textures
from common import P, RAINBOW, bush, flower, m, railing, rocks_cluster
from lib import ANG, RX, RY, RZ, T, TEX_DIR, V, look_at
from rides import _scale


# ---------------------------------------------------------------------------
# Bäume (Endgröße wie im Spiel nach der Deko-Skalierung)
# ---------------------------------------------------------------------------
def trunk(mb, base, top, d0, d1, seed, mat=None, bend=0.0):
    rnd = random.Random(seed)
    pts = []
    n = 6
    for k in range(n + 1):
        t = k / n
        p = V(base) + (V(top) - V(base)) * t
        p += V(math.sin(t * 3 + seed) * bend, 0, math.cos(t * 2.3 + seed) * bend) * t
        pts.append(p)
    # Konischer Stamm aus Segmenten
    for k in range(n):
        d = d0 + (d1 - d0) * (k / n)
        mb.rod(pts[k], pts[k + 1] + (pts[k + 1] - pts[k]) * 0.05, d, mat or m("bark", "6b4a32"), "Static", seg=10)
    return pts


def branch(mb, a, b, d, mat=None):
    mb.tube([V(a), (V(a) + V(b)) / 2 + V(0, 0.4, 0), V(b)], d / 2, mat or m("bark", "6b4a32"), "Static", seg=7)


def crown(mb, center, size, count, seed, color, spread=0.45, squash=0.85, subdiv=2):
    rnd = random.Random(seed)
    c = V(center)
    mb.blob(size, T(c), m("leaves", color), "Static", subdiv=subdiv, noise=0.16, seed=seed, squash=squash)
    for k in range(count):
        a = rnd.uniform(0, 2 * math.pi)
        e = rnd.uniform(-0.3, 0.9)
        r = size * spread
        p = c + V(math.cos(a) * r * math.cos(e), math.sin(e) * r * 0.7, math.sin(a) * r * math.cos(e))
        mb.blob(size * rnd.uniform(0.45, 0.65), T(p), m("leaves", color), "Static", subdiv=subdiv, noise=0.18, seed=seed * 13 + k, squash=squash)


def roots(mb, d, seed, count=4, length=0.7):
    rnd = random.Random(seed)
    for k in range(count):
        a = 2 * math.pi * k / count + rnd.uniform(-0.3, 0.3)
        mb.tube([V(0, 0.9, 0), V(math.cos(a) * d * 0.5, 0.35, math.sin(a) * d * 0.5), V(math.cos(a) * (d * 0.5 + length), 0.05, math.sin(a) * (d * 0.5 + length))], d * 0.18, m("bark", "6b4a32"), "Static", seg=6)


def build_TreeOak(mb):
    trunk(mb, (0, 0, 0), (0, 8.0, 0), 1.8, 1.0, 1, bend=0.25)
    roots(mb, 1.8, 1)
    branch(mb, (0, 6.0, 0), (2.4, 9.0, 0.8), 0.55)
    branch(mb, (0, 6.6, 0), (-2.2, 9.6, -0.6), 0.5)
    branch(mb, (0, 7.2, 0), (0.4, 10.0, -2.0), 0.45)
    crown(mb, (0, 10.8, 0), 7.0, 7, 11, "4f9a3c")
    crown(mb, (1.5, 12.6, 0.6), 4.2, 2, 12, "5aa845")


def build_TreeGiant(mb):
    trunk(mb, (0, 0, 0), (0, 11, 0), 2.7, 1.6, 2, bend=0.4)
    roots(mb, 2.7, 2, count=6, length=1.2)
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        branch(mb, (0, 8 + k * 0.6, 0), (math.cos(a) * 4.2, 12.5 + (k % 2), math.sin(a) * 4.2), 0.8)
    crown(mb, (0, 14.5, 0), 10.5, 9, 21, "3f8f39", spread=0.5)
    crown(mb, (3.2, 12.6, 1.5), 6.5, 3, 22, "57a84a")
    crown(mb, (-3.0, 13.2, -1.5), 6.8, 3, 23, "347d33")
    crown(mb, (0.5, 18.6, -0.5), 6.0, 3, 24, "5aa845")


def build_TreePine(mb):
    trunk(mb, (0, 0, 0), (0, 13.5, 0), 1.4, 0.4, 3)
    rnd = random.Random(3)
    tiers = [(2.6, 8.4, 3.0), (5.0, 6.8, 3.0), (7.4, 5.2, 2.8), (9.6, 3.8, 2.6), (11.6, 2.4, 2.4), (13.2, 1.2, 1.8)]
    for (y, d, h) in tiers:
        # Gezackter Ast-Kranz: Kegel mit unregelmäßigem Rand
        prof = [(0.01, y + h), (d * 0.22, y + h * 0.75), (d * 0.42, y + h * 0.35), (d / 2, y), (d * 0.35, y + 0.15), (0.01, y + 0.2)]
        mb.lathe(prof, RY(rnd.uniform(0, 6.28)), m("leaves", "2f6e3a"), "Static", seg=11)
        for k in range(9):
            a = 2 * math.pi * k / 9 + rnd.uniform(-0.2, 0.2)
            mb.cyl(0.9, d * 0.36, T(math.cos(a) * d * 0.33, y + 0.35, math.sin(a) * d * 0.33) @ RY(-a) @ RZ(math.pi / 2 + 0.35), m("leaves", "2a6435"), "Static", seg=5, bevel=0, d2=0.1)


def build_TreePalm(mb):
    pts = []
    for k in range(9):
        t = k / 8
        pts.append(V(math.sin(t * 1.6) * 1.6, t * 12.0, 0))
    for k in range(8):
        d = 1.2 - k * 0.06
        mb.rod(pts[k], pts[k + 1], d, m("bark", "8c6a45"), "Static", seg=9)
        mb.torus(d / 2, 0.08, T(pts[k] + V(0, 0.75, 0)), m("bark", "6b4a32"), "Static", seg=10, segr=4)
    top = pts[-1] + V(0, 0.3, 0)
    for k in range(4):
        mb.sphere(0.55, T(top + V(math.cos(k * 1.6) * 0.45, -0.5, math.sin(k * 1.6) * 0.45)), m("paint", "5b3a22"), "Static", seg=8, rings=6)
    for k in range(9):
        a = 2 * math.pi * k / 9
        d = V(math.cos(a), 0, math.sin(a))
        frond = [top, top + d * 2.0 + V(0, 1.0, 0), top + d * 4.0 + V(0, 0.6, 0), top + d * 5.6 + V(0, -0.8, 0)]
        mb.tube(frond, 0.09, m("paint", "4a7a2c"), "Static", seg=5)
        side = d.cross(V(0, 1, 0)).normalized()
        for j in range(1, 15):
            t = j / 15
            i0 = min(int(t * 3), 2)
            lt = t * 3 - i0
            p = frond[i0] + (frond[i0 + 1] - frond[i0]) * lt
            L = 1.3 * math.sin(math.pi * (0.15 + t * 0.85))
            for s in (-1, 1):
                q = p + side * s * L + V(0, -0.45 * t - 0.2, 0)
                mb.beam(p, q, 0.42, 0.05, m("leaves", "5ca33a"), "Static", up=(0, 1, 0), bevel=0)


def build_TreeCherry(mb):
    trunk(mb, (0, 0, 0), (0, 7.0, 0), 1.5, 0.9, 4, bend=0.35, mat=m("bark", "5a3a2c"))
    branch(mb, (0, 5.5, 0), (2.4, 8.6, 0.6), 0.45, m("bark", "5a3a2c"))
    branch(mb, (0, 6.0, 0), (-2.0, 9.0, -0.8), 0.45, m("bark", "5a3a2c"))
    crown(mb, (0, 9.6, 0), 6.6, 6, 31, "e57fae")
    crown(mb, (-1.6, 10.6, 1.0), 3.6, 2, 32, "f29cc4")
    crown(mb, (1.8, 10.2, -1.0), 3.6, 2, 33, "d9679c")
    # heruntergefallene Blüten
    rnd = random.Random(5)
    for k in range(18):
        a = rnd.uniform(0, 6.28)
        r = rnd.uniform(1.2, 3.4)
        mb.cyl(0.35, 0.04, T(math.cos(a) * r, 0.03, math.sin(a) * r), m("paint", "f7c1d9"), "Static", seg=5, bevel=0)


def build_Hedge(mb):
    """Hecke: Kern füllt das ganze 4x4-Feld (glatte Seiten -> nebeneinander nahtlos),
    die runden, buschigen Außenseiten sind EdgeXn/EdgeXp/EdgeZn/EdgeZp und verschwinden beim Verbinden."""
    S = "Static"
    leaf = m("leaves", "2f7a36")
    leaf2 = m("leaves", "3b8a3f")
    mb.box((4.0, 3.0, 4.0), T(0, 1.55, 0), leaf, S, bevel=0.04)
    mb.box((4.0, 0.25, 4.0), T(0, 0.12, 0), m("soil", "5a3d2a"), S, bevel=0.02)
    rnd = random.Random(8)
    # buschige Oberseite (bleibt innerhalb des Feldes, damit verbundene Hecken oben durchgehend wirken)
    for i in range(5):
        for j in range(5):
            p = (-1.6 + i * 0.8 + rnd.uniform(-0.1, 0.1), 3.0 + rnd.uniform(0, 0.2), -1.6 + j * 0.8 + rnd.uniform(-0.1, 0.1))
            mb.blob(1.0, T(p), leaf2 if (i + j) % 2 else leaf, S, subdiv=2, noise=0.12, seed=i * 5 + j, squash=0.65)
    # runde Außenseiten
    for name, axis, sgn in (("EdgeXn", "x", -1), ("EdgeXp", "x", 1), ("EdgeZn", "z", -1), ("EdgeZp", "z", 1)):
        for k in range(5):
            o = -1.6 + k * 0.8
            for yy in (0.7, 1.6, 2.5):
                off = 1.9 + rnd.uniform(-0.05, 0.05)
                pos = (sgn * off, yy + rnd.uniform(-0.1, 0.1), o) if axis == "x" else (o, yy + rnd.uniform(-0.1, 0.1), sgn * off)
                mb.blob(0.95, T(pos), leaf2 if (k + int(yy * 2)) % 2 else leaf, name, subdiv=2, noise=0.12, seed=100 + k * 7 + int(yy * 10) + len(name) + sgn, squash=0.9)
        # Rundung der oberen Kante
        pos = (sgn * 1.75, 3.0, 0) if axis == "x" else (0, 3.0, sgn * 1.75)
        size = (0.7, 0.6, 4.0) if axis == "x" else (4.0, 0.6, 0.7)
        mb.box(size, T(pos), leaf, name, bevel=0.28, segments=3)


def build_FlowerBed(mb):
    S = "Static"
    # Erde füllt das ganze 4x4-Feld: nebeneinander gebaute Beete verschmelzen nahtlos.
    # Steinkante je Seite als eigene Gruppe (EdgeXn/EdgeXp/EdgeZn/EdgeZp), der Server blendet gemeinsame Kanten aus.
    mb.box((3.96, 0.48, 3.96), T(0, 0.24, 0), m("soil", "4d3424"), S, bevel=0.02)
    stone = m("stone", "cfc4b2")
    for name, size, pos in (("EdgeXn", (0.35, 0.7, 4.0), (-1.825, 0.35, 0)), ("EdgeXp", (0.35, 0.7, 4.0), (1.825, 0.35, 0)),
                            ("EdgeZn", (4.0, 0.7, 0.35), (0, 0.35, -1.825)), ("EdgeZp", (4.0, 0.7, 0.35), (0, 0.35, 1.825))):
        mb.box(size, T(*pos), stone, name, bevel=0.08)
        # Kantensteine als Kappe
        long_x = size[0] > 1
        for k in range(5):
            o = -1.6 + k * 0.8
            q = (pos[0] + (o if long_x else 0), 0.72, pos[2] + (0 if long_x else o))
            mb.box((0.74 if long_x else 0.42, 0.1, 0.42 if long_x else 0.74), T(*q), m("stone", "e0d7c6"), name, bevel=0.04)
    rnd = random.Random(9)
    cols = ["red", "yellow", "pink", "purple", "white", "orange"]
    for i in range(6):
        for j in range(6):
            x = -1.5 + i * 0.6 + rnd.uniform(-0.08, 0.08)
            z = -1.5 + j * 0.6 + rnd.uniform(-0.08, 0.08)
            if (i + j) % 2 == 0:
                flower(mb, (x, 0.5, z), cols[(i * 2 + j) % 6], S, s=1.15)
            else:
                mb.blob(0.55, T(x, 0.68, z), m("leaves", "4f9a3c"), S, subdiv=1, noise=0.2, seed=i * 6 + j, squash=0.6)


def build_Bench(mb):
    S = "Static"
    # Endgröße (Skalierung 1.15): Sitz 3.9 breit auf y 1.38, Lehne hinten (-Z)
    for x in (-1.6, 1.6):
        # gusseiserne Seitenteile
        mb.tube([V(x, 0, 0.6), V(x, 0.7, 0.45), V(x, 1.25, 0.35)], 0.09, m("metal", "2b2f2a"), S, seg=6)
        mb.tube([V(x, 0, -0.55), V(x, 0.7, -0.3), V(x, 1.25, -0.25), V(x, 2.4, -0.7)], 0.09, m("metal", "2b2f2a"), S, seg=6)
        mb.tube([V(x, 1.6, 0.55), V(x, 1.75, 0.2), V(x, 1.6, -0.45)], 0.07, m("metal", "2b2f2a"), S, seg=6)
        mb.box((0.14, 0.12, 1.3), T(x, 1.22, 0.05), m("metal", "2b2f2a"), S, bevel=0.03)
    for k in range(4):
        mb.box((3.9, 0.12, 0.32), T(0, 1.32, 0.55 - k * 0.36), m("wood", "b07a4a"), S, bevel=0.04)
    for k in range(3):
        mb.box((3.9, 0.3, 0.1), T(0, 1.65 + k * 0.38, -0.42 - k * 0.1) @ RX(0.25), m("wood", "b07a4a"), S, bevel=0.03)


def build_Bin(mb):
    S = "Static"
    # Endgröße (Skalierung 1.2). Deckel = Gruppe "Lid", Scharnier hinten bei (0, 2.4, -0.9)
    mb.cyl(1.75, 2.2, T(0, 1.25, 0), m("metal", "2e6b3a"), S, seg=24, d2=1.65)
    for y in (0.4, 1.2, 2.0):
        mb.torus(0.86, 0.05, T(0, y, 0), m("metal", "1f4a28"), S, seg=24, segr=4)
    mb.torus(0.86, 0.08, T(0, 2.35, 0), m("metal", "1f4a28"), S, seg=24, segr=6)
    mb.cyl(1.55, 0.05, T(0, 2.2, 0), m("rubber", "151515"), S, seg=20)          # dunkles Inneres
    mb.blob(0.7, T(0.25, 2.25, 0.15), m("paint", "e8e4d8"), S, subdiv=1, noise=0.3, seed=3)  # Papierknäuel
    mb.box((0.7, 0.25, 0.08), T(0, 1.7, 0.85), m("paint", "f3f1ea"), S, bevel=0.02)   # Schild
    mb.cyl(1.0, 0.15, T(0, 0.08, 0), m("concrete", "9a948b"), S, seg=16)
    # Scharnier-Halter
    for x in (-0.35, 0.35):
        mb.box((0.18, 0.3, 0.18), T(x, 2.3, -0.92), m("metal", "steel"), S, bevel=0.03)
    L = "Lid"
    mb.lathe([(0.01, 2.36), (0.95, 2.36), (0.95, 2.45), (0.85, 2.6), (0.5, 2.75), (0.01, 2.8)], T(0, 0, 0), m("metal", "3a8a4a"), L, seg=24)
    mb.cyl(0.2, 0.7, T(0, 2.42, -0.9) @ RZ(math.pi / 2), m("metal", "steel"), L, seg=8)
    mb.tube([V(-0.3, 2.62, 0.55), V(-0.25, 2.85, 0.6), V(0.25, 2.85, 0.6), V(0.3, 2.62, 0.55)], 0.06, m("metal", "chrome"), L, seg=6)
    mb.box((0.45, 0.04, 0.45), T(0, 2.79, 0), m("paint", "f3f1ea"), L, bevel=0.0)


def build_Lamp(mb):
    S = "Static"
    # Endgröße (Skalierung 1.4): Mast 7, Leuchte bei 7.4
    mb.cyl(1.4, 0.3, T(0, 0.15, 0), m("metal", "2b2f2a"), S, seg=12)
    mb.lathe([(0.55, 0.3), (0.4, 0.9), (0.22, 1.4), (0.22, 1.5)], T(0, 0, 0), m("metal", "2b2f2a"), S, seg=12)
    mb.cyl(0.32, 5.6, T(0, 4.2, 0), m("metal", "2b2f2a"), S, seg=10, d2=0.24)
    for y in (2.0, 6.6):
        mb.torus(0.18, 0.06, T(0, y, 0), m("metal", "2b2f2a"), S, seg=10, segr=4)
    # Laterne
    mb.lathe([(0.25, 6.9), (0.55, 7.0), (0.75, 7.15)], T(0, 0, 0), m("metal", "2b2f2a"), S, seg=6)
    mb.cyl(1.2, 1.0, T(0, 7.7, 0), m("glass", "fff1c8"), S, seg=6, d2=1.5, bevel=0)
    mb.sphere(0.6, T(0, 7.6, 0), m("neon", "ffe3a0"), S, seg=8, rings=5)
    for k in range(6):
        a = 2 * math.pi * k / 6
        mb.rod((math.cos(a) * 0.6, 7.2, math.sin(a) * 0.6), (math.cos(a) * 0.76, 8.2, math.sin(a) * 0.76), 0.06, m("metal", "2b2f2a"), S, seg=4)
    mb.lathe([(0.85, 8.2), (0.95, 8.3), (0.4, 8.8), (0.01, 9.0)], T(0, 0, 0), m("metal", "2b2f2a"), S, seg=6)
    mb.sphere(0.2, T(0, 9.1, 0), m("metal", "2b2f2a"), S, seg=6, rings=4)


def build_Fountain(mb):
    S = "Static"
    # Becken d 7.2, Höhe 1.2; Schale oben bei y 3.2 d 2.6; Wasserstrahl kommt vom Spiel (Partikel)
    mb.lathe([(3.65, 0.0), (3.7, 1.1), (3.4, 1.25), (3.2, 1.25), (3.15, 0.4), (0.01, 0.4)], T(0, 0, 0), m("stone", "c9c0ae"), S, seg=40)
    mb.cyl(6.4, 0.1, T(0, 1.0, 0), m("water", "3f9fd8"), S, seg=40, bevel=0)
    mb.lathe([(0.75, 0.4), (0.55, 1.2), (0.4, 2.4), (0.6, 2.9)], T(0, 0, 0), m("stone", "c9c0ae"), S, seg=16)
    mb.lathe([(0.5, 2.9), (1.3, 3.1), (1.4, 3.45), (1.2, 3.45), (0.2, 3.2), (0.01, 3.2)], T(0, 0, 0), m("stone", "d8d0c0"), S, seg=24)
    mb.cyl(2.3, 0.06, T(0, 3.35, 0), m("water", "3f9fd8"), S, seg=24, bevel=0)
    mb.lathe([(0.2, 3.3), (0.25, 3.7), (0.1, 3.9)], T(0, 0, 0), m("metal", "brass"), S, seg=10)
    # herabfallende Wasser-Vorhänge von der Schale
    mb.lathe([(1.35, 3.3), (1.55, 2.4), (1.7, 1.1)], T(0, 0, 0), m("glass", "bfe6ff"), S, seg=24)
    for k in range(8):
        a = 2 * math.pi * k / 8
        flower(mb, (math.cos(a) * 3.55, 1.25, math.sin(a) * 3.55), RAINBOW[k], S, s=0.8)


# ---------------------------------------------------------------------------
# Wasser
# ---------------------------------------------------------------------------
def water_body(mb, diameter, seed, rock_count=0, rim=True):
    S = "Static"
    # Ufer (Sand), Wasser-Oberfläche und dunkler Grund – flach wie im Platzhalter (y 0.06 .. 0.23)
    mb.cyl(diameter + 1.2, 0.12, T(0, 0.06, 0), m("sand", "dcc796"), S, seg=40, bevel=0.03)
    mb.cyl(diameter * 0.98, 0.05, T(0, 0.135, 0), m("soil", "2f5a6a"), S, seg=40, bevel=0)
    mb.cyl(diameter, 0.06, T(0, 0.2, 0), m("water", "3fa7e0"), S, seg=40, bevel=0)
    if rim:
        rnd = random.Random(seed)
        n = int(diameter * 1.6)
        for k in range(n):
            a = 2 * math.pi * k / n + rnd.uniform(-0.05, 0.05)
            r = diameter / 2 + 0.3
            d = rnd.uniform(0.6, 1.0)
            mb.blob(d, T(math.cos(a) * r, 0.15, math.sin(a) * r) @ RY(rnd.uniform(0, 6)), m("rock", "9a948b"), S, subdiv=1, noise=0.25, seed=seed * 50 + k, squash=0.55)


def lily(mb, x, z, seed):
    rnd = random.Random(seed)
    mb.lathe([(0.01, 0.0), (0.6, 0.0)], T(x, 0.25, z), m("leaves", "3f9b46"), "Static", seg=16, arc=2 * math.pi * 0.9)
    if rnd.random() < 0.6:
        for k in range(6):
            a = 2 * math.pi * k / 6
            mb.sphere(0.22, T(x + 0.15 + math.cos(a) * 0.12, 0.33, z + math.sin(a) * 0.12) @ RY(-a) @ _scale(1.6, 0.6, 0.8), m("paint", "f7b6d2"), "Static", seg=6, rings=4)
        mb.sphere(0.12, T(x + 0.15, 0.38, z), m("paint", "f5c63c"), "Static", seg=6, rings=4)


def reeds(mb, x, z, seed):
    rnd = random.Random(seed)
    for k in range(7):
        px, pz = x + rnd.uniform(-0.7, 0.7), z + rnd.uniform(-0.7, 0.7)
        h = rnd.uniform(1.6, 2.8)
        mb.tube([V(px, 0, pz), V(px + rnd.uniform(-0.15, 0.15), h, pz + rnd.uniform(-0.15, 0.15))], 0.05, m("paint", "4f7f35"), "Static", seg=4)
        if k % 2 == 0:
            mb.cyl(0.2, 0.55, T(px, h - 0.2, pz), m("paint", "6b4a2c"), "Static", seg=6)


def build_Water(mb):
    water_body(mb, 5.9, 1, rim=False)


def build_PondSmall(mb):
    water_body(mb, 11.4, 2)
    lily(mb, 2.2, -1.5, 1)
    lily(mb, -2.6, 1.8, 2)
    lily(mb, 0.8, 2.9, 3)
    reeds(mb, -4.4, -3.4, 4)
    rocks_cluster(mb, (4.6, 0, 3.4), 3, 1.2, 5, m("rock", "8f877b"), spread=0.6)


def build_PondLarge(mb):
    water_body(mb, 19.2, 3)
    for k in range(7):
        a = k / 7 * math.pi * 2 + 0.3
        r = 4 + (k % 3) * 2
        lily(mb, math.cos(a) * r, math.sin(a) * r, 10 + k)
    reeds(mb, -7.5, -5, 20)
    reeds(mb, 7, 6, 21)
    reeds(mb, 8, -4, 22)
    rocks_cluster(mb, (-8, 0, 4.5), 4, 1.5, 23, m("rock", "8f877b"), spread=0.9)
    # kleine Insel mit Busch und Stein
    mb.cyl(3.2, 0.3, T(-3, 0.3, 3), m("grass", "6cb24a"), "Static", seg=20, bevel=0.1)
    bush(mb, (-3, 0.45, 3), 1.8, 24)
    flower(mb, (-2.2, 0.45, 2.4), "yellow", "Static")


# ---------------------------------------------------------------------------
# Brücken
# ---------------------------------------------------------------------------
def build_BridgeWood(mb):
    S = "Static"
    # Steg 4 breit; Geländer je Seite als Gruppe RailXn/RailXp (fallen weg, wenn Brücken nebeneinander liegen)
    for i in range(8):
        mb.box((4.0, 0.22, 0.46), T(0, 0.6, -1.75 + i * 0.5) @ RY((i % 3 - 1) * 0.012), m("wood", "b07a4a" if i % 2 == 0 else "9c6a3e"), S, bevel=0.04)
    for x in (-1.3, 0, 1.3):
        mb.box((0.35, 0.4, 4.0), T(x, 0.3, 0), m("wood", "6e4528"), S, bevel=0.04)
    for name, x in (("RailXn", -1.85), ("RailXp", 1.85)):
        for z in (-1.7, 0, 1.7):
            mb.box((0.3, 1.6, 0.3), T(x, 1.2, z), m("wood", "6e4528"), name, bevel=0.05)
            mb.box((0.3, 1.0, 0.3), T(x, -0.1, z), m("wood", "5a3820"), name, bevel=0.05)
        mb.box((0.26, 0.2, 4.0), T(x, 1.95, 0), m("wood", "b07a4a"), name, bevel=0.05)
        mb.tube([V(x, 1.45, -1.7), V(x, 1.25, -0.85), V(x, 1.45, 0), V(x, 1.25, 0.85), V(x, 1.45, 1.7)], 0.05, m("fabric", "c9a66b"), name, seg=5)


def build_BridgeStone(mb):
    S = "Static"
    h = 1.6
    # Bogenbrücke: Fahrbahn als Kurve (Rampen + Scheitel), seitlich Quaderwände mit Bogenöffnung
    prof = []
    for k in range(25):
        z = -6 + 12 * k / 24
        y = 0.3 + (h + 0.05 - 0.3) * math.cos(min(1.0, max(0.0, (abs(z) - 2.1) / 3.9)) * math.pi / 2) ** 1.2 if abs(z) > 2.1 else h + 0.05
        prof.append((z, y))
    for i in range(len(prof) - 1):
        z0, y0 = prof[i]
        z1, y1 = prof[i + 1]
        mb.beam((0, y0, z0), (0, y1, z1), 4.0, 0.4, m("cobble", "a8a196"), S, bevel=0.02)
        for name, x in (("RailXn", -1.8), ("RailXp", 1.8)):
            mb.beam((x, y0 + 0.6, z0), (x, y1 + 0.6, z1), 0.4, 0.85, m("stone", "c9c0ae"), name, bevel=0.03)
    # Seitenwände: Bogen aus Quadersteinen
    for x in (-1.77, 1.77):
        for k in range(11):
            a0 = math.pi * k / 11
            a1 = math.pi * (k + 1) / 11
            p0 = V(x, math.sin(a0) * 1.35 - 0.3, -math.cos(a0) * 3.2)
            p1 = V(x, math.sin(a1) * 1.35 - 0.3, -math.cos(a1) * 3.2)
            mb.beam(p0, p1, 0.45, 0.55, m("stone", "b9b09f"), S, bevel=0.04)
        for z in (-3.7, 3.7):
            mb.box((0.45, 1.6, 1.4), T(x, 0.25, z), m("stone", "b9b09f"), S, bevel=0.05)
        # Zwickelmauer zwischen Bogen und Fahrbahn
        for k in range(16):
            z = -4.0 + 8.0 * (k + 0.5) / 16
            arch_y = -0.3 + 1.35 * math.sqrt(max(0.0, 1 - (z / 3.2) ** 2)) if abs(z) < 3.2 else -0.3
            deck_y = 0.3 + (h + 0.05 - 0.3) * math.cos(min(1.0, max(0.0, (abs(z) - 2.1) / 3.9)) * math.pi / 2) ** 1.2 if abs(z) > 2.1 else h + 0.05
            hh = deck_y - 0.2 - arch_y
            if hh > 0.05:
                mb.box((0.4, hh, 0.52), T(x, arch_y + hh / 2, z), m("stone", "b9b09f"), S, bevel=0.0)
    # Zierkugeln auf der Brüstung
    for name, x in (("RailXn", -1.8), ("RailXp", 1.8)):
        for z in (-5.6, 5.6):
            mb.box((0.6, 1.3, 0.6), T(x, 0.85, z), m("stone", "d8d0c0"), name, bevel=0.06)
            mb.sphere(0.6, T(x, 1.8, z), m("stone", "d8d0c0"), name, seg=10, rings=6)
        mb.sphere(0.6, T(x, h + 1.4, 0), m("paint", "f5c63c"), name, seg=10, rings=6)


# ---------------------------------------------------------------------------
# Wege (1 x 1 Feld = 4 x 4 Studs, Oberseite auf 0.3)
# ---------------------------------------------------------------------------
def path_tile(mb, top_mat, side_mat=None, custom=False):
    # Eine einzige Platte (ein MeshPart pro Weg-Feld), Oberseite auf 0.3
    mb.box((4.0, 0.3, 4.0), T(0, 0.15, 0), top_mat, "Static", bevel=0.03)


def _motif(name, fn, n=512):
    rgb, h, s = fn(n)
    textures.write_custom(name, rgb, h, s, TEX_DIR)


def _mk_checker(n):
    yy, xx = np.mgrid[0:n, 0:n] / n
    a = ((xx * 2).astype(int) + (yy * 2).astype(int)) % 2
    base, h, _ = textures.tex_marble(n, "#f6f3ee", 3)
    pink, _, _ = textures.tex_marble(n, "#ef8fb7", 4, vein="#d26e98")
    rgb = np.where(a[..., None] == 1, pink, base)
    g = np.minimum(np.abs(xx * 2 - np.round(xx * 2)), np.abs(yy * 2 - np.round(yy * 2)))
    grout = textures.smoothstep(0.012, 0.0, g)
    rgb = rgb * (1 - grout[..., None] * 0.35)
    return rgb, 1 - grout, 2.0


def _mk_rainbow(n):
    yy, xx = np.mgrid[0:n, 0:n] / n
    cols = ["#e84a4f", "#f39a3a", "#f5d13c", "#8fcf4a", "#3f8fe0", "#8a52c8"]
    idx = np.clip((xx * 6).astype(int), 0, 5)
    base = np.zeros((n, n, 3))
    for i, c in enumerate(cols):
        t, _, _ = textures.tex_paint(n, c, 20 + i)
        base = np.where((idx == i)[..., None], t, base)
    g = np.abs(xx * 6 - np.round(xx * 6))
    grout = textures.smoothstep(0.03, 0.0, g)
    rgb = base * (1 - grout[..., None] * 0.3)
    return rgb, 1 - grout, 1.5


def _mk_star(n):
    yy, xx = (np.mgrid[0:n, 0:n] / n - 0.5) * 2
    base, _, _ = textures.tex_tiles(n, "#2d3470", 5, count=1, grout="#1d2250")
    r = np.sqrt(xx ** 2 + yy ** 2)
    a = np.arctan2(yy, xx)
    star_r = 0.55 + 0.3 * np.cos(5 * (a + np.pi / 2))
    star = textures.smoothstep(0.02, -0.02, r * (1.4 - 0.35 * np.cos(5 * (a + np.pi / 2))) - 0.55)
    gold, _, _ = textures.tex_metal(n, "#f2c94c", 6)
    rgb = base + (gold - base) * star[..., None]
    rng = np.random.default_rng(3)
    for _ in range(30):
        x0, y0 = rng.random(2) * 2 - 1
        d = np.sqrt((xx - x0) ** 2 + (yy - y0) ** 2)
        rgb = np.maximum(rgb, textures.smoothstep(0.02, 0.0, d)[..., None] * np.array([1, 1, 0.85]))
    return rgb, star, 2.0


def _mk_marble(n):
    yy, xx = (np.mgrid[0:n, 0:n] / n - 0.5) * 2
    base, _, _ = textures.tex_marble(n, "#f2f0ec", 7)
    blue, _, _ = textures.tex_marble(n, "#3f7fd0", 8, vein="#2a5ea8")
    gold, _, _ = textures.tex_marble(n, "#f2c94c", 9, vein="#c9a040")
    r = np.sqrt(xx ** 2 + yy ** 2)
    a = np.arctan2(yy, xx)
    ring = (r < 0.85) & (r > 0.55)
    petals = r < (0.55 * (0.6 + 0.4 * np.abs(np.cos(4 * a))))
    rgb = np.where(ring[..., None], blue, base)
    rgb = np.where(petals[..., None], gold, rgb)
    edge = textures.smoothstep(0.015, 0.0, np.abs(r - 0.85)) + textures.smoothstep(0.015, 0.0, np.abs(r - 0.55))
    rgb = rgb * (1 - np.clip(edge, 0, 1)[..., None] * 0.4)
    return rgb, ring * 0.5 + petals * 0.8, 1.5


def _mk_candy(n):
    yy, xx = np.mgrid[0:n, 0:n] / n
    base, _, _ = textures.tex_tiles(n, "#bff3e3", 11, count=2, grout="#f4fff9")
    rgb = base.copy()
    h = np.zeros((n, n))
    dots = [(0.25, 0.25, "#ef7fb4"), (0.75, 0.25, "#f5c63c"), (0.25, 0.75, "#8a52c8"), (0.75, 0.75, "#ef7fb4"), (0.5, 0.5, "#ffffff")]
    for (x0, y0, c) in dots:
        d = np.sqrt((xx - x0) ** 2 + (yy - y0) ** 2)
        mask = textures.smoothstep(0.17, 0.15, d)
        spiral = (np.sin(np.arctan2(yy - y0, xx - x0) * 3 + d * 60) > 0)
        col = np.where(spiral[..., None], textures.hex_rgb(c), np.array([1.0, 1.0, 1.0]))
        rgb = rgb * (1 - mask[..., None]) + col * mask[..., None]
        h = np.maximum(h, mask)
    return rgb, h, 2.5


def build_PathPaved(mb):
    path_tile(mb, m("concrete", "cbbfae"))


def build_PathGravel(mb):
    path_tile(mb, m("gravel", "e0d4b6"), m("soil", "8a7356"))


def build_PathWood(mb):
    path_tile(mb, m("planks", "b07a4a"), m("wood", "6e4528"))


def build_PathCobble(mb):
    path_tile(mb, m("cobble", "a7a29a"))


def build_PathBrick(mb):
    path_tile(mb, m("brick", "b85a40"))


def build_PathChecker(mb):
    _motif("PathChecker", _mk_checker)
    path_tile(mb, "img_PathChecker", custom=True)


def build_PathMarble(mb):
    _motif("PathMarble", _mk_marble)
    path_tile(mb, "img_PathMarble", m("marble", "e8e4dc"), custom=True)


def build_PathRainbow(mb):
    _motif("PathRainbow", _mk_rainbow)
    path_tile(mb, "img_PathRainbow", custom=True)


def build_PathStar(mb):
    _motif("PathStar", _mk_star)
    path_tile(mb, "img_PathStar", m("paint", "1d2250"), custom=True)


def build_PathCandy(mb):
    _motif("PathCandy", _mk_candy)
    path_tile(mb, "img_PathCandy", custom=True)


TILE_VIEW = {"yaw": 30, "pitch": 50, "dist": 1.3}
NATURE = {
    "TreeOak": (build_TreeOak, {}),
    "TreePine": (build_TreePine, {}),
    "TreePalm": (build_TreePalm, {}),
    "TreeCherry": (build_TreeCherry, {}),
    "TreeGiant": (build_TreeGiant, {}),
    "Hedge": (build_Hedge, {}),
    "FlowerBed": (build_FlowerBed, {"pitch": 40}),
    "Bench": (build_Bench, {"yaw": 30}),
    "Bin": (build_Bin, {}),
    "Lamp": (build_Lamp, {}),
    "Fountain": (build_Fountain, {"pitch": 30}),
    "Water": (build_Water, {"pitch": 40}),
    "PondSmall": (build_PondSmall, {"pitch": 40}),
    "PondLarge": (build_PondLarge, {"pitch": 40}),
    "BridgeWood": (build_BridgeWood, {"pitch": 25}),
    "BridgeStone": (build_BridgeStone, {"yaw": 60, "pitch": 20}),
    "PathPaved": (build_PathPaved, TILE_VIEW),
    "PathGravel": (build_PathGravel, TILE_VIEW),
    "PathWood": (build_PathWood, TILE_VIEW),
    "PathCobble": (build_PathCobble, TILE_VIEW),
    "PathBrick": (build_PathBrick, TILE_VIEW),
    "PathChecker": (build_PathChecker, TILE_VIEW),
    "PathMarble": (build_PathMarble, TILE_VIEW),
    "PathRainbow": (build_PathRainbow, TILE_VIEW),
    "PathStar": (build_PathStar, TILE_VIEW),
    "PathCandy": (build_PathCandy, TILE_VIEW),
}
