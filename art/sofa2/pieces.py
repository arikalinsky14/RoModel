"""Sofa2 piece kit (furniture batch 3, group 1): corner sectional and Y-back dining chair.

Run: bash scripts/blender.sh --background --python art/sofa2/pieces.py -- art/out
Family "sofa2" (see art/common/kit.py). Fronts face -z. Sectional: L shape 2.6 x 1.9, chaise on the left (-x)
reaching the front, back along +z, one arm on the right. Fabric body, seat cushions and back cushions are
separate fabric pieces, tapered wood legs. Chair: wood frame (raked back legs, curved top rail, Y splat) and
a woven seat in the fabric slot. Parts are drawn in the item frame, so footprints are centred on the origin.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("sofa2")

# sectional ---------------------------------------------------------------------------------
# x -1.3..1.3 (chaise at x -1.3..-0.5), z -0.95 (front of chaise)..0.95 (back), main seat front at z -0.02
def sec_body(bm):
    soft(bm, -0.9, 0.27, 0.0, 0.8, 0.26, 1.9, r=0.04, seg=3)        # chaise base, y 0.14 to 0.40
    soft(bm, 0.4, 0.27, 0.465, 1.8, 0.26, 0.97, r=0.04, seg=3)      # main base
    soft(bm, 0.0, 0.57, 0.85, 2.6, 0.34, 0.20, r=0.05, seg=3)       # back, y 0.40 to 0.74
    soft(bm, 1.20, 0.51, 0.40, 0.20, 0.22, 1.10, r=0.05, seg=3)     # right arm, y 0.40 to 0.62


def sec_seat(bm):
    soft(bm, -0.90, 0.47, -0.39, 0.78, 0.14, 1.12, r=0.045, seg=3)  # chaise cushion
    soft(bm, -0.09, 0.47, 0.265, 0.80, 0.14, 0.58, r=0.045, seg=3)
    soft(bm, 0.72, 0.47, 0.265, 0.78, 0.14, 0.58, r=0.045, seg=3)


def sec_back(bm):
    for cx, w in ((-0.90, 0.78), (-0.09, 0.80), (0.72, 0.78)):
        soft(bm, cx, 0.69, 0.65, w, 0.38, 0.20, r=0.06, seg=3, lean=0.08)


def sec_legs(bm):
    for x, z in ((-1.18, -0.83), (-0.62, -0.83), (-1.18, 0.83), (-0.62, 0.05), (1.18, 0.83), (1.18, 0.05)):
        post(bm, x, z, 0.04, x, z, 0.06, 0.0, 0.15)


F.piece("sf_sec_body", "fabric", sec_body, smooth=45)
F.piece("sf_sec_seat", "fabric", sec_seat, smooth=45)
F.piece("sf_sec_back", "fabric", sec_back, smooth=45)
F.piece("sf_sec_legs", "wood", sec_legs)

# Y-back chair ------------------------------------------------------------------------------
def beam(bm, p0, p1, w, d):
    """Flat bar from p0 to p1 (x, y), width w along x, depth d along z, centred on z=p0 z."""
    pts = []
    for (x, y, z) in (p0, p1):
        for sx in (-1, 1):
            for sz in (-1, 1):
                pts.append((x + sx * w / 2, y, z + sz * d / 2))
    hull(bm, pts)


def chair_frame(bm):
    for sx in (-1, 1):
        post(bm, sx * 0.205, -0.20, 0.045, sx * 0.205, -0.20, 0.036, 0.0, 0.42)           # front legs
        post(bm, sx * 0.205, 0.20, 0.045, sx * 0.205, 0.255, 0.034, 0.0, 0.88)            # raked back legs
    soft(bm, 0, 0.375, -0.20, 0.37, 0.07, 0.035, r=0.01, seg=1)                            # seat rails
    soft(bm, 0, 0.375, 0.205, 0.37, 0.07, 0.035, r=0.01, seg=1)
    for sx in (-1, 1):
        soft(bm, sx * 0.205, 0.375, 0.0, 0.035, 0.07, 0.40, r=0.01, seg=1)
    n = 12
    for i in range(n):  # curved top rail, middle bowed back
        pts = []
        for k in (i, i + 1):
            x = -0.205 + 0.41 * k / n
            zc = 0.255 + 0.04 * (1 - (x / 0.205) ** 2)
            for y in (0.755, 0.88):
                for dz in (-0.0165, 0.0165):
                    pts.append((x, y, zc + dz))
        hull(bm, pts)
    zs = 0.27  # splat plane, between the rail and the seat
    beam(bm, (0, 0.46, zs), (0, 0.62, zs), 0.05, 0.02)                                     # stem
    for sx in (-1, 1):
        beam(bm, (0, 0.60, zs), (sx * 0.095, 0.77, zs + 0.02), 0.045, 0.02)                # Y arms


def chair_seat(bm):
    soft(bm, 0, 0.43, 0.0, 0.40, 0.06, 0.40, r=0.022, seg=3)


F.piece("sf_ychair_frame", "wood", chair_frame, smooth=40)
F.piece("sf_ychair_seat", "fabric", chair_seat, smooth=45)

WALNUT = "#5E3F2C"
OAK = "#D8C3A0"
BLACK = "#2E2E30"
LOOKS = [
    ("Oatmeal", {"fabric": "#CFC3AA", "wood": WALNUT}),
    ("Slate", {"fabric": "#5D6670", "wood": OAK}),
    ("Moss", {"fabric": "#6F7A52", "wood": WALNUT}),
    ("Rust", {"fabric": "#A9553A", "wood": BLACK}),
]
CLOOKS = [
    ("Cane", {"fabric": "#CDB27A", "wood": WALNUT}),
    ("Sage", {"fabric": "#8E9B7C", "wood": OAK}),
    ("Ink", {"fabric": "#3A3F4A", "wood": BLACK}),
]
F.item("sectional_corner", "living", ["sf_sec_body", "sf_sec_seat", "sf_sec_back", "sf_sec_legs"], LOOKS,
       expect=(2.6, 0.88, 1.9), note="L sectional, chaise on the left to the front, right arm, back along +z")
F.item("chair_yback", "dining", [("sf_ychair_frame", (None, None, Rel(-0.0445))), ("sf_ychair_seat", (None, None, Rel(-0.0445)))], CLOOKS,
       note="Y splat, curved top rail, woven seat in the fabric slot")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
