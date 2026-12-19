"""Beds2 piece kit (furniture batch 3, group 2): upholstered queen bed, canopy queen bed, kids twin bed.

Run: bash scripts/blender.sh --background --python art/beds2/pieces.py -- art/out
Head of every bed at +z, flush with the footprint edge. Only the frames are new. The bedding and pillows are
reused from family bedroom (bed_bedding_queen, bed_bedding_twin, bed_pillow), at the offsets of the existing
beds (bedding (0, 0.28, -0.0025), pillows z 0.83 and y 0.605 in the bedroom frame). Like family bedset, the
items here list the new pieces only; preview.py adds the reused pieces and prints the total triangles.
Every z offset below already has the centring shift SH applied (the footprint is centred on the origin).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

KIT.HEX.update({"velvet": "#6F7F8E"})
KIT.SURF.update({"velvet": (0.0, 0.95)})

F = KIT.Family("beds2")

# bedroom frame (as the existing beds): mattress z -1.0225 to 1.0175, deck top y 0.28, pillows z 0.83
HEAD = 1.075  # front plane of every headboard (pillows reach 1.071)
FOOT = -1.09  # foot end

# upholstered queen -----------------------------------------------------------------------------
UB_HEAD_Z1 = HEAD + 0.12
UB_SH = -(FOOT + UB_HEAD_Z1) / 2  # centring shift


def ub_frame(bm):
    zc, zl = (FOOT + HEAD) / 2, HEAD - FOOT
    soft(bm, 0, 0.22, zc, 1.76, 0.16, zl, r=0.03, seg=2)  # padded deck, y 0.14 to 0.30
    for sx in (-1, 1):  # padded side rails, inner face 0.81 (bedding is 0.8 half wide)
        soft(bm, sx * 0.845, 0.30, zc, 0.07, 0.32, zl, r=0.03, seg=2)
    soft(bm, 0, 0.30, FOOT + 0.04, 1.76, 0.32, 0.08, r=0.03, seg=2)  # padded foot rail
    for i in (-1, 0, 1):  # tufted headboard: three padded panels with a seam between them
        soft(bm, i * 0.63, 0.73, (HEAD + UB_HEAD_Z1) / 2, 0.62, 1.14, 0.12, r=0.05, seg=2)


def ub_legs(bm):
    for sx in (-1, 1):
        for z in (FOOT + 0.10, HEAD - 0.10):
            post(bm, sx * 0.80, z, 0.05, sx * 0.80, z, 0.07, 0.0, 0.15)


F.piece("ub_frame", "velvet", ub_frame, smooth=50)
F.piece("ub_legs", "wood", ub_legs)

# canopy queen ----------------------------------------------------------------------------------
CN_HEAD_Z1 = 1.115
CN_SH = -(FOOT + CN_HEAD_Z1) / 2
PW = 0.06  # post thickness
PX = 0.855
PZ0, PZ1 = FOOT + PW / 2, CN_HEAD_Z1 - PW / 2
TOP = 2.0


def cn_frame(bm):
    for sx in (-1, 1):
        for z in (PZ0, PZ1):
            box(bm, sx * PX, TOP / 2, z, PW, TOP, PW, bevel=0.006, seg=1)  # corner posts
        box(bm, sx * PX, 0.255, (PZ0 + PZ1) / 2, 0.05, 0.21, PZ1 - PZ0, bevel=0.005, seg=1)  # side rails y 0.15-0.36
        box(bm, sx * PX, TOP - 0.03, (PZ0 + PZ1) / 2, 0.05, 0.06, PZ1 - PZ0, bevel=0.005, seg=1)  # top side rails
    xl = 2 * PX - PW
    for z in (PZ0, PZ1):
        box(bm, 0, TOP - 0.03, z, xl, 0.06, 0.05, bevel=0.005, seg=1)  # top end rails
    box(bm, 0, 0.24, (PZ0 + PZ1) / 2, xl, 0.08, PZ1 - PZ0 - 0.05, bevel=0.004, seg=1)  # deck frame, under the bedding
    zh = PZ1 + 0.005
    box(bm, 0, 1.00, zh, xl, 0.07, 0.03, bevel=0.004, seg=1)  # head top rail
    box(bm, 0, 0.45, zh, xl, 0.09, 0.03, bevel=0.004, seg=1)  # head bottom rail
    for i in range(7):  # head slats
        box(bm, -0.72 + i * 0.24, 0.725, zh, 0.05, 0.56, 0.025, bevel=0.004, seg=1)
    box(bm, 0, 0.55, PZ0, xl, 0.07, 0.03, bevel=0.004, seg=1)  # foot rail
    box(bm, 0, 0.35, PZ0, xl, 0.07, 0.03, bevel=0.004, seg=1)


def cn_finials(bm):
    for sx in (-1, 1):
        for z in (PZ0, PZ1):
            ball(bm, sx * PX, TOP + 0.03, z, 0.03, u=8, v_=5)


F.piece("cn_frame", "wood", cn_frame)
F.piece("cn_finials", "metal", cn_finials, smooth=50)

# kids twin -------------------------------------------------------------------------------------
KD_HEAD_Z1 = HEAD + 0.07
KD_SH = -(FOOT + KD_HEAD_Z1) / 2
KD_W = 1.21


def kd_frame(bm):
    zc, zl = (FOOT + HEAD) / 2, HEAD - FOOT
    soft(bm, 0, 0.22, zc, 1.12, 0.12, zl, r=0.02, seg=2)  # deck, y 0.16 to 0.28
    for sx in (-1, 1):
        soft(bm, sx * 0.575, 0.30, zc, 0.06, 0.26, zl, r=0.025, seg=2)  # low side rails
    soft(bm, 0, 0.36, FOOT + 0.03, KD_W, 0.40, 0.06, r=0.06, seg=3)  # low rounded footboard
    soft(bm, 0, 0.60, (HEAD + KD_HEAD_Z1) / 2, KD_W, 0.90, 0.07, r=0.20, seg=4)  # tall headboard, big rounded corners


def kd_legs(bm):
    for sx in (-1, 1):
        for z in (FOOT + 0.08, HEAD - 0.08):
            post(bm, sx * 0.575, z, 0.05, sx * 0.575, z, 0.06, 0.0, 0.16)


def kd_knobs(bm):
    for sx in (-1, 1):
        ball(bm, sx * 0.33, 1.06, (HEAD + KD_HEAD_Z1) / 2, 0.035, u=8, v_=5)


F.piece("kd_frame", "paint", kd_frame, smooth=50)
F.piece("kd_legs", "wood", kd_legs)
F.piece("kd_knobs", "knob", kd_knobs, smooth=50)

# items (new pieces only) ----------------------------------------------------------------------
WOOD_L = {"wood": "#B9885A", "metal": "#C9A13A"}
LOOKS_UB = [("Slate velvet", {"velvet": "#6F7F8E", "wood": "#5E3F2C"}),
            ("Blush velvet", {"velvet": "#C9A3A0", "wood": "#D8C3A0"}),
            ("Forest velvet", {"velvet": "#3F5E4A", "wood": "#2B2B2B"})]
LOOKS_CN = [("White oak", {"wood": "#D8C3A0", "metal": "#202020"}),
            ("Walnut", {"wood": "#5E3F2C", "metal": "#C9A13A"}),
            ("Matte black", {"wood": "#2B2B2B", "metal": "#C9A13A"})]
LOOKS_KD = [("Sky blue", {"paint": "#9CC3DA", "wood": "#D8C3A0", "knob": "#F3EFE6"}),
            ("Sunny", {"paint": "#EBCB6B", "wood": "#D8C3A0", "knob": "#F3EFE6"}),
            ("Mint", {"paint": "#A9D4B8", "wood": "#D8C3A0", "knob": "#F3EFE6"})]


def z(sh):
    return (None, None, KIT.Rel(sh))


F.item("bed_upholstered_queen", "bedroom", [("ub_frame", z(UB_SH)), ("ub_legs", z(UB_SH))], LOOKS_UB,
       note="new pieces only; controller adds bed_bedding_queen and two bed_pillow, see preview.py")
F.item("bed_canopy_queen", "bedroom", [("cn_frame", z(CN_SH)), ("cn_finials", z(CN_SH))], LOOKS_CN,
       note="new pieces only; controller adds bed_bedding_queen and two bed_pillow, see preview.py")
F.item("bed_kids_twin", "bedroom", [("kd_frame", z(KD_SH)), ("kd_legs", z(KD_SH)), ("kd_knobs", z(KD_SH))], LOOKS_KD,
       note="new pieces only; controller adds bed_bedding_twin and one bed_pillow, see preview.py")

# reused bedroom pieces, offsets in the centred item frame (bedroom frame offset plus the item shift)
REUSE = {
    "bed_upholstered_queen": (UB_SH, "queen"),
    "bed_canopy_queen": (CN_SH, "queen"),
    "bed_kids_twin": (KD_SH, "twin"),
}


def reused(iid):
    sh, kind = REUSE[iid]
    if kind == "queen":
        return [("bed_bedding_queen", (0, 0.28, -0.0025 + sh)), ("bed_pillow", (-0.37, 0.605, 0.83 + sh)),
                ("bed_pillow", (0.37, 0.605, 0.83 + sh))]
    return [("bed_bedding_twin", (0, 0.28, -0.0025 + sh)), ("bed_pillow", (0, 0.605, 0.83 + sh))]


if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
