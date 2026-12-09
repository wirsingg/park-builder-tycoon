"""
Kachelbare (nahtlose) Texturen für die Park-Modelle, komplett prozedural mit numpy erzeugt.
Jede Textur liefert eine Farbkarte (RGB) und eine Höhenkarte, aus der eine Normal-Map berechnet wird.
Alles ist periodisch (FFT-Rauschen, Voronoi mit Wrap-Around), damit die Texturen beim Kacheln keine Nähte zeigen.
"""

import os
import numpy as np
from PIL import Image

RNG_SEED = 7


def rng(seed):
    return np.random.default_rng(RNG_SEED * 1000 + seed)


def hex_rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float32) / 255.0


# ---------------------------------------------------------------------------
# Rausch-Grundlagen (alle periodisch)
# ---------------------------------------------------------------------------
def fnoise(n, scale, seed, aniso=(1.0, 1.0)):
    """Periodisches Rauschen: weißes Rauschen im Frequenzraum tiefpassgefiltert. scale ~ Strukturgröße in Pixeln."""
    r = rng(seed)
    white = r.standard_normal((n, n))
    fy = np.fft.fftfreq(n)[:, None] * aniso[1]
    fx = np.fft.fftfreq(n)[None, :] * aniso[0]
    f = np.sqrt(fx * fx + fy * fy)
    sigma = 1.0 / max(scale, 1e-3)
    filt = np.exp(-(f / sigma) ** 2)
    out = np.real(np.fft.ifft2(np.fft.fft2(white) * filt))
    out -= out.mean()
    out /= (out.std() + 1e-9)
    return out


def fbm(n, base, seed, octaves=4):
    out = np.zeros((n, n))
    amp = 1.0
    total = 0.0
    for o in range(octaves):
        out += amp * fnoise(n, base / (2 ** o), seed + o * 17)
        total += amp
        amp *= 0.5
    return out / total


def voronoi(n, count, seed, jitter=1.0, grid=None):
    """Periodisches Voronoi: liefert (F1, F2-F1, Zellindex). Punkte optional als gejittertes Raster."""
    r = rng(seed)
    if grid:
        gx, gy = grid
        pts = []
        for j in range(gy):
            for i in range(gx):
                pts.append(((i + 0.5 + (r.random() - 0.5) * jitter) / gx, (j + 0.5 + (r.random() - 0.5) * jitter) / gy))
        pts = np.array(pts) * n
    else:
        pts = r.random((count, 2)) * n
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    f1 = np.full((n, n), 1e9, dtype=np.float32)
    f2 = np.full((n, n), 1e9, dtype=np.float32)
    idx = np.zeros((n, n), dtype=np.int32)
    for k, (px, py) in enumerate(pts):
        dx = np.abs(xx - px)
        dx = np.minimum(dx, n - dx)
        dy = np.abs(yy - py)
        dy = np.minimum(dy, n - dy)
        d = np.sqrt(dx * dx + dy * dy)
        closer = d < f1
        f2 = np.where(closer, f1, np.minimum(f2, d))
        idx = np.where(closer, k, idx)
        f1 = np.where(closer, d, f1)
    return f1, f2 - f1, idx


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)


def colorize(base_rgb, var, amount):
    """Farbe mit Helligkeitsvariation (var ~ N(0,1))."""
    c = np.asarray(base_rgb, dtype=np.float32)[None, None, :]
    return np.clip(c * (1.0 + amount * var[..., None]), 0, 1)


def lerp_rgb(a, b, t):
    a = np.asarray(a, dtype=np.float32)[None, None, :]
    b = np.asarray(b, dtype=np.float32)[None, None, :]
    return a + (b - a) * t[..., None]


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * 0.5
    dy = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * 0.5
    nx = -dx * strength
    ny = dy * strength
    nz = np.ones_like(h)
    length = np.sqrt(nx * nx + ny * ny + nz * nz)
    nrm = np.stack([nx / length, ny / length, nz / length], axis=-1)
    return nrm * 0.5 + 0.5


# ---------------------------------------------------------------------------
# Textur-Generatoren: geben (rgb[n,n,3] 0..1, height[n,n] 0..1, normalStrength) zurück
# ---------------------------------------------------------------------------
def tex_paint(n, color, seed, gloss=False):
    v = fbm(n, n / 3, seed, 3) * 0.035 + fnoise(n, 1.2, seed + 3) * 0.012
    rgb = colorize(hex_rgb(color), v, 1.0)
    h = fbm(n, n / 6, seed + 9, 2) * 0.1
    return rgb, h, 0.6


def tex_metal(n, color, seed):
    streak = fnoise(n, 30, seed, aniso=(0.04, 1.0))
    fine = fnoise(n, 1.5, seed + 2)
    v = streak * 0.05 + fine * 0.02 + fbm(n, n / 4, seed + 5, 2) * 0.03
    rgb = colorize(hex_rgb(color), v, 1.0)
    return rgb, streak * 0.05, 0.8


def tex_wood_planks(n, color, seed, planks=4, vertical=False):
    """Holzbohlen: planks Bretter pro Kachel, Fugen, Maserung, Bretter versetzt gestoßen."""
    r = rng(seed)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    if vertical:
        xx, yy = yy, xx
    ph = n / planks
    row = np.floor(yy / ph).astype(int)
    inrow = (yy % ph) / ph
    offsets = r.random(planks) * n
    shades = 1.0 + (r.random(planks) - 0.5) * 0.25
    xs = (xx + offsets[row]) % n
    # Stoßfuge pro Brett einmal pro Kachel
    joint = np.minimum(xs, n - xs) < 1.6
    grain = fnoise(n, 60, seed + 1, aniso=(0.03, 1.0)) if not vertical else fnoise(n, 60, seed + 1, aniso=(1.0, 0.03))
    rings = np.sin(grain * 6.0 + (yy if not vertical else xx) * 0.35) * 0.5 + 0.5
    knots_f1, _, _ = voronoi(n, 5, seed + 4)
    knots = smoothstep(9, 2, knots_f1)
    v = (rings - 0.5) * 0.22 + fnoise(n, 2, seed + 7) * 0.04 - knots * 0.35
    base = hex_rgb(color)
    rgb = colorize(base, v, 1.0) * shades[row][..., None]
    edge = smoothstep(0.0, 0.06, inrow) * smoothstep(1.0, 0.94, inrow)
    edge = np.where(joint, 0.0, edge)
    rgb = rgb * (0.45 + 0.55 * edge[..., None])
    h = edge * 0.8 + rings * 0.08 - knots * 0.1
    return np.clip(rgb, 0, 1), h, 3.0


def tex_wood(n, color, seed):
    """Massivholz/Balken mit Maserung längs (U-Richtung)."""
    grain = fnoise(n, 50, seed, aniso=(0.03, 1.0))
    yy = np.mgrid[0:n, 0:n][0].astype(np.float32)
    rings = np.sin(grain * 5.0 + yy * 0.5) * 0.5 + 0.5
    v = (rings - 0.5) * 0.25 + fnoise(n, 2, seed + 3) * 0.05
    rgb = colorize(hex_rgb(color), v, 1.0)
    return rgb, rings * 0.15, 1.5


def tex_bark(n, color, seed):
    ridges = fnoise(n, 18, seed, aniso=(0.08, 1.0))
    cracks = smoothstep(-0.3, -1.2, ridges)
    v = ridges * 0.18 + fnoise(n, 3, seed + 2) * 0.08 - cracks * 0.45
    rgb = colorize(hex_rgb(color), v, 1.0)
    return rgb, ridges * 0.5 - cracks * 0.5, 4.0


def tex_leaves(n, color, seed):
    f1, edge, idx = voronoi(n, 140, seed)
    r = rng(seed)
    cell_shade = (r.random(140) - 0.5)[idx]
    blob = smoothstep(12, 0, f1)
    v = cell_shade * 0.5 + blob * 0.35 - smoothstep(1.5, 0, edge) * 0.45 + fnoise(n, 2, seed + 5) * 0.1
    base = hex_rgb(color)
    rgb = colorize(base, v, 0.9)
    # leichte Gelbstich-Variation
    rgb = rgb * (1 + fnoise(n, 40, seed + 8)[..., None] * np.array([0.08, 0.03, -0.05]))
    return np.clip(rgb, 0, 1), blob * 0.6 + cell_shade * 0.3, 3.0


def tex_grass(n, color, seed):
    blades = fnoise(n, 1.2, seed, aniso=(1.0, 0.25))
    patches = fbm(n, n / 4, seed + 4, 3)
    v = blades * 0.12 + patches * 0.12
    rgb = colorize(hex_rgb(color), v, 1.0)
    return rgb, blades * 0.3, 1.5


def tex_stone_blocks(n, color, seed, rows=4, cols=2, mortar="#b9b2a6", rough=1.0):
    """Gemauerte Quader im Läuferverband."""
    r = rng(seed)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    bh = n / rows
    bw = n / cols
    row = np.floor(yy / bh).astype(int)
    xo = xx + (row % 2) * bw / 2
    col = np.floor((xo % n) / bw).astype(int)
    lx = (xo % bw) / bw
    ly = (yy % bh) / bh
    m = 0.035
    inside = smoothstep(0, m, lx) * smoothstep(1, 1 - m, lx) * smoothstep(0, m * cols / rows * 2, ly) * smoothstep(1, 1 - m * cols / rows * 2, ly)
    shade = (r.random((rows, cols + 1)) - 0.5) * 0.25
    s = shade[row % rows, col % (cols + 1)]
    v = s + fbm(n, 20, seed + 2, 3) * 0.08 * rough + fnoise(n, 1.5, seed + 3) * 0.05
    stone = colorize(hex_rgb(color), v, 1.0)
    mort = colorize(hex_rgb(mortar), fnoise(n, 2, seed + 6), 0.08)
    rgb = mort + (stone - mort) * inside[..., None]
    h = inside * (0.8 + fbm(n, 15, seed + 8, 2) * 0.1 * rough)
    return np.clip(rgb, 0, 1), h, 3.5


def tex_brick(n, color, seed, rows=8, cols=4):
    return tex_stone_blocks(n, color, seed, rows=rows, cols=cols, mortar="#d8d0c4", rough=0.6)


def tex_cobble(n, color, seed, count=36, mortar="#6f6a63"):
    f1, edge, idx = voronoi(n, count, seed, grid=(int(np.sqrt(count)), int(np.sqrt(count))), jitter=0.8)
    r = rng(seed)
    shade = (r.random(count) - 0.5)[idx] * 0.35
    dome = smoothstep(0, 9, edge)
    v = shade + fnoise(n, 2, seed + 4) * 0.06 + dome * 0.1
    stone = colorize(hex_rgb(color), v, 1.0)
    mort = colorize(hex_rgb(mortar), fnoise(n, 2, seed + 5), 0.1)
    rgb = mort + (stone - mort) * smoothstep(0.5, 3.0, edge)[..., None]
    return np.clip(rgb, 0, 1), dome, 4.0


def tex_concrete(n, color, seed, slabs=2):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    s = n / slabs
    gx = np.minimum(xx % s, s - (xx % s))
    gy = np.minimum(yy % s, s - (yy % s))
    groove = smoothstep(2.5, 0.5, np.minimum(gx, gy))
    v = fbm(n, n / 5, seed, 4) * 0.06 + fnoise(n, 1.0, seed + 1) * 0.05 - groove * 0.35
    rgb = colorize(hex_rgb(color), v, 1.0)
    return rgb, 1 - groove + fnoise(n, 1.5, seed + 3) * 0.05, 2.5


def tex_gravel(n, color, seed):
    f1, edge, idx = voronoi(n, 900, seed)
    r = rng(seed)
    shade = (r.random(900) - 0.5)[idx]
    pebble = smoothstep(0, 3, edge)
    v = shade * 0.4 + pebble * 0.15 - (1 - pebble) * 0.3
    rgb = colorize(hex_rgb(color), v, 1.0)
    return rgb, pebble, 3.0


def tex_marble(n, color, seed, vein="#9aa0ad"):
    t = fbm(n, n / 3, seed, 5)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    veins = np.abs(np.sin((xx + yy) / n * 2 * np.pi * 2 + t * 4.0))
    veinmask = smoothstep(0.12, 0.0, veins)
    rgb = lerp_rgb(hex_rgb(color), hex_rgb(vein), veinmask * 0.7)
    rgb = np.clip(rgb * (1 + fnoise(n, 40, seed + 2)[..., None] * 0.03), 0, 1)
    return rgb, veinmask * 0.05, 0.5


def tex_roof_tiles(n, color, seed, rows=6, cols=6):
    """Biberschwanz-Dachziegel (gerundete Unterkante)."""
    r = rng(seed)
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    th = n / rows
    tw = n / cols
    row = np.floor(yy / th).astype(int)
    xo = (xx + (row % 2) * tw / 2) % n
    col = np.floor(xo / tw).astype(int)
    lx = (xo % tw) / tw - 0.5
    ly = (yy % th) / th
    bottom = 1 - 0.35 * (1 - (2 * lx) ** 2)  # runde Unterkante
    inside = smoothstep(0.5, 0.44, np.abs(lx)) * smoothstep(bottom, bottom - 0.05, ly)
    shade = (r.random((rows, cols + 1)) - 0.5) * 0.22
    v = shade[row % rows, col % (cols + 1)] + ly * 0.15 + fnoise(n, 2, seed + 2) * 0.05
    tile = colorize(hex_rgb(color), v, 1.0)
    rgb = tile * (0.35 + 0.65 * inside[..., None])
    h = inside * (0.4 + ly * 0.6)
    return np.clip(rgb, 0, 1), h, 4.0


def tex_shingles(n, color, seed):
    return tex_roof_tiles(n, color, seed, rows=8, cols=5)


def tex_fabric(n, color, seed):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    weave = (np.sin(xx * np.pi / 2) * np.sin(yy * np.pi / 2)) * 0.5
    v = weave * 0.08 + fbm(n, n / 4, seed, 2) * 0.04
    rgb = colorize(hex_rgb(color), v, 1.0)
    return rgb, weave * 0.2 + 0.5, 1.0


def tex_rubber(n, color, seed):
    v = fnoise(n, 1.0, seed) * 0.04 + fbm(n, n / 5, seed + 1, 2) * 0.03
    return colorize(hex_rgb(color), v, 1.0), fnoise(n, 1.0, seed) * 0.05, 0.5


def tex_soil(n, color, seed):
    f1, edge, idx = voronoi(n, 400, seed)
    v = fbm(n, 30, seed + 1, 4) * 0.2 - smoothstep(1.5, 0, edge) * 0.2
    return colorize(hex_rgb(color), v, 1.0), smoothstep(0, 3, edge) * 0.5, 2.5


def tex_rock(n, color, seed):
    v = fbm(n, n / 4, seed, 5) * 0.22
    cracks = smoothstep(0.06, 0.0, np.abs(fnoise(n, 25, seed + 3))) * 0.35
    rgb = colorize(hex_rgb(color), v - cracks, 1.0)
    return rgb, v - cracks, 4.0


def tex_lava_rock(n, color, seed):
    rgb, h, s = tex_rock(n, color, seed)
    glow = smoothstep(0.05, 0.0, np.abs(fnoise(n, 30, seed + 9)))
    rgb = rgb + (np.array([1.0, 0.35, 0.05])[None, None, :] - rgb) * glow[..., None] * 0.9
    return np.clip(rgb, 0, 1), h, s


def tex_water(n, color, seed):
    f1, edge, idx = voronoi(n, 60, seed)
    caust = smoothstep(4, 0, edge)
    v = fbm(n, n / 4, seed + 1, 3) * 0.08 + caust * 0.25
    rgb = colorize(hex_rgb(color), v, 1.0)
    return np.clip(rgb, 0, 1), fbm(n, n / 6, seed + 2, 3) * 0.4, 2.0


def tex_sand(n, color, seed):
    v = fnoise(n, 1.0, seed) * 0.06 + fbm(n, n / 4, seed + 1, 3) * 0.06
    return colorize(hex_rgb(color), v, 1.0), fnoise(n, 1.0, seed) * 0.3, 1.0


def tex_tiles(n, color, seed, count=4, grout="#e8e4dc"):
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32)
    s = n / count
    gx = np.minimum(xx % s, s - (xx % s))
    gy = np.minimum(yy % s, s - (yy % s))
    inside = smoothstep(0.5, 2.5, np.minimum(gx, gy))
    v = fnoise(n, 1.5, seed) * 0.03 + fbm(n, n / 4, seed + 2, 2) * 0.03
    rgb = lerp_rgb(hex_rgb(grout), hex_rgb(color), inside)
    rgb = np.clip(rgb * (1 + v[..., None]), 0, 1)
    return rgb, inside, 2.0


GENERATORS = {
    "paint": (tex_paint, 256),
    "metal": (tex_metal, 256),
    "planks": (tex_wood_planks, 512),
    "planksV": (lambda n, c, s: tex_wood_planks(n, c, s, planks=6, vertical=True), 512),
    "wood": (tex_wood, 256),
    "bark": (tex_bark, 512),
    "leaves": (tex_leaves, 512),
    "grass": (tex_grass, 256),
    "stone": (tex_stone_blocks, 512),
    "brick": (tex_brick, 512),
    "cobble": (tex_cobble, 512),
    "concrete": (tex_concrete, 512),
    "gravel": (tex_gravel, 512),
    "marble": (tex_marble, 512),
    "rooftiles": (tex_roof_tiles, 512),
    "shingles": (tex_shingles, 512),
    "fabric": (tex_fabric, 256),
    "rubber": (tex_rubber, 256),
    "soil": (tex_soil, 256),
    "rock": (tex_rock, 512),
    "lavarock": (tex_lava_rock, 512),
    "water": (tex_water, 512),
    "sand": (tex_sand, 256),
    "tiles": (tex_tiles, 256),
}


def save_jpg(rgb, path, quality, half=False):
    """JPEG hält die FBX-Dateien klein (Roblox-Upload max. 20 MB, Git-Repo schlank)."""
    img = Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8), "RGB")
    if half and img.width > 256:
        img = img.resize((img.width // 2, img.height // 2), Image.LANCZOS)
    tmp = path + ".%d.tmp" % os.getpid()
    img.save(tmp, format="JPEG", quality=quality, optimize=True)
    os.replace(tmp, path)  # atomar, falls mehrere Prozesse gleichzeitig bauen


def write_texture(kind, color, out_dir, seed=1):
    """Erzeugt (falls nötig) Farb- und Normal-Map und gibt die Pfade zurück."""
    os.makedirs(out_dir, exist_ok=True)
    key = "%s_%s" % (kind, color.lstrip("#"))
    col_path = os.path.join(out_dir, key + "_col.jpg")
    nrm_path = os.path.join(out_dir, key + "_nrm.jpg")
    if os.path.exists(col_path) and os.path.exists(nrm_path):
        return col_path, nrm_path
    gen, n = GENERATORS[kind]
    rgb, h, strength = gen(n, color, seed + sum(map(ord, kind)) % 97)
    save_jpg(rgb, col_path, 88)
    h = (h - h.min()) / (h.max() - h.min() + 1e-9)
    nrm = normal_from_height(h * 6.0, strength)
    save_jpg(nrm, nrm_path, 90, half=True)
    return col_path, nrm_path


def write_custom(name, rgb, height, strength, out_dir):
    """Für Einzelmotive (z. B. Rosette, Stern, Regenbogen), die nicht gekachelt werden."""
    os.makedirs(out_dir, exist_ok=True)
    col_path = os.path.join(out_dir, name + "_col.jpg")
    nrm_path = os.path.join(out_dir, name + "_nrm.jpg")
    save_jpg(rgb, col_path, 90)
    h = (height - height.min()) / (height.max() - height.min() + 1e-9)
    save_jpg(normal_from_height(h * 6.0, strength), nrm_path, 90, half=True)
    return col_path, nrm_path
