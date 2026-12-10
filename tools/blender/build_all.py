"""
Baut alle Modelle, exportiert sie als FBX (mit eingebetteten Texturen) und rendert Vorschaubilder.

Aufruf (mit Blender-Python, z. B. `pip install bpy`):
    python tools/blender/build_all.py                 # alles
    python tools/blender/build_all.py Carousel Teacups # nur bestimmte
    python tools/blender/build_all.py --no-render      # nur FBX

Ausgabe: tools/blender/out/fbx/<ItemId>.fbx, tools/blender/out/previews/<ItemId>.png, out/report.txt
"""

import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import lib  # noqa: E402

REGISTRY = {}


def load_registry():
    import rides
    REGISTRY.update(rides.RIDES)
    try:
        import buildings
        REGISTRY.update(buildings.BUILDINGS)
    except ImportError:
        pass
    try:
        import nature
        REGISTRY.update(nature.NATURE)
    except ImportError:
        pass
    import extras
    REGISTRY.update(extras.EXTRAS)
    import world
    REGISTRY.update(world.WORLD)
    import rides3
    import kart
    REGISTRY.update(kart.KART)
    REGISTRY.update(rides3.RIDES3)


def build_one(item_id, render=True, samples=40):
    fn, opts = REGISTRY[item_id]
    lib.reset()
    mb = lib.ModelBuilder(item_id)
    fn(mb)
    objs = mb.finalize()
    tris = lib.tri_count([o for o in objs if not o.get("marker")])
    lib.to_blender_space(objs)
    fbx = os.path.join(HERE, "out", "fbx", item_id + ".fbx")
    lib.export_fbx(objs, fbx)
    groups = sorted({o.name.split("__")[0] for o in objs if not o.get("marker")})
    line = "%-14s tris=%6d meshparts=%3d fbx=%5.1f MB groups=%s" % (
        item_id, tris, len(objs) - 3, os.path.getsize(fbx) / 1e6, ",".join(groups))
    print("[build]", line)
    if render:
        preview_fn = opts.get("preview")
        if preview_fn:
            preview_fn(objs)
        lib.render_preview(objs, os.path.join(HERE, "out", "previews", item_id + ".png"), samples=samples,
                           yaw=opts.get("yaw", 35), pitch=opts.get("pitch", 24), dist_scale=opts.get("dist", 1.0))
        if opts.get("cutaway") is not None:
            # Schnitt-Ansicht für die Vorschau: alles über der Höhe abschneiden (FBX ist schon exportiert)
            import bmesh
            cut = opts["cutaway"]
            for ob in objs:
                if ob.get("marker") or ob.type != "MESH":
                    continue
                bm = bmesh.new()
                bm.from_mesh(ob.data)
                mw = ob.matrix_world
                kill = [v for v in bm.verts if (mw @ v.co).z > cut]
                bmesh.ops.delete(bm, geom=kill, context="VERTS")
                bm.to_mesh(ob.data)
                bm.free()
            lib.render_preview(objs, os.path.join(HERE, "out", "previews", item_id + "_Innen.png"), samples=samples,
                               yaw=opts.get("cut_yaw", opts.get("yaw", 35)), pitch=50, dist_scale=opts.get("dist", 1.0) * 0.85)
    return line


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    render = "--no-render" not in sys.argv
    load_registry()
    ids = args or list(REGISTRY.keys())
    lines = []
    for item_id in ids:
        lines.append(build_one(item_id, render=render))
    with open(os.path.join(HERE, "out", "report_%s.txt" % ("all" if not args else args[0])), "w") as f:
        f.write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
