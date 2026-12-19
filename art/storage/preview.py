"""Contact sheet of the storage family: wardrobes, wall shelves and plant stands in five looks.

Run: bash scripts/blender.sh --background --python art/storage/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("storage_pieces", os.path.join(HERE, "pieces.py"))
SP = importlib.util.module_from_spec(spec)
sys.modules["storage_pieces"] = SP
spec.loader.exec_module(SP)
KIT = SP.KIT
F = SP.F

# (item, look, x, z, yaw, y) back wall at z = 1.0; wall shelf origin sits at the wall (centre z 0.94)
LAYOUT = []
for i in range(5):
    LAYOUT.append(("wardrobe_two_door", i, -2.1 + 1.05 * i, 0.7, 0, 0))
    LAYOUT.append(("plant_stand_tiered", i, -2.1 + 1.05 * i, -0.45, 0, 0))
for i, look in enumerate((0, 1, 2, 3, 4)[:3]):
    LAYOUT.append(("shelf_wall_open", look, 3.1 + 1.0 * i, 0.94, 0, 1.2))


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z, yaw, y in LAYOUT:
        F.assemble(objs, iid, look, x, z, yaw, y0=y)
    KIT.room(9.5, 4.5, back_z=1.05)
    if len(sys.argv) > 0 and os.environ.get("CLOSE"):
        KIT.render_scene(out, width, engine, (-0.2, -2.6, 0.9), (0.0, -0.45, 0.45), lens=32)
    else:
        KIT.render_scene(out, width, engine, (1.1, -6.6, 2.4), (1.1, 0.4, 1.0), lens=30)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "storage", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
