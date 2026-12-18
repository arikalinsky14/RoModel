"""Contact sheet of the laundry family: washer and dryer in almond, white and bisque, plus a front quarter view.

Run: bash scripts/blender.sh --background --python art/laundry/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("laundry_pieces", os.path.join(HERE, "pieces.py"))
LP = importlib.util.module_from_spec(spec)
sys.modules["laundry_pieces"] = LP
spec.loader.exec_module(LP)
KIT = LP.KIT
F = LP.F

LAYOUT = [
    ("washer_almond", 0, -0.45, 1.0, 0), ("dryer_almond", 0, 0.45, 1.0, 0),
    ("washer_almond", 1, -2.2, 1.0, 0), ("dryer_almond", 1, -1.4, 1.0, 0),
    ("washer_almond", 2, 1.4, 1.0, 0), ("dryer_almond", 2, 2.2, 1.0, 0),
    ("washer_almond", 0, -1.2, -0.9, 35), ("dryer_almond", 0, 0.2, -0.9, -35),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw)
    KIT.room(8, 5, back_z=1.4)
    KIT.render_scene(out, width, engine, (0.0, -4.6, 3.2), (0.0, 0.3, 0.55), lens=36)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "laundry", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
