"""Contact sheet of the bedset family: platform bed (with the bedroom bedding and pillows), nightstand, desk.

Run: bash scripts/blender.sh --background --python art/bedset/preview.py -- out.png [width] [cycles|workbench]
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


BS = load("bedset_pieces", "pieces.py")
BR = load("bedroom_pieces", "../bedroom/pieces.py")
KIT, F = BS.KIT, BS.F


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    # preview-only: borrow the two bedroom pieces the bed reuses
    for pid in ("bed_bedding_queen", "bed_pillow"):
        o = BR.F.build(pid)
        F.pdefs[pid] = BR.F.pdefs[pid]
        F.nat[pid] = BR.F.nat[pid]
        F.size[pid] = BR.F.size[pid]
        objs[pid] = o
    colors = [dict(l[1], fabric="#DCD5C6", linen="#F3EFE6") for l in BS.LOOKS]
    F.item("bed_full", "bedroom", ["bs_bed_frame", "bs_bed_headboard", ("bed_bedding_queen", (0, 0.28, -0.0025)),
                                   ("bed_pillow", (-0.37, 0.605, 0.83)), ("bed_pillow", (0.37, 0.605, 0.83))],
           [(n, c) for (n, _), c in zip(BS.LOOKS, colors)])
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    # heads at the back wall z = 2.4
    for look, x in ((0, -2.6), (1, 0.0)):
        F.assemble(objs, "bed_full", look, x, 1.3, 0)
    F.assemble(objs, "bed_full", 2, 2.6, 1.3, 0)
    for look, x in ((0, -1.45), (1, 1.3), (2, 3.9)):
        F.assemble(objs, "nightstand_modern", look, x, 2.15, 0)
    for look, x in ((0, -2.0), (1, 0.0), (2, 2.0)):
        F.assemble(objs, "desk_writing", look, x, -0.6, 0)
    KIT.room(11, 7, back_z=2.4)
    KIT.render_scene(out, width, engine, (0.3, -6.2, 5.0), (0.0, 0.8, 0.5), lens=36)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "bedset", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
