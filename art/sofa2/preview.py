"""Contact sheet of the sofa2 family: sectional and Y-back chair.

Run: bash scripts/blender.sh --background --python art/sofa2/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("sofa2_pieces", os.path.join(HERE, "pieces.py"))
SP = importlib.util.module_from_spec(spec)
sys.modules["sofa2_pieces"] = SP
spec.loader.exec_module(SP)
KIT = SP.KIT
F = SP.F

LAYOUT = [
    ("sectional_corner", 0, -2.9, 0.4, 0), ("sectional_corner", 1, 0.0, 0.4, 0), ("sectional_corner", 2, 2.9, 0.4, 0),
    ("chair_yback", 0, -1.8, -1.9, 0), ("chair_yback", 1, -0.6, -1.9, 0), ("chair_yback", 2, 0.6, -1.9, 0),
    ("chair_yback", 0, 1.8, -1.9, 180),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw)
    KIT.room(11, 7, back_z=1.6)
    KIT.render_scene(out, width, engine, (0.0, -6.8, 4.4), (0.0, -0.3, 0.3), lens=30)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "sofa2", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
