"""Contact sheet of the patio family: armchair, fire pit, side table.

Run: bash scripts/blender.sh --background --python art/patio/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("patio_pieces", os.path.join(HERE, "pieces.py"))
SP = importlib.util.module_from_spec(spec)
sys.modules["patio_pieces"] = SP
spec.loader.exec_module(SP)
KIT = SP.KIT
F = SP.F

LAYOUT = [
    ("patio_armchair", 0, -2.4, -0.6, 0), ("patio_armchair", 1, -0.8, -0.6, 0),
    ("patio_armchair", 2, 0.8, -0.6, 0), ("patio_armchair", 3, 2.4, -0.6, 0),
    ("fire_pit_table", 0, -2.4, 0.9, 0), ("fire_pit_table", 1, -0.8, 0.9, 0),
    ("fire_pit_table", 2, 0.8, 0.9, 0), ("fire_pit_table", 3, 2.4, 0.9, 0),
    ("patio_side_table", 0, -1.6, 1.9, 0), ("patio_side_table", 1, -0.5, 1.9, 0),
    ("patio_side_table", 2, 0.5, 1.9, 0), ("patio_side_table", 3, 1.6, 1.9, 0),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw)
    KIT.room(8, 6, back_z=2.5)
    KIT.render_scene(out, width, engine, (0.0, -4.6, 3.4), (0.0, 0.5, 0.2), lens=30)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "patio", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
