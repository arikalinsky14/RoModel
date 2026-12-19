"""Lamps batch 2 (furniture batch 2, group 2): tripod floor lamp, mushroom table lamp, tall wall scroll.
Mid-century, retro and Japandi looks (white oak, walnut, black, brass, cream, terracotta, sage).

Run: bash scripts/blender.sh --background --python art/lamps2/pieces.py -- art/out
Family "lamps2" (see art/common/kit.py). Fronts at -z. The tripod has one leg at the back (+z). The scroll is
a wall item, origin bottom centre, wall at +z. Tripod drum shade uses the linen slot so it can glow, legs the
wood slot, hub the metal slot. The mushroom lamp is one paint-slot piece (one colour). Scroll rods are wood,
finials metal, the hanging print the paint slot.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("lamps2")

# tripod floor lamp (total height 1.6) ---------------------------------------------------------
LEG_TOP = 1.20
LEG_R = 0.30
SHADE_R = 0.25
SHADE_Y0, SHADE_Y1 = 1.18, 1.60


def tripod_legs(bm):
    for ang in (90, 210, 330):
        a = math.radians(ang)
        c, s = math.cos(a), math.sin(a)
        post(bm, LEG_R * c, LEG_R * s, 0.03, 0.035 * c, 0.035 * s, 0.045, 0.0, LEG_TOP)


def tripod_hub(bm):
    lathe(bm, [(0, 1.10), (0.05, 1.10), (0.06, 1.13), (0.06, 1.17), (0.02, 1.18), (0.012, 1.24),
               (0.012, 1.30), (0, 1.30)], seg=16)


def tripod_shade(bm):
    r = SHADE_R
    lathe(bm, [(0, SHADE_Y0), (r - 0.01, SHADE_Y0), (r, SHADE_Y0 + 0.01), (r, SHADE_Y1 - 0.01),
               (r - 0.01, SHADE_Y1), (0, SHADE_Y1)], seg=24)


F.piece("l2_tripod_legs", "wood", tripod_legs)
F.piece("l2_tripod_hub", "metal", tripod_hub, smooth=50)
F.piece("l2_tripod_shade", "linen", tripod_shade, smooth=40)

# mushroom table lamp (0.30 tall, one colour) ----------------------------------------------------


def mushroom_body(bm):
    prof = [(0, 0), (0.075, 0), (0.075, 0.014), (0.032, 0.032), (0.028, 0.16), (0.14, 0.16), (0.14, 0.166)]
    for a in (15, 30, 45, 60, 75):
        prof.append((0.14 * math.cos(math.radians(a)) + 0.0, 0.166 + 0.134 * math.sin(math.radians(a))))
    prof.append((0, 0.30))
    lathe(bm, prof, seg=24)


F.piece("l2_mushroom_body", "paint", mushroom_body, smooth=50)

# tall wall scroll (wall mount, origin bottom centre, wall at +z) --------------------------------
SW, SH = 0.45, 1.30
ROD_R = 0.016
ROD_W = 0.47


def scroll_rods(bm):
    for y in (ROD_R, SH - ROD_R):
        tube_x(bm, -ROD_W / 2, ROD_W / 2, y, 0, ROD_R, seg=10)


def scroll_finials(bm):
    for sx in (-1, 1):
        for y in (ROD_R, SH - ROD_R):
            ball(bm, sx * (ROD_W / 2 + 0.006), y, 0, 0.016, u=8, v_=6)


def scroll_print(bm):
    box(bm, 0, SH / 2, 0, SW - 0.02, SH - 2 * ROD_R, 0.006, bevel=0.0008)


F.piece("l2_scroll_rods", "wood", scroll_rods, smooth=50)
F.piece("l2_scroll_finials", "metal", scroll_finials, smooth=50)
F.piece("l2_scroll_print", "paint", scroll_print)

# items -------------------------------------------------------------------------------------
WHITE_OAK, WALNUT, BLACK, BRASS = "#D8C3A0", "#6B4A33", "#1F1F20", "#B08D3A"
CREAM, TERRA, SAGE, INDIGO = "#F2E8D0", "#C26A47", "#9CAF88", "#2F3E6B"

F.item("lamp_tripod_floor", "light", ["l2_tripod_legs", "l2_tripod_hub", "l2_tripod_shade"],
       [("White oak", {"wood": WHITE_OAK, "metal": BRASS, "linen": CREAM}),
        ("Walnut", {"wood": WALNUT, "metal": BRASS, "linen": "#EFE4CC"}),
        ("Matte black", {"wood": BLACK, "metal": BRASS, "linen": CREAM})],
       kind="lamp", note="linen drum shade glows; one leg at +z; shade centre y 1.39")
F.item("lamp_mushroom_table", "light", ["l2_mushroom_body"],
       [("Terracotta", {"paint": TERRA}), ("Sage", {"paint": SAGE}), ("Cream", {"paint": CREAM})],
       expect=(0.28, 0.30, 0.28), kind="lamp", note="surface mount, one colour")
F.item("scroll_wall_tall", "decor", ["l2_scroll_rods", "l2_scroll_finials", "l2_scroll_print"],
       [("Cream", {"wood": WALNUT, "metal": BRASS, "paint": CREAM}),
        ("Indigo", {"wood": WHITE_OAK, "metal": BRASS, "paint": INDIGO}),
        ("Sage", {"wood": BLACK, "metal": BRASS, "paint": SAGE})],
       mount="wall", note="origin bottom centre, wall at +z, 1.3 tall so mountHeight at most 1.1")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
