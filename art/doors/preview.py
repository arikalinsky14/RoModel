"""Contact sheet of the door family: both slab styles in both widths, fitted to doorways with 50 mm casing.

Run: bash scripts/blender.sh --background --python art/doors/preview.py -- out.png [width] [cycles|workbench]
Draws a 2.4 m wall with 0.75 m and 0.9 m doorways, the jamb and head casing (CASING 0.05, doorway height 2.0 m)
and the doors in them: closed, and one of each style half open about its hinge edge.
"""
import bpy
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("doors_pieces", os.path.join(HERE, "pieces.py"))
DP = importlib.util.module_from_spec(spec)
sys.modules["doors_pieces"] = DP
spec.loader.exec_module(DP)
KIT = DP.KIT
F = DP.F

WALL_T = 0.15
WALL_H = 2.4
DOORWAY_H = 2.0
# (item, look, doorway centre x, open degrees)
LAYOUT = [
    ("door_hollow_075", 0, -3.4, 0), ("door_hollow_09", 1, -2.0, 0),
    ("door_sixpanel_075", 0, -0.6, 0), ("door_sixpanel_09", 1, 0.8, 0),
    ("door_sixpanel_075", 2, 2.2, 38), ("door_hollow_09", 0, 3.6, 38),
]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    wallm = KIT.plain((0.82, 0.77, 0.66, 1), "wall")
    casem = KIT.plain((0.92, 0.89, 0.82, 1), "casing")
    floorm = KIT.plain((0.50, 0.42, 0.30, 1), "floor")
    KIT.slab(0, -0.025, 0, 10, 0.05, 6, floorm)
    edge = -4.4
    for it_id, look, cx, ang in LAYOUT:
        it = next(i for i in F.items if i["id"] == it_id)
        w = it["parts"][0] and F.size[it["parts"][0]][0]
        doorway = w + 2 * DP.CASING
        # wall between the previous opening and this one is added below; here the casing
        KIT.slab(cx - doorway / 2 + DP.CASING / 2, (DOORWAY_H - DP.CASING) / 2, 0, DP.CASING, DOORWAY_H - DP.CASING,
                 WALL_T, casem)
        KIT.slab(cx + doorway / 2 - DP.CASING / 2, (DOORWAY_H - DP.CASING) / 2, 0, DP.CASING, DOORWAY_H - DP.CASING,
                 WALL_T, casem)
        KIT.slab(cx, DOORWAY_H - DP.CASING / 2, 0, doorway, DP.CASING, WALL_T, casem)
        # wall: slice from the previous edge to this doorway's left edge, plus the lintel
        KIT.slab(cx, (WALL_H + DOORWAY_H) / 2, 0, doorway, WALL_H - DOORWAY_H, WALL_T, wallm)
        KIT.slab((edge + cx - doorway / 2) / 2, WALL_H / 2, 0, cx - doorway / 2 - edge, WALL_H, WALL_T, wallm)
        edge = cx + doorway / 2
        # door; open about the hinge edge at x = cx - w/2
        yaw = ang
        hx = cx - w / 2
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        F.assemble(objs, it_id, look, hx + w / 2 * c, w / 2 * s, yaw)
    KIT.slab((edge + 5.4) / 2, WALL_H / 2, 0, 5.4 - edge, WALL_H, WALL_T, wallm)
    KIT.render_scene(out, width, engine, (0.1, -7.6, 2.1), (0.0, 0.0, 1.1), lens=27)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "doors", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
