"""Contact sheet of the spa family: tub and walk-in shower in three looks each.

Run: bash scripts/blender.sh --background --python art/spa/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("spa_pieces", os.path.join(HERE, "pieces.py"))
SP = importlib.util.module_from_spec(spec)
sys.modules["spa_pieces"] = SP
spec.loader.exec_module(SP)
KIT = SP.KIT
F = SP.F

LAYOUT = [
    ("spa_tub", 0, -2.4, -1.1, 0), ("spa_tub", 1, 0.0, -1.1, 0), ("spa_tub", 2, 2.4, -1.1, 0),
    ("spa_shower", 0, -2.4, 1.95, 0), ("spa_shower", 1, 0.0, 1.95, 0), ("spa_shower", 2, 2.4, 1.95, 0),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw)
    KIT.room(10, 6, back_z=2.45)
    KIT.render_scene(out, width, engine, (0.0, -6.5, 5.5), (0.0, 0.6, 0.7), lens=30)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "spa", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
