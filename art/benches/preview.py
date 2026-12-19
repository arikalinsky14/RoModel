"""Contact sheet of the benches family.

Run: bash scripts/blender.sh --background --python art/benches/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("benches_pieces", os.path.join(HERE, "pieces.py"))
BP = importlib.util.module_from_spec(spec)
sys.modules["benches_pieces"] = BP
spec.loader.exec_module(BP)
KIT = BP.KIT
F = BP.F

# (item, look, x, z, yaw, y); back wall at z = 1.0
LAYOUT = [
    ("console_entry", 0, -2.0, 0.8, 0, 0), ("console_entry", 1, -0.6, 0.8, 0, 0),
    ("bar_cart", 0, 0.6, 0.6, 0, 0), ("bar_cart", 1, 1.4, 0.6, 0, 0), ("bar_cart", 2, 2.2, 0.6, 0, 0),
    ("bench_dining", 0, -1.8, -0.5, 0, 0), ("bench_dining", 1, -0.2, -0.5, 0, 0),
    ("bench_dining", 2, 1.4, -0.5, 0, 0),
    ("bench_bed_end", 0, -1.6, -1.5, 0, 0), ("bench_bed_end", 1, 0.0, -1.5, 0, 0),
    ("bench_bed_end", 2, 1.6, -1.5, 0, 0),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw, y in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw, y0=y)
    KIT.room(8, 4.5, back_z=1.05)
    KIT.render_scene(out, width, engine, (0.3, -5.6, 3.6), (0.2, -0.3, 0.4), lens=32)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "benches", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
