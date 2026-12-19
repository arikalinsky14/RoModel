"""Contact sheet of the ceiling family: every fixture hung from a ceiling slab, seen from below at an angle.

Run: bash scripts/blender.sh --background --python art/ceiling/preview.py -- out.png [width] [cycles|workbench]
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("ceiling_pieces", os.path.join(HERE, "pieces.py"))
CP = importlib.util.module_from_spec(spec)
sys.modules["ceiling_pieces"] = CP
spec.loader.exec_module(CP)
KIT = CP.KIT
F = CP.F

CEIL = 2.4
# (item, look, x, z)
LAYOUT = [("fan_oak_brass", 0, -2.2, 0.9), ("chandelier_brass", 0, -0.2, 0.9), ("flush_brass", 0, 1.4, 0.9),
          ("flush_drum", 0, 2.5, 0.9), ("flush_drum", 1, 3.3, 0.9),
          ("pendant_glass", 0, -1.6, -0.7), ("pendant_glass", 1, -0.8, -0.7), ("can_trim", 0, 0.6, -0.7),
          ("can_trim", 0, 1.2, -0.7)]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for iid, look, x, z in LAYOUT:
        F.assemble(objs, iid, look, x, z, 0.0, y0=CEIL)
    ceil = KIT.plain((0.85, 0.83, 0.78, 1), "ceiling")
    KIT.slab(0.5, CEIL + 0.03, 0, 10, 0.06, 5, ceil)
    sc = bpy.context.scene
    KIT.render_scene(out, width, engine, (0.5, -3.2, 0.0), (0.5, 0.4, CEIL - 0.3), lens=21)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "ceiling", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
