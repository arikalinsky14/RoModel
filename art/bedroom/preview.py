"""Contact sheet of the bedroom family: queen and twin bed, dresser and nightstand in three looks.

Run: bash scripts/blender.sh --background --python art/bedroom/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("bedroom_pieces", os.path.join(HERE, "pieces.py"))
BP = importlib.util.module_from_spec(spec)
sys.modules["bedroom_pieces"] = BP
spec.loader.exec_module(BP)
KIT = BP.KIT
F = BP.F

# (item, look, x, z, yaw) heads against the back wall at z = 2.4
LAYOUT = [
    ("bed_queen_oak", 0, -2.3, 1.2, 0), ("bed_twin_oak", 1, -0.5, 1.2, 0), ("bed_twin_oak", 2, 1.1, 1.2, 0),
    ("dresser_6_oak", 0, 3.0, 2.12, 0),
    ("dresser_6_oak", 1, 1.5, -0.55, 0), ("dresser_6_oak", 2, -0.3, -0.55, 0),
    ("nightstand_oak", 0, -1.6, -0.55, 0), ("nightstand_oak", 1, -2.4, -0.55, 0), ("nightstand_oak", 2, -3.2, -0.55, 0),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw)
    KIT.room(11, 7, back_z=2.4)
    KIT.render_scene(out, width, engine, (0.3, -6.2, 5.0), (0.0, 0.8, 0.5), lens=36)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "bedroom", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
