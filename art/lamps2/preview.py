"""Contact sheet of the lamps2 family: tripod floor lamp, mushroom table lamp, tall wall scroll.

Run: bash scripts/blender.sh --background --python art/lamps2/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("lamps2_pieces", os.path.join(HERE, "pieces.py"))
LP = importlib.util.module_from_spec(spec)
sys.modules["lamps2_pieces"] = LP
spec.loader.exec_module(LP)
KIT = LP.KIT
F = LP.F

# (item, look, x, z, yaw, y) back wall at z = 1.0
LAYOUT = [
    ("scroll_wall_tall", 0, -1.2, 0.98, 0, 0.9), ("scroll_wall_tall", 1, -0.5, 0.98, 0, 0.9),
    ("scroll_wall_tall", 2, 0.2, 0.98, 0, 0.9),
    ("lamp_tripod_floor", 0, 0.6, 0.5, 0, 0), ("lamp_tripod_floor", 1, 1.4, 0.5, 0, 0),
    ("lamp_tripod_floor", 2, 2.2, 0.5, 0, 0),
    ("lamp_mushroom_table", 0, 3.0, 0.5, 0, 0.39), ("lamp_mushroom_table", 1, 3.4, 0.5, 0, 0.39),
    ("lamp_mushroom_table", 2, 3.8, 0.5, 0, 0.39),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw, y in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw, y0=y)
    KIT.room(8, 3, back_z=1.05)
    # a table for the mushroom lamps
    KIT.slab(3.4, 0.37, 0.5, 1.4, 0.04, 0.6, KIT.plain((0.55, 0.38, 0.22, 1), "table"))
    KIT.slab(3.4, 0.18, 0.5, 1.3, 0.36, 0.5, KIT.plain((0.55, 0.38, 0.22, 1), "table"))
    KIT.render_scene(out, width, engine, (1.5, -4.6, 1.8), (1.5, 0.5, 1.0), lens=30)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "lamps2", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
