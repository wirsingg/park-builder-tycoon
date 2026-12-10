"""
Blender-Werkzeugkasten für die Park-Builder-Tycoon-Modelle.

Alles wird in ROBLOX-Koordinaten gebaut (X rechts, Y oben, Vorderseite = +Z, 1 Einheit = 1 Stud).
Erst vor Export/Render wird die ganze Szene um +90° um X gedreht (Roblox (x,y,z) -> Blender (x,-z,y)).

Geometrie wird nicht als tausende Einzelobjekte angelegt, sondern pro (Gruppe, Material) in ein
gemeinsames bmesh gesammelt. Jedes Ergebnis-Objekt heißt "<Gruppe>__<material>", z. B. "Rotor__planks_b5814f".
  Gruppe  = Name des Unter-Modells im Spiel ("Static" = fest, "Rotor", "Horse3", "Car2", "Wheel", ...)
  Material = "<art>_<hexfarbe>". Sonderarten: neon (leuchtet), glass (durchsichtig).
Dazu kommen drei Marker-Würfel (_Origin, _AxisX, _AxisZ), aus denen das Spiel Lage, Drehung und
Maßstab nach dem Roblox-Import exakt zurückrechnet.
"""

import math
import os

import bpy  # noqa: muss vor bmesh geladen werden
import bmesh
from mathutils import Matrix, Vector

import textures

HERE = os.path.dirname(os.path.abspath(__file__))
TEX_DIR = os.path.join(HERE, "out", "textures")

# Stud-Größe einer Texturkachel je Materialart
TILE = {
    "paint": 8, "metal": 4, "planks": 4, "planksV": 4, "wood": 3, "bark": 3, "leaves": 5,
    "grass": 6, "stone": 6, "brick": 4, "cobble": 4, "concrete": 8, "gravel": 4, "marble": 8,
    "rooftiles": 4, "shingles": 4, "fabric": 2, "rubber": 4, "soil": 4, "rock": 8, "lavarock": 8,
    "water": 12, "sand": 6, "tiles": 4,
}
ROUGH = {"metal": 0.35, "paint": 0.45, "rubber": 0.85, "marble": 0.2, "water": 0.05, "tiles": 0.3}
METAL = {"metal": 0.9}

MAX_TRIS = 9000  # Roblox erlaubt 20.000 Dreiecke pro MeshPart, wir bleiben deutlich darunter


# ---------------------------------------------------------------------------
# Mathe-Helfer (Roblox-Konventionen)
# ---------------------------------------------------------------------------
def V(x, y=None, z=None):
    if y is None:
        return Vector(x)
    return Vector((x, y, z))


def T(x, y=0.0, z=0.0):
    if isinstance(x, (Vector, tuple, list)):
        return Matrix.Translation(Vector(x))
    return Matrix.Translation((x, y, z))


def RX(a):
    return Matrix.Rotation(a, 4, "X")


def RY(a):
    return Matrix.Rotation(a, 4, "Y")


def RZ(a):
    return Matrix.Rotation(a, 4, "Z")


def ANG(rx, ry, rz):
    """Wie CFrame.Angles(rx, ry, rz)."""
    return RX(rx) @ RY(ry) @ RZ(rz)


def look_at(pos, target, up=(0, 1, 0)):
    """Wie CFrame.lookAt: -Z zeigt zum Ziel."""
    pos = Vector(pos)
    f = (Vector(target) - pos).normalized()
    up = Vector(up)
    if abs(f.dot(up)) > 0.999:
        up = Vector((1, 0, 0))
    right = f.cross(up).normalized()
    upv = right.cross(f).normalized()
    m = Matrix.Identity(4)
    m.col[0][:3] = right
    m.col[1][:3] = upv
    m.col[2][:3] = -f
    m.col[3][:3] = pos
    return m


def lerp(a, b, t):
    return a + (b - a) * t


# ---------------------------------------------------------------------------
# Modell-Sammler
# ---------------------------------------------------------------------------
class ModelBuilder:
    def __init__(self, name):
        self.name = name
        self.parts = {}  # (group, mat, bucket) -> bmesh
        # bucket != 0 trennt sonst gleiche Gruppe+Material in eigene Teile (z. B. je Kart-Rad ein Reifen)
        self.bucket = 0

    def _bm(self, group, mat):
        key = (group, mat, self.bucket)
        if key not in self.parts:
            bm = bmesh.new()
            bm.loops.layers.uv.new("UVMap")
            self.parts[key] = bm
        return self.parts[key]

    # Fügt ein lokal gebautes bmesh mit Transformation hinzu und berechnet UVs
    def add(self, src, matrix, mat, group="Static", uv="box", uv_rot=False):
        kind = mat.split("_")[0]
        tile = TILE.get(kind, 4)
        # UVs im lokalen Raum, aber skaliert in Studs (Skalierung der Matrix einbeziehen)
        sx = matrix.col[0].to_3d().length
        sy = matrix.col[1].to_3d().length
        sz = matrix.col[2].to_3d().length
        src.normal_update()
        ext = [0, 0, 0]
        if src.verts:
            for i in range(3):
                vals = [v.co[i] for v in src.verts]
                ext[i] = (max(vals) - min(vals)) * (sx, sy, sz)[i]
        uvl = src.loops.layers.uv.get("UVMap") or src.loops.layers.uv.new("UVMap")
        for f in src.faces:
            n = f.normal
            for loop in f.loops:
                co = loop.vert.co
                p = Vector((co.x * sx, co.y * sy, co.z * sz))
                if uv == "cyl":
                    ang = math.atan2(co.z, co.x)
                    r = math.hypot(p.x, p.z)
                    if abs(n.y) > 0.8:
                        u, v = p.x, p.z
                    else:
                        u, v = ang * max(r, 0.3), p.y
                elif uv == "top":
                    u, v = p.x, p.z
                else:
                    ax = max(range(3), key=lambda i: abs(n[i]))
                    others = [i for i in range(3) if i != ax]
                    a, b = others
                    if ext[b] > ext[a]:
                        a, b = b, a
                    u, v = p[a], p[b]
                if uv_rot:
                    u, v = v, u
                if kind == "img":
                    # Einzelmotiv: genau einmal über 4 x 4 Studs, mittig
                    loop[uvl].uv = (u / 4.0 + 0.5, v / 4.0 + 0.5)
                    continue
                loop[uvl].uv = (u / tile, v / tile)
        dst = self._bm(group, mat)
        tmp = bpy.data.meshes.new("tmp")
        src.transform(matrix)
        src.to_mesh(tmp)
        dst.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        src.free()

    # -------------------------------------------------------------------
    # Grundformen (alle mit Matrix m in Modell-Koordinaten)
    # -------------------------------------------------------------------
    def box(self, size, m, mat, group="Static", bevel=0.06, segments=2, uv_rot=False):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
        b = min(bevel, min(size) * 0.45)
        if b > 0.001:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=segments, affect="EDGES", profile=0.5, clamp_overlap=True)
        self.add(bm, m, mat, group, uv_rot=uv_rot)

    def cyl(self, d, h, m, mat, group="Static", seg=20, bevel=0.04, d2=None, caps=True):
        """Zylinder/Kegelstumpf entlang lokaler Y-Achse, zentriert."""
        r1 = d / 2
        r2 = (d2 if d2 is not None else d) / 2
        prof = []
        if caps:
            prof.append((0.0, -h / 2))
        if bevel > 0 and caps:
            bv = min(bevel, h * 0.3, r1 * 0.3)
            prof += [(r1 - bv, -h / 2), (r1, -h / 2 + bv), (r2, h / 2 - bv), (r2 - bv, h / 2)]
        else:
            prof += [(r1, -h / 2), (r2, h / 2)]
        if caps:
            prof.append((0.0, h / 2))
        self.lathe(prof, m, mat, group, seg=seg)

    def lathe(self, profile, m, mat, group="Static", seg=24, arc=2 * math.pi, uv="cyl"):
        """Rotationskörper: profile = [(radius, y), ...] von unten nach oben."""
        bm = bmesh.new()
        full = abs(arc - 2 * math.pi) < 1e-6
        steps = seg if full else seg + 1
        rings = []
        for (r, y) in profile:
            ring = []
            if r < 1e-6:
                ring = [bm.verts.new((0, y, 0))] * steps
            else:
                for i in range(steps):
                    a = arc * i / seg
                    ring.append(bm.verts.new((math.cos(a) * r, y, math.sin(a) * r)))
            rings.append(ring)
        for j in range(len(rings) - 1):
            ra, rb = rings[j], rings[j + 1]
            count = seg
            for i in range(count):
                i2 = (i + 1) % steps if full else i + 1
                quad = [ra[i], rb[i], rb[i2], ra[i2]]
                uniq = []
                for v in quad:
                    if v not in uniq:
                        uniq.append(v)
                if len(uniq) >= 3:
                    try:
                        bm.faces.new(uniq)
                    except ValueError:
                        pass
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.add(bm, m, mat, group, uv=uv)

    def sphere(self, d, m, mat, group="Static", seg=16, rings=10, squash=1.0, noise=0.0, seed=0):
        prof = []
        for i in range(rings + 1):
            t = math.pi * i / rings - math.pi / 2
            prof.append((math.cos(t) * d / 2 if 0 < i < rings else 0.0, math.sin(t) * d / 2 * squash))
        if noise <= 0:
            self.lathe(prof, m, mat, group, seg=seg)
            return
        self.blob(d, m, mat, group, noise=noise, seed=seed, squash=squash)

    def blob(self, d, m, mat, group="Static", subdiv=2, noise=0.18, seed=0, squash=1.0):
        """Unregelmäßige Kugel (Blätterbüschel, Felsen)."""
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=d / 2)
        import random
        rnd = random.Random(seed)
        offs = [(rnd.uniform(0, 6.28), rnd.uniform(0, 6.28), rnd.uniform(0, 6.28)) for _ in range(3)]
        for v in bm.verts:
            p = v.co.normalized()
            k = 0
            for i, (a, b, c) in enumerate(offs):
                f = 2 + i * 2.3
                k += math.sin(p.x * f + a) * math.sin(p.y * f + b) * math.sin(p.z * f + c) / (i + 1)
            v.co = v.co * (1 + noise * k)
            v.co.y *= squash
        self.add(bm, m, mat, group)

    def torus(self, R, r, m, mat, group="Static", seg=24, segr=8, arc=2 * math.pi):
        """Ring um die lokale Y-Achse (liegt in der XZ-Ebene)."""
        bm = bmesh.new()
        full = abs(arc - 2 * math.pi) < 1e-6
        steps = seg if full else seg + 1
        rings = []
        for i in range(steps):
            a = arc * i / seg
            c, s = math.cos(a), math.sin(a)
            ring = []
            for j in range(segr):
                b = 2 * math.pi * j / segr
                rr = R + math.cos(b) * r
                ring.append(bm.verts.new((c * rr, math.sin(b) * r, s * rr)))
            rings.append(ring)
        for i in range(seg if full else seg):
            ra = rings[i]
            rb = rings[(i + 1) % steps]
            for j in range(segr):
                j2 = (j + 1) % segr
                bm.faces.new([ra[j], ra[j2], rb[j2], rb[j]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self.add(bm, m, mat, group, uv="cyl")

    def tube(self, points, radius, mat, group="Static", seg=8, closed=False, caps=True, m=None):
        """Rohr entlang einer Punktliste (Modell-Koordinaten). Rahmen per Parallel-Transport."""
        pts = [Vector(p) for p in points]
        if m is not None:
            pts = [m @ p for p in pts]
        n = len(pts)
        if n < 2:
            return
        bm = bmesh.new()
        tangents = []
        for i in range(n):
            if closed:
                t = pts[(i + 1) % n] - pts[(i - 1) % n]
            else:
                t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
            tangents.append(t.normalized() if t.length > 1e-9 else Vector((0, 0, 1)))
        ref = Vector((0, 1, 0)) if abs(tangents[0].y) < 0.9 else Vector((1, 0, 0))
        normal = tangents[0].cross(ref).normalized()
        rings = []
        length_acc = 0.0
        for i in range(n):
            t = tangents[i]
            if i > 0:
                prev = tangents[i - 1]
                axis = prev.cross(t)
                if axis.length > 1e-8:
                    ang = math.asin(max(-1.0, min(1.0, axis.length)))
                    if prev.dot(t) < 0:
                        ang = math.pi - ang
                    normal = Matrix.Rotation(ang, 3, axis.normalized()) @ normal
                length_acc += (pts[i] - pts[i - 1]).length
            normal = (normal - t * normal.dot(t)).normalized()
            binormal = t.cross(normal)
            ring = []
            for j in range(seg):
                a = 2 * math.pi * j / seg
                off = normal * math.cos(a) * radius + binormal * math.sin(a) * radius
                ring.append((bm.verts.new(pts[i] + off), length_acc, a))
            rings.append(ring)
        uvl = bm.loops.layers.uv.new("UVMap")
        count = n if closed else n - 1
        tile = TILE.get(mat.split("_")[0], 4)
        for i in range(count):
            ra = rings[i]
            rb = rings[(i + 1) % n]
            for j in range(seg):
                j2 = (j + 1) % seg
                f = bm.faces.new([ra[j][0], rb[j][0], rb[j2][0], ra[j2][0]])
                uvs = [(ra[j][1], j), (rb[j][1], j), (rb[j2][1], j + 1), (ra[j2][1], j + 1)]
                for loop, (u, k) in zip(f.loops, uvs):
                    loop[uvl].uv = (u / tile, k / seg * 2 * math.pi * radius / tile)
        if caps and not closed:
            for ring in (rings[0], rings[-1]):
                try:
                    bm.faces.new([r[0] for r in ring])
                except ValueError:
                    pass
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        # UVs sind gesetzt: direkt übernehmen (ohne Neuberechnung)
        dst = self._bm(group, mat)
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        dst.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        bm.free()

    def sweep(self, points, profile, mat, group="Static", up=(0, 1, 0), closed_profile=True, caps=True, m=None):
        """Zieht ein 2D-Profil [(seitlich, hoch), ...] entlang einer Punktliste (z. B. Rutschen-Rinne).
        Der Rahmen bleibt aufrecht (Seite = Tangente x Hoch), also ohne Verdrehung wie bei Bahnen."""
        pts = [Vector(p) for p in points]
        if m is not None:
            pts = [m @ p for p in pts]
        n = len(pts)
        if n < 2:
            return
        upv = Vector(up)
        bm = bmesh.new()
        rings = []
        acc = 0.0
        for i in range(n):
            t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
            t = t.normalized() if t.length > 1e-9 else Vector((0, 0, 1))
            side = t.cross(upv)
            if side.length < 1e-6:
                side = Vector((1, 0, 0))
            side.normalize()
            nrm = side.cross(t).normalized()
            if i > 0:
                acc += (pts[i] - pts[i - 1]).length
            ring = []
            for (px, py) in profile:
                ring.append(bm.verts.new(pts[i] + side * px + nrm * py))
            rings.append((ring, acc))
        uvl = bm.loops.layers.uv.new("UVMap")
        tile = TILE.get(mat.split("_")[0], 4)
        # Profil-Bogenlänge für V
        plen = [0.0]
        for j in range(1, len(profile)):
            plen.append(plen[-1] + math.dist(profile[j], profile[j - 1]))
        k = len(profile)
        segs = k if closed_profile else k - 1
        if closed_profile:
            plen.append(plen[-1] + math.dist(profile[0], profile[-1]))
        for i in range(n - 1):
            ra, ua = rings[i]
            rb, ub = rings[i + 1]
            for j in range(segs):
                j2 = (j + 1) % k
                f = bm.faces.new([ra[j], ra[j2], rb[j2], rb[j]])
                vv = [plen[j], plen[j + 1], plen[j + 1], plen[j]]
                uu = [ua, ua, ub, ub]
                for loop, u, v in zip(f.loops, uu, vv):
                    loop[uvl].uv = (u / tile, v / tile)
        if caps and closed_profile:
            for ring, _ in (rings[0], rings[-1]):
                try:
                    bm.faces.new(ring)
                except ValueError:
                    pass
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        dst = self._bm(group, mat)
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        dst.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        bm.free()

    def beam(self, a, b, w, h, mat, group="Static", up=(0, 1, 0), bevel=0.04):
        a, b = Vector(a), Vector(b)
        L = (b - a).length
        if L < 1e-6:
            return
        m = look_at((a + b) / 2, b, up)
        self.box((w, h, L), m, mat, group, bevel=bevel, segments=1)

    def rod(self, a, b, d, mat, group="Static", seg=10):
        a, b = Vector(a), Vector(b)
        L = (b - a).length
        if L < 1e-6:
            return
        m = look_at((a + b) / 2, b) @ RX(math.pi / 2)
        self.cyl(d, L, m, mat, group, seg=seg, bevel=0)

    def prism(self, poly, h, m, mat, group="Static", bevel=0.03):
        """Extrudiertes Polygon: poly = [(x, z), ...] in der XZ-Ebene, Höhe h entlang Y (zentriert)."""
        bm = bmesh.new()
        bot = [bm.verts.new((x, -h / 2, z)) for (x, z) in poly]
        top = [bm.verts.new((x, h / 2, z)) for (x, z) in poly]
        bm.faces.new(list(reversed(bot)))
        bm.faces.new(top)
        k = len(poly)
        for i in range(k):
            i2 = (i + 1) % k
            bm.faces.new([bot[i], bot[i2], top[i2], top[i]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0:
            bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
        self.add(bm, m, mat, group)

    def plane(self, sx, sz, m, mat, group="Static", uv="top", custom_uv=False):
        bm = bmesh.new()
        vs = [bm.verts.new((x * sx / 2, 0, z * sz / 2)) for (x, z) in ((-1, -1), (-1, 1), (1, 1), (1, -1))]
        f = bm.faces.new(vs)
        f.normal_update()
        if f.normal.y < 0:
            f.normal_flip()
        if custom_uv:
            # 0..1 über die ganze Fläche (für Einzelmotive)
            uvl = bm.loops.layers.uv.new("UVMap")
            for loop in f.loops:
                co = loop.vert.co
                loop[uvl].uv = (co.x / sx + 0.5, 0.5 - co.z / sz)
            bm.transform(m)
            dst = self._bm(group, mat)
            tmp = bpy.data.meshes.new("tmp")
            bm.to_mesh(tmp)
            dst.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
            bm.free()
            return
        self.add(bm, m, mat, group, uv=uv)

    def disc(self, d, m, mat, group="Static", seg=32, h=0.0):
        if h > 0:
            self.cyl(d, h, m, mat, group, seg=seg, bevel=min(0.05, h / 3))
        else:
            self.lathe([(0, 0), (d / 2, 0)], m, mat, group, seg=seg, uv="top")

    # -------------------------------------------------------------------
    # Fertigstellen: Objekte erzeugen
    # -------------------------------------------------------------------
    def finalize(self, markers=True):
        objs = []
        for (group, mat, bucket), bm in self.parts.items():
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
            bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
            # Glatte Schattierung mit harten Kanten ab 35° (organische Formen ganz weich)
            organic = mat.split("_")[0] in ("leaves", "rock", "lavarock", "soil") or getattr(self, "all_smooth", False)
            for f in bm.faces:
                f.smooth = True
            for e in bm.edges:
                if organic:
                    e.smooth = True
                elif len(e.link_faces) == 2:
                    if e.calc_face_angle(0) > math.radians(35):
                        e.smooth = False
                else:
                    e.smooth = False
            tris = sum(len(f.verts) - 2 for f in bm.faces)
            chunks = split_bmesh(bm) if tris > MAX_TRIS else [bm]
            for ci, cbm in enumerate(chunks):
                idx = bucket * 100 + ci
                name = "%s__%s" % (group, mat) + ("" if idx == 0 else "__%d" % (idx + 1))
                me = bpy.data.meshes.new(name)
                cbm.to_mesh(me)
                cbm.free()
                me.materials.append(get_material(mat))
                ob = bpy.data.objects.new(name, me)
                bpy.context.scene.collection.objects.link(ob)
                objs.append(ob)
        self.parts = {}
        if markers:
            for name, pos in (("_Origin", (0, 0, 0)), ("_AxisX", (10, 0, 0)), ("_AxisZ", (0, 0, 10))):
                bm = bmesh.new()
                bmesh.ops.create_cube(bm, size=0.2)
                bm.transform(T(pos))
                me = bpy.data.meshes.new(name)
                bm.to_mesh(me)
                bm.free()
                me.materials.append(get_material("paint_ff00ff"))
                ob = bpy.data.objects.new(name, me)
                bpy.context.scene.collection.objects.link(ob)
                ob["marker"] = True
                objs.append(ob)
        return objs


def split_bmesh(bm):
    """Teilt ein zu großes bmesh nach zusammenhängenden Teilen in mehrere Stücke."""
    me = bpy.data.meshes.new("split")
    bm.to_mesh(me)
    bm.free()
    full = bmesh.new()
    full.from_mesh(me)
    bpy.data.meshes.remove(me)
    full.faces.ensure_lookup_table()
    # Zusammenhangskomponenten
    seen = set()
    comps = []
    for f in full.faces:
        if f.index in seen:
            continue
        stack = [f]
        comp = []
        seen.add(f.index)
        while stack:
            cur = stack.pop()
            comp.append(cur.index)
            for e in cur.edges:
                for nf in e.link_faces:
                    if nf.index not in seen:
                        seen.add(nf.index)
                        stack.append(nf)
        comps.append(comp)
    buckets = [[]]
    count = 0
    for comp in comps:
        t = sum(len(full.faces[i].verts) - 2 for i in comp)
        if count + t > MAX_TRIS and buckets[-1]:
            buckets.append([])
            count = 0
        buckets[-1].extend(comp)
        count += t
    out = []
    for b in buckets:
        keep = set(b)
        c = full.copy()
        c.faces.ensure_lookup_table()
        bmesh.ops.delete(c, geom=[c.faces[i] for i in range(len(c.faces)) if i not in keep], context="FACES")
        out.append(c)
    full.free()
    return out


# ---------------------------------------------------------------------------
# Materialien
# ---------------------------------------------------------------------------
_materials = {}


def get_material(key):
    if key in _materials and _materials[key].name in bpy.data.materials:
        return _materials[key]
    kind, color = key.split("_", 1)
    mat = bpy.data.materials.new(key)
    try:
        mat.use_nodes = True
    except Exception:
        pass
    nt = mat.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    rgb = [int(color[i:i + 2], 16) / 255 for i in (0, 2, 4)] if kind != "img" else [1, 1, 1]
    lin = [c ** 2.2 for c in rgb] + [1]
    if kind == "neon":
        bsdf.inputs["Base Color"].default_value = lin
        bsdf.inputs["Emission Color"].default_value = lin
        bsdf.inputs["Emission Strength"].default_value = 4.0
    elif kind in ("skin", "tire", "rim"):
        # umfärbbar im Spiel: schlichte Farbe ohne Textur
        bsdf.inputs["Base Color"].default_value = lin
        bsdf.inputs["Roughness"].default_value = {"skin": 0.3, "tire": 0.85, "rim": 0.25}[kind]
        bsdf.inputs["Metallic"].default_value = 0.8 if kind == "rim" else 0.0
    elif kind == "glass":
        bsdf.inputs["Base Color"].default_value = lin
        bsdf.inputs["Roughness"].default_value = 0.05
        bsdf.inputs["Alpha"].default_value = 0.45
    else:
        if kind == "img":
            # Einzelmotiv, vorher mit textures.write_custom erzeugt
            col_path = os.path.join(TEX_DIR, color + "_col.jpg")
            nrm_path = os.path.join(TEX_DIR, color + "_nrm.jpg")
        else:
            col_path, nrm_path = textures.write_texture(kind, "#" + color, TEX_DIR)
        img = bpy.data.images.load(col_path, check_existing=True)
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        nimg = bpy.data.images.load(nrm_path, check_existing=True)
        nimg.colorspace_settings.name = "Non-Color"
        ntex = nt.nodes.new("ShaderNodeTexImage")
        ntex.image = nimg
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 1.0
        nt.links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
        bsdf.inputs["Roughness"].default_value = ROUGH.get(kind, 0.7)
        bsdf.inputs["Metallic"].default_value = METAL.get(kind, 0.0)
    _materials[key] = mat
    return mat


# ---------------------------------------------------------------------------
# Szene, Export, Render
# ---------------------------------------------------------------------------
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()


def to_blender_space(objs):
    """Roblox-Koordinaten -> Blender (Z oben)."""
    rot = RX(math.pi / 2)
    for ob in objs:
        ob.data.transform(rot)
        ob.data.update()


def export_fbx(objs, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        object_types={"MESH"},
        apply_unit_scale=True,
        apply_scale_options="FBX_SCALE_UNITS",
        axis_forward="-Z",
        axis_up="Y",
        mesh_smooth_type="OFF",
        use_mesh_modifiers=True,
        path_mode="COPY",
        embed_textures=True,
        bake_space_transform=True,
    )


def tri_count(objs):
    total = 0
    for ob in objs:
        for p in ob.data.polygons:
            total += len(p.vertices) - 2
    return total


def render_preview(objs, path, size=(960, 720), samples=40, yaw=35, pitch=24, ground=True, dist_scale=1.0, focus=None, clip_above=None):
    """Rendert eine Vorschau (Cycles CPU). objs sind bereits im Blender-Raum."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    try:
        scene.cycles.use_denoising = True
    except Exception:
        pass
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Punchy"
    vis = [o for o in objs if not o.get("marker")]
    for o in objs:
        if o.get("marker"):
            o.hide_render = True
    mins = Vector((1e9, 1e9, 1e9))
    maxs = Vector((-1e9, -1e9, -1e9))
    for o in vis:
        for v in o.data.vertices:
            for i in range(3):
                mins[i] = min(mins[i], v.co[i])
                maxs[i] = max(maxs[i], v.co[i])
    center = (mins + maxs) / 2 if focus is None else Vector(focus)
    radius = (maxs - mins).length / 2
    # Welt
    world = bpy.data.worlds.new("W")
    scene.world = world
    try:
        world.use_nodes = True
    except Exception:
        pass
    bg = world.node_tree.nodes["Background"]
    sky = world.node_tree.nodes.new("ShaderNodeTexSky")
    try:
        sky.sky_type = "MULTIPLE_SCATTERING"
        sky.sun_elevation = math.radians(42)
        sky.sun_rotation = math.radians(yaw + 140)
        sky.sun_disc = False
    except Exception:
        pass
    world.node_tree.links.new(sky.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = 0.3
    # Sonne
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = 2.6
    sun.angle = math.radians(3)
    sun.color = (1.0, 0.95, 0.88)
    so = bpy.data.objects.new("Sun", sun)
    so.rotation_euler = (math.radians(48), math.radians(12), math.radians(yaw + 140))
    scene.collection.objects.link(so)
    if ground:
        gm = bpy.data.meshes.new("Ground")
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=max(radius * 40, 400))
        uvl = bm.loops.layers.uv.new("UVMap")
        for f in bm.faces:
            for loop in f.loops:
                loop[uvl].uv = (loop.vert.co.x / 6, loop.vert.co.y / 6)
        bm.to_mesh(gm)
        bm.free()
        gm.materials.append(get_material("grass_7cc35a"))
        go = bpy.data.objects.new("Ground", gm)
        go.location.z = mins.z - 0.02
        scene.collection.objects.link(go)
    cam = bpy.data.cameras.new("Cam")
    cam.lens = 50
    cam.clip_end = 5000
    co = bpy.data.objects.new("Cam", cam)
    scene.collection.objects.link(co)
    scene.camera = co
    fov = 2 * math.atan(18 / cam.lens)
    dist = radius / math.sin(fov / 2) * 0.92 * dist_scale
    y, p = math.radians(yaw), math.radians(pitch)
    # Blender: Vorderseite (Roblox +Z) = Blender -Y
    off = Vector((math.sin(y) * math.cos(p), -math.cos(y) * math.cos(p), math.sin(p))) * dist
    if clip_above is not None:
        # Schnitt-Ansicht: alles oberhalb von (Mitte + clip_above) wird abgeschnitten (Dach weg)
        cam.clip_start = max(0.1, dist - clip_above / max(0.2, math.sin(p)))
    co.location = center + off
    direction = center - co.location
    co.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = path
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.render.render(write_still=True)
