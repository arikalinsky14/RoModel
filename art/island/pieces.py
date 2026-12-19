"""Island piece kit (furniture batch 1, task 3): farmhouse kitchen island, counter stool, range hood.

Run: bash scripts/blender.sh --background --python art/island/pieces.py -- art/out
Family "island" via art/common/kit.py. Front at -z (Blender -Y), origin at the floor centre.
Island: paint base with two shaker doors on -z and a recessed toe kick, a separate stone top that
overhangs 0.27 m on +z for stools, a separate metal pull piece. Stool: wood frame with four splayed
legs, a foot ring and a low back at +z, padded round seat as its own fabric piece. Range hood: steel
tapered canopy and chimney, wall item with the back at +z and the origin at the bottom centre.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

KIT.HEX["stone"] = "#EDEBE6"
KIT.SURF["stone"] = (0.0, 0.4)

F = KIT.Family("island")
hullb = KIT.LV.hullb
torus = KIT.KK.torus

# island ------------------------------------------------------------------------------------
BW, BD, BH = 1.20, 0.75, 0.86  # base block, top sits at 0.90
TW, TD, TT = 1.30, 1.05, 0.04  # top slab
BZ = -TD / 2 + 0.03 + BD / 2  # base centre z: 0.03 front reveal, the rest overhangs on +z
TOE, TOE_IN = 0.10, 0.06
FZ = BZ - BD / 2  # front face of the carcass
DOOR_T = 0.02
DOOR_H = BH - TOE - 0.03
DOOR_W = (BW - 0.02 - 0.004) / 2
STILE = 0.06


def island_base(bm):
    t = 0.018
    for sx in (-1, 1):
        box(bm, sx * (BW / 2 - t / 2), (BH + TOE) / 2, BZ, t, BH - TOE, BD, bevel=0.002)
    inner = BW - 2 * t
    box(bm, 0, BH - 0.03, BZ, inner, 0.06, BD - 0.02, bevel=0.002)  # top deck
    box(bm, 0, TOE + 0.01, BZ, inner, 0.02, BD - 0.02, bevel=0.002)  # bottom deck
    box(bm, 0, TOE / 2, FZ + TOE_IN + 0.009, BW - 0.04, TOE, 0.018, bevel=0.0015)  # toe kick, recessed
    for sx in (-1, 1):  # toe kick returns
        box(bm, sx * (BW / 2 - 0.02), TOE / 2, BZ + TOE_IN / 2 - 0.0, 0.02, TOE, BD - TOE_IN - 0.02, bevel=0.0015)
    # back with a shaker panel on the seating side
    bz = BZ + BD / 2
    box(bm, 0, (BH + TOE) / 2, bz - 0.009, inner, BH - TOE, 0.018, bevel=0.002)
    for sx in (-1, 1):
        box(bm, sx * 0.31, (BH + TOE) / 2, bz + 0.004, 0.50, BH - TOE - 0.12, 0.012, bevel=0.003)
    # centre divider
    box(bm, 0, (BH + TOE) / 2, BZ, 0.018, BH - TOE, BD - 0.03, bevel=0.0015)
    # two shaker doors on the -z face
    cy = TOE + 0.012 + DOOR_H / 2
    zf = FZ - DOOR_T / 2 + 0.002
    for sx in (-1, 1):
        cx = sx * (DOOR_W / 2 + 0.002)
        for ex in (-1, 1):  # stiles
            box(bm, cx + ex * (DOOR_W / 2 - STILE / 2), cy, zf, STILE, DOOR_H, DOOR_T, bevel=0.0018)
        iw = DOOR_W - 2 * STILE
        for ey in (-1, 1):  # rails
            box(bm, cx, cy + ey * (DOOR_H / 2 - STILE / 2), zf, iw + 0.002, STILE, DOOR_T, bevel=0.0018)
        box(bm, cx, cy, zf + 0.005, iw + 0.004, DOOR_H - 2 * STILE + 0.004, 0.008, bevel=0.001)  # recessed panel


def island_top(bm):
    box(bm, 0, BH + TT / 2, 0, TW, TT, TD, bevel=0.007, seg=2)


def island_pulls(bm):
    zf = FZ - DOOR_T + 0.002
    for sx in (-1, 1):
        cx = sx * 0.045
        cy = BH - 0.03 - 0.19  # near the top of the door, on the centre stile
        for ey in (-1, 1):
            box(bm, cx, cy + ey * 0.055, zf - 0.012, 0.012, 0.012, 0.024, bevel=0.001)
        box(bm, cx, cy, zf - 0.028, 0.012, 0.14, 0.012, bevel=0.002)


F.piece("island_base", "paint", island_base)
F.piece("island_top", "stone", island_top)
F.piece("island_pulls", "metal", island_pulls)

# stool -------------------------------------------------------------------------------------
SEAT_Y0, SEAT_Y1 = 0.58, 0.65
R_BOT, R_TOP = 0.24, 0.205  # leg centre radius at the floor and at the seat frame


def leg_pos(sx, sz, r):
    k = r / math.sqrt(2)
    return sx * k, sz * k


def stool_frame(bm):
    for sx in (-1, 1):
        for sz in (-1, 1):
            bx, bz = leg_pos(sx, sz, R_BOT)
            tx, tz = leg_pos(sx, sz, R_TOP)
            post(bm, bx, bz, 0.036, tx, tz, 0.03, 0.0, SEAT_Y0)
            if sz == 1:  # back posts rise into a low back
                px, pz = leg_pos(sx, sz, R_TOP)
                post(bm, px, pz, 0.03, sx * 0.135, 0.205, 0.026, SEAT_Y0 - 0.02, 0.88)
    rf = R_BOT - (R_BOT - R_TOP) * 0.25 / SEAT_Y0
    torus(bm, 0, 0.25, 0, rf, 0.011, nu=20, nv=8)  # foot ring
    torus(bm, 0, SEAT_Y0 - 0.015, 0, R_TOP - 0.005, 0.014, nu=20, nv=8)  # seat frame ring
    box(bm, 0, 0.80, 0.208, 0.27, 0.09, 0.022, bevel=0.005, seg=1)  # low back rail
    box(bm, 0, 0.70, 0.205, 0.27, 0.03, 0.02, bevel=0.003)  # lower back rail


def stool_seat(bm):
    r = 0.19
    lathe(bm, [(0, SEAT_Y0), (r - 0.025, SEAT_Y0), (r, SEAT_Y0 + 0.014), (r + 0.003, SEAT_Y0 + 0.04),
               (r - 0.012, SEAT_Y1 - 0.006), (r - 0.04, SEAT_Y1), (0, SEAT_Y1 + 0.004)], seg=20)


F.piece("stool_frame", "wood", stool_frame, smooth=50)
F.piece("stool_seat", "fabric", stool_seat, smooth=50)

# range hood --------------------------------------------------------------------------------
HW, HD = 0.76, 0.50
CAN_H = 0.24
CH_W, CH_D, TOP = 0.32, 0.26, 0.75


def hood_body(bm):
    # canopy: wide open mouth tapering to the chimney, back flush with the wall at +z
    hullb(bm, [(sx * HW / 2, 0.0, sz) for sx in (-1, 1) for sz in (-HD / 2, HD / 2)] +
          [(sx * CH_W / 2, CAN_H, sz) for sx in (-1, 1) for sz in (HD / 2 - CH_D, HD / 2)], r=0.004, seg=1)
    box(bm, 0, 0.012, 0, HW, 0.024, HD, bevel=0.004)  # front and side lip
    box(bm, 0, (CAN_H + TOP) / 2, HD / 2 - CH_D / 2, CH_W, TOP - CAN_H, CH_D, bevel=0.004)  # chimney
    box(bm, 0, TOP - 0.01, HD / 2 - CH_D / 2, CH_W + 0.02, 0.02, CH_D + 0.01, bevel=0.004)  # cap


F.piece("hood_body", "steel", hood_body)

# items -------------------------------------------------------------------------------------
ISLAND_LOOKS = [
    ("White and white stone", {"paint": "#F1EFE9", "stone": "#ECEAE4", "metal": "#C9A13A"}),
    ("Sage and black stone", {"paint": "#9DAE97", "stone": "#2B2B2E", "metal": "#1E1E20"}),
    ("Navy and white stone", {"paint": "#2D3F5E", "stone": "#ECEAE4", "metal": "#C9A13A"}),
    ("Walnut and black stone", {"paint": "#5B3D2A", "stone": "#2B2B2E", "metal": "#C9A13A"}),
]
STOOL_LOOKS = [
    ("Walnut and oatmeal", {"wood": "#5B3D2A", "fabric": "#D9CDB4"}),
    ("White oak and sage", {"wood": "#CDB48E", "fabric": "#9DAE97"}),
    ("Black and navy", {"wood": "#26262A", "fabric": "#2D3F5E"}),
]
HOOD_LOOKS = [
    ("Stainless", {"steel": "#B8BBBE"}),
    ("Matte black", {"steel": "#2A2A2D"}),
    ("White", {"steel": "#EEEDE8"}),
]

F.item("kitchen_island", "kitchen", ["island_base", "island_top", "island_pulls"], ISLAND_LOOKS,
       expect=(1.30, 0.90, 1.072), note="doors on -z, 0.27 m seating overhang on +z, top at y 0.90; origin top centre footprint")
F.item("counter_stool", "kitchen", ["stool_frame", "stool_seat"], STOOL_LOOKS, expect=(0.472, 0.88, 0.472),
       note="seat top 0.65, low back at +z")
F.item("range_hood", "kitchen", ["hood_body"], HOOD_LOOKS, expect=(0.76, 0.75, 0.50), mount="wall",
       note="wall item, back at +z, origin bottom centre; mount so the bottom sits about 1.65 m up")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
