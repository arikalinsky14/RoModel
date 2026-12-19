"""Contact sheet of the softseat family: curved sofa and pouf in cream, rust, olive and charcoal.

Run: bash scripts/blender.sh --background --python art/softseat/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("softseat_pieces", os.path.join(HERE, "pieces.py"))
SP = importlib.util.module_from_spec(spec)
sys.modules["softseat_pieces"] = SP
spec.loader.exec_module(SP)
KIT = SP.KIT
F = SP.F

LAYOUT = [
    ("sofa_curved", 0, -3.9, 1.9, 0), ("sofa_curved", 1, -1.3, 1.9, 0),
    ("sofa_curved", 2, 1.3, 1.9, 0), ("sofa_curved", 3, 3.9, 1.9, 0),
    ("pouf_round", 1, -3.9, 0.0, 0), ("pouf_round", 2, -1.3, 0.0, 0),
    ("pouf_round", 3, 1.3, 0.0, 0), ("pouf_round", 0, 3.9, 0.0, 0),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw)
    KIT.room(11, 7, back_z=2.4)
    KIT.render_scene(out, width, engine, (0.0, -6.6, 4.2), (0.0, 0.9, 0.3), lens=30)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "softseat", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
