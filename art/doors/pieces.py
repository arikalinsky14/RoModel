"""Door piece kit (phase 5 task 11, decision 17): hollow core and six panel slabs, hinge set, brass knob.

Run: bash scripts/blender.sh --background --python art/doors/pieces.py -- art/out
Slab width = doorway width minus 2 x CASING (CASING = 0.05 in src/server/plots/HouseBuilder.luau), so the
0.75 m doorway takes a 0.65 m slab and the 0.9 m doorway a 0.80 m slab. Slab height is 1.94 m: the doorway is
2.0 m high (DOORWAY_HEIGHT) and the head casing takes 0.05 of it, so the slab runs from 0.01 above the floor
to the underside of the head with 0.01 spare. All slabs are 0.04 thick, centred on z 0 (the doorway mid line).
Hinged recipe: the hinge edge is the -x side when seen from the front (-z), the hinge pin axis is the
vertical line x = -width/2, z = 0 of the item; the knob side is +x. A sliding recipe later just skips the
hinge set and knob and adds its own track and pull pieces. Hinge set (3 hinges, one mesh) and knob (both
faces, one mesh) are shared by all four door items: only their x offset changes with the width.
Drawn in the item frame: item origin is the floor centre of the doorway.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("doors")

CASING = 0.05  # keep equal to HouseBuilder.luau
T = 0.04
H = 1.94
Y0 = 0.01
WIDTHS = {"075": 0.75, "09": 0.90}  # doorway widths in metres
KNOB_Y = Y0 + 0.90
KNOB_IN = 0.065  # knob centre from the free edge


def slab_w(doorway):
    return round(doorway - 2 * CASING, 4)


def hollow(bm, w):
    box(bm, 0, Y0 + H / 2, 0, w, H, T, bevel=0.003)


def six_panel(bm, w):
    stile, mun = 0.10, 0.08
    rails = [(0.0, 0.20), (0.80, 0.99), (1.43, 1.52), (H - 0.11, H)]  # bottom, lock, middle, top
    # frame: stiles, rails, muntins
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - stile / 2), Y0 + H / 2, 0, stile, H, T, bevel=0.003)
    for a, b in rails:
        box(bm, 0, Y0 + (a + b) / 2, 0, w - 2 * stile + 0.004, b - a, T, bevel=0.003)
    rows = [(0.20, 0.80), (0.99, 1.43), (1.52, H - 0.11)]
    pw = (w - 2 * stile - mun) / 2
    for a, b in rows:
        box(bm, 0, Y0 + (a + b) / 2, 0, mun + 0.004, b - a + 0.004, T, bevel=0.003)
        for sx in (-1, 1):
            cx = sx * (mun / 2 + pw / 2)
            # recessed panel, bevelled both faces, 7 mm below the frame faces
            box(bm, cx, Y0 + (a + b) / 2, 0, pw + 0.01, b - a + 0.01, T - 0.014, bevel=0.007, seg=1)


def hinges(bm):
    """Three brass hinges on the front face at the hinge edge, drawn with the pin axis at x 0."""
    for y in (0.25, 0.97, 1.69):
        yy = Y0 + y
        box(bm, 0.02, yy, -T / 2 - 0.0015, 0.04, 0.09, 0.003, bevel=0.0008)  # leaf
        cyl(bm, 0.007, yy, -T / 2 - 0.007, 0.007, 0.09, seg=8, axis="up")  # barrel


def knob(bm):
    """Rosette, neck and ball on both faces, drawn with the knob axis at x 0."""
    for s in (-1, 1):
        zf = s * (T / 2)
        cyl(bm, 0, KNOB_Y, zf + s * 0.004, 0.032, 0.008, seg=12, axis="depth")
        cyl(bm, 0, KNOB_Y, zf + s * 0.021, 0.0085, 0.026, seg=8, axis="depth")
        ball(bm, 0, KNOB_Y, zf + s * 0.047, 0.026, u=10, v_=7)


F.piece("door_hinges_brass", "metal", hinges, smooth=50)
F.piece("door_knob_brass", "metal", knob, smooth=50)

OAK = {"wood": "#C98E4B", "metal": "#C9A13A"}
WHITE = {"wood": "#EDEAE0", "metal": "#C9A13A"}
WALNUT = {"wood": "#6B4528", "metal": "#C9A13A"}
LOOKS = [("Honey oak", OAK), ("White", WHITE), ("Walnut", WALNUT)]

for key, doorway in WIDTHS.items():
    w = slab_w(doorway)
    F.piece("door_hollow_w%s" % key, "wood", lambda bm, w=w: hollow(bm, w))
    F.piece("door_sixpanel_w%s" % key, "wood", lambda bm, w=w: six_panel(bm, w))
for key, doorway in WIDTHS.items():
    w = slab_w(doorway)
    for style, dated, label in (("hollow", True, "hollow core flat slab"), ("sixpanel", False, "six panel slab")):
        F.item("door_%s_%s" % (style, key), "door",
               ["door_%s_w%s" % (style, key), ("door_hinges_brass", (KIT.Rel(-w / 2), None, None)),
                ("door_knob_brass", (KIT.Rel(w / 2 - KNOB_IN), None, None))], LOOKS,
               expect=(w, H, 0.185), dated=dated, mount="doorway", kind="hinged",
               note="%s for a %.2f m doorway (slab %.2f m); hinge pin at x -%.3f, hinge side -x" % (
                   label, doorway, w, w / 2))

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
