"""Contact sheet of the beds2 family: upholstered queen, canopy queen, kids twin, with the reused bedding.

Run: bash scripts/blender.sh --background --python art/beds2/preview.py -- out.png [width] [cycles|workbench] [close]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402


def load(name, rel):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, rel))
    m = importlib.util.module_from_spec(spec)
    sys.modules[name] = m
    spec.loader.exec_module(m)
    return m


B2 = load("beds2_pieces", "pieces.py")
BR = load("bedroom_pieces", "../bedroom/pieces.py")
KIT, F = B2.KIT, B2.F


def main(out, width, engine, close):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for pid in ("bed_bedding_queen", "bed_bedding_twin", "bed_pillow"):
        o = BR.F.build(pid)
        F.pdefs[pid] = BR.F.pdefs[pid]
        F.nat[pid] = BR.F.nat[pid]
        F.size[pid] = BR.F.size[pid]
        objs[pid] = o
    tris = {}
    for iid in ("bed_upholstered_queen", "bed_canopy_queen", "bed_kids_twin"):
        it = next(i for i in F.items if i["id"] == iid)
        full = list(it["parts"]) + B2.reused(iid)
        F.item(iid + "_full", "bedroom", full, it["looks"])
        n = 0
        for part in full:
            ob = objs[part if isinstance(part, str) else part[0]]
            ob.data.calc_loop_triangles()
            n += len(ob.data.loop_triangles)
        lo, hi = F.item_bounds(F.items[-1])
        tris[iid] = n
        print("ITEM", iid, "parts", len(full), "tris", n, "bounds", [round(v, 3) for v in lo], [round(v, 3) for v in hi])
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for look, (iid, x) in enumerate((("bed_upholstered_queen", -2.6), ("bed_canopy_queen", 0.0),
                                     ("bed_kids_twin", 2.4))):
        # shared frame: footprint centred, heads at the back wall z = 2.4 so centre z = 2.4 - length/2
        it = next(i for i in F.items if i["id"] == iid + "_full")
        lo, hi = F.item_bounds(it)
        F.assemble(objs, iid + "_full", look % 3, x, 2.4 - hi[2], 0)
    KIT.room(9, 5, back_z=2.4)
    if close:
        KIT.render_scene(out, width, engine, (-1.6, -0.2, 1.9), (-2.4, 1.2, 0.6), lens=30)
    else:
        KIT.render_scene(out, width, engine, (0.0, -5.2, 4.2), (0.0, 1.0, 0.8), lens=34)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "beds2", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles", len(a) > 3 and a[3] == "close")
