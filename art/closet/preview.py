"""Contact sheet of the closet family: wire shelf with rod on a wall, empty and loaded with hangers.

Run: bash scripts/blender.sh --background --python art/closet/preview.py -- out.png [width] [cycles|workbench]
The preview adds stand-in clothes (boxes) only to show the rod and shelf scale; they are not exported.
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("closet_pieces", os.path.join(HERE, "pieces.py"))
CP = importlib.util.module_from_spec(spec)
sys.modules["closet_pieces"] = CP
spec.loader.exec_module(CP)
KIT = CP.KIT
F = CP.F


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    # shelf deck at 1.75 m, wall at z 0.35; a second one at the lower height beside it
    F.assemble(objs, "closet_shelf_rod", 0, -0.9, 0.16, 0, y0=1.52)
    F.assemble(objs, "closet_shelf_rod", 0, 0.9, 0.16, 0, y0=1.52)
    cloth = KIT.plain((0.35, 0.40, 0.55, 1), "cloth")
    for i in range(7):
        KIT.slab(0.9 - 0.45 + i * 0.075, 1.52 - 0.25, 0.16, 0.03, 0.55, 0.4, cloth)
    KIT.room(6, 4, back_z=0.35)
    KIT.render_scene(out, width, engine, (1.2, -3.6, 2.6), (0.0, 0.1, 1.5), lens=34)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "closet", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
