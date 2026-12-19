"""Contact sheet of the builtins family: five bookcase looks on the back wall, five fireplace looks on a low partition.

Run: bash scripts/blender.sh --background --python art/builtins/preview.py -- out.png [width] [cycles|workbench]
Set CLOSE=1 for a close view of one bookcase and one fireplace.
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("builtins_pieces", os.path.join(HERE, "pieces.py"))
BP = importlib.util.module_from_spec(spec)
sys.modules["builtins_pieces"] = BP
spec.loader.exec_module(BP)
KIT = BP.KIT
F = BP.F


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    close = bool(os.environ.get("CLOSE"))
    if close:
        F.assemble(objs, "bookcase_wall", 1, -1.1, 0.8)
        F.assemble(objs, "fireplace_mantel", 3, 1.0, 0.8)
        KIT.room(4.2, 4.0, back_z=1.0)
        KIT.render_scene(out, width, engine, (0.0, -2.6, 1.6), (0.0, 0.8, 1.0), lens=34)
        return
    for i in range(5):
        F.assemble(objs, "bookcase_wall", i, -4.0 + i * 2.0, 0.8)
        F.assemble(objs, "fireplace_mantel", i, -4.0 + i * 2.0, -2.6)
    KIT.room(11, 6.5, back_z=1.0)
    wall = KIT.plain((0.66, 0.58, 0.42, 1), "wall2")
    KIT.slab(0, 0.75, -2.38, 11, 1.5, 0.06, wall)
    KIT.render_scene(out, width, engine, (0.0, -9.5, 4.0), (0.0, -0.8, 1.0), lens=30)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "builtins", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "workbench")
