"""Contact sheet of the textiles family in oatmeal, rust, sage, navy and blush.

Run: bash scripts/blender.sh --background --python art/textiles/preview.py -- out.png [width] [cycles|workbench] [close]
Passing "close" renders a close-up of the throw and the pillows on a sofa seat block.
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("textiles_pieces", os.path.join(HERE, "pieces.py"))
SP = importlib.util.module_from_spec(spec)
sys.modules["textiles_pieces"] = SP
spec.loader.exec_module(SP)
KIT = SP.KIT
F = SP.F


def main(out, width, engine, close=None):
    close_mode = close
    if close == "c240":
        close = None
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    sofa = KIT.plain((0.45, 0.42, 0.40, 1), "seat")
    KIT.room(9, 4, back_z=1.2)
    if close:
        # seat blocks (top 0.45) with throws and pillows
        for k in range(5):
            x = (k - 2) * 0.62
            KIT.slab(x, 0.225, 0.0, 0.58, 0.45, 0.7, sofa)
            F.assemble(objs, "throw_blanket", k, x, -0.2 + 0.0, 0, y0=0.45 - 0.25 + 0.0)
        for k in range(5):
            x = (k - 2) * 0.62
            KIT.slab(x, 0.225, 1.3, 0.58, 0.45, 0.7, sofa)
            F.assemble(objs, "throw_pillow_pair", k, x, 1.3, 0, y0=0.45)
        KIT.render_scene(out, width, engine, (0.0, -2.6, 3.2), (0.0, 0.6, 0.4), lens=40)
        return
    wide = close_mode == "c240"
    for k in range(5):
        F.assemble(objs, "curtains_240" if wide else "curtains_160", k, (k - 2) * (2.6 if wide else 1.8), 1.1, 0)
    if wide:
        KIT.render_scene(out, width, engine, (0.0, -7.0, 2.0), (0.0, 1.0, 1.1), lens=32)
        return
    # second row: 2.4 m curtains stacked in front would hide the first, so set them apart in depth
    for k in range(5):
        x = (k - 2) * 1.8 - 0.5
        KIT.slab(x, 0.225, 0.2, 0.58, 0.45, 0.7, sofa)
        F.assemble(objs, "throw_blanket", k, x - 0.0, 0.2, 0, y0=0.45 - 0.25)
        F.assemble(objs, "throw_pillow_pair", k, x + 0.75, 0.2, 0, y0=0.0)
    KIT.render_scene(out, width, engine, (0.0, -7.5, 2.6), (0.0, 0.8, 1.0), lens=32)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "textiles", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles", a[3] if len(a) > 3 else None)
