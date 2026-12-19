"""Contact sheet of the cabinets2 family: hutch, pedestal sink, TV media wall and office chair.

Run: bash scripts/blender.sh --background --python art/cabinets2/preview.py -- out.png [width] [cycles|workbench]
Set CLOSE=1 for a close view of the sink and chair.
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("cabinets2_pieces", os.path.join(HERE, "pieces.py"))
CP = importlib.util.module_from_spec(spec)
sys.modules["cabinets2_pieces"] = CP
spec.loader.exec_module(CP)
KIT = CP.KIT
F = CP.F

# (item, look, x, z, yaw, y) back wall at z = 1.0
LAYOUT = [
    ("tv_media_wall", 0, -1.6, 0.775, 0, 0), ("hutch_china", 0, 0.0, 0.775, 0, 0),
    ("hutch_china", 2, 1.1, 0.775, 0, 0), ("sink_pedestal", 0, 2.1, 0.775, 0, 0),
    ("sink_pedestal", 2, 2.8, 0.775, 0, 0),
    ("chair_office", 0, -1.3, -0.3, 25, 0), ("chair_office", 1, -0.2, -0.4, -20, 0),
    ("chair_office", 2, 0.9, -0.3, 160, 0), ("sink_pedestal", 1, 3.5, 0.775, 0, 0),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw, y in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw, y0=y)
    KIT.room(9, 4.5, back_z=1.05)
    if os.environ.get("CLOSE"):
        KIT.render_scene(out, width, engine, (2.4, -2.3, 1.5), (2.4, 0.7, 0.75), lens=36)
    else:
        KIT.render_scene(out, width, engine, (0.7, -4.6, 2.0), (0.7, 0.4, 0.95), lens=34)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "cabinets2", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
