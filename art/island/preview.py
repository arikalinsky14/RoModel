"""Contact sheet of the island family: islands in four looks, stools, range hoods on the back wall.

Run: bash scripts/blender.sh --background --python art/island/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("island_pieces", os.path.join(HERE, "pieces.py"))
IP = importlib.util.module_from_spec(spec)
sys.modules["island_pieces"] = IP
spec.loader.exec_module(IP)
KIT = IP.KIT
F = IP.F

WALL = 2.6
LAYOUT = [
    ("kitchen_island", 0, -2.4, 0.0, 0), ("kitchen_island", 1, -0.8, 0.0, 0),
    ("kitchen_island", 2, 0.8, 0.0, 0), ("kitchen_island", 3, 2.4, 0.0, 0),
    ("counter_stool", 0, -2.7, 0.65, 0), ("counter_stool", 0, -2.1, 0.65, 0),
    ("counter_stool", 1, -0.5, 0.65, 0), ("counter_stool", 2, 1.1, 0.65, 0), ("counter_stool", 2, 0.5, 0.65, 0),
    ("counter_stool", 1, 2.1, 0.65, 0), ("counter_stool", 0, 2.7, 0.65, 0),
    ("counter_stool", 0, -0.5, -1.4, 0), ("counter_stool", 1, 0.0, -1.4, 0), ("counter_stool", 2, 0.5, -1.4, 0),
]
HOODS = [(0, -1.6), (1, 0.0), (2, 1.6)]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw)
    for look, x in HOODS:
        F.assemble(objs, "range_hood", look, x, WALL - 0.25, 0, y0=1.55)
    KIT.room(11, 7, back_z=WALL)
    KIT.render_scene(out, width, engine, (-3.2, -5.6, 5.4), (0.0, 0.7, 0.6), lens=34)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "island", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
