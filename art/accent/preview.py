"""Contact sheet of the accent family: lantern lamp, arched mirror, gallery set and slatted credenza.

Run: bash scripts/blender.sh --background --python art/accent/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("accent_pieces", os.path.join(HERE, "pieces.py"))
AP = importlib.util.module_from_spec(spec)
sys.modules["accent_pieces"] = AP
spec.loader.exec_module(AP)
KIT = AP.KIT
F = AP.F

# (item, look, x, z, yaw, y) back wall at z = 1.0
LAYOUT = [
    ("credenza_slatted", 0, -1.6, 0.75, 0, 0), ("credenza_slatted", 1, 0.3, 0.75, 0, 0),
    ("gallery_set_five", 0, -1.6, 0.98, 0, 1.0), ("gallery_set_five", 1, 0.3, 0.98, 0, 1.0),
    ("mirror_arch_floor", 0, 1.8, 0.4, 0, 0), ("mirror_arch_floor", 2, 2.7, 0.4, 0, 0),
    ("lamp_lantern_floor", 0, 3.4, 0.7, 0, 0), ("lamp_lantern_floor", 1, 3.9, 0.7, 0, 0),
    ("credenza_slatted", 2, -0.9, -1.6, 0, 0),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw, y in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw, y0=y)
    KIT.room(11, 5, back_z=1.05)
    KIT.render_scene(out, width, engine, (1.2, -6.2, 3.4), (1.2, 0.4, 0.8), lens=32)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "accent", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
