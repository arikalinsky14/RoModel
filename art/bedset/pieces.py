"""Bedset piece kit (furniture batch 1, task 1): platform bed frame and headboard, nightstand, writing desk.

Run: bash scripts/blender.sh --background --python art/bedset/pieces.py -- art/out
Japandi and mid-century look: white oak, walnut, matte black. Head of the bed at +z (against the wall);
nightstand and desk fronts at -z. The bed reuses bed_bedding_queen and bed_pillow of family bedroom (not
rebuilt or exported here; preview.py adds them for the contact sheet). Wood slot for frames, drawer
fronts and legs, metal slot for the pull (matte black).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("bedset")

# platform bed ---------------------------------------------------------------------------------
BZ0, BZ1 = -1.04, 1.06  # frame deck, foot to head (mattress spans -1.02 to 1.015)
BW = 1.72
DECK_Y0, DECK_Y1 = 0.20, 0.28  # top at 0.28 so bed_bedding_queen sits on it


def bed_frame(bm):
    zc, zl = (BZ0 + BZ1) / 2, BZ1 - BZ0
    box(bm, 0, (DECK_Y0 + DECK_Y1) / 2, zc, BW, DECK_Y1 - DECK_Y0, zl, bevel=0.012, seg=2)
    # recessed shadow plinth under the deck makes it read as a floating platform
    box(bm, 0, 0.14, zc, BW - 0.16, 0.12, zl - 0.16, bevel=0.004)
    for sx in (-1, 1):
        for z in (BZ0 + 0.09, BZ1 - 0.09):
            post(bm, sx * (BW / 2 - 0.08), z, 0.05, sx * (BW / 2 - 0.08), z, 0.07, 0.0, DECK_Y0)


HB_Z = 1.09  # headboard centre, 0.08 thick: 1.05 to 1.13
HB_W, HB_H = 1.78, 0.92


def bed_headboard(bm):
    box(bm, 0, 0.58, HB_Z, HB_W, 0.68, 0.08, bevel=0.014, seg=2)  # slab, y 0.24 to 0.92
    for sx in (-1, 1):
        box(bm, sx * (HB_W / 2 - 0.05), 0.12, HB_Z, 0.07, 0.24, 0.07, bevel=0.006)  # feet down to the floor
    for i in range(5):  # vertical slat ridges on the front face
        box(bm, -0.64 + i * 0.32, 0.58, HB_Z - 0.044, 0.05, 0.52, 0.014, bevel=0.004)


F.piece("bs_bed_frame", "wood", bed_frame)
F.piece("bs_bed_headboard", "wood", bed_headboard)

# nightstand -----------------------------------------------------------------------------------
NW, NH, ND = 0.50, 0.55, 0.40
NF = -ND / 2 + 0.02  # case front plane (drawer front stands 0.012 proud of it)
N_LEG = 0.22  # leg height


def tapered_legs(bm, w, d, inset, top, h, wb=0.028, wt=0.042, splay=0.014):
    for sx in (-1, 1):
        for sz in (-1, 1):
            tx, tz = sx * (w / 2 - inset), sz * (d / 2 - inset)
            post(bm, tx + sx * splay, tz + sz * splay, wb, tx, tz, wt, 0.0, h)


def night_case(bm):
    box(bm, 0, NH - 0.015, 0, NW, 0.03, ND, bevel=0.007, seg=2)  # top
    cy0, cy1 = N_LEG, NH - 0.03
    cw, cd = NW - 0.04, ND - 0.06
    for sx in (-1, 1):
        box(bm, sx * (cw / 2 - 0.009), (cy0 + cy1) / 2, 0.02, 0.018, cy1 - cy0, cd, bevel=0.003)  # sides
    box(bm, 0, (cy0 + cy1) / 2, 0.02 + cd / 2 - 0.009, cw, cy1 - cy0, 0.018, bevel=0.002)  # back
    box(bm, 0, cy0 + 0.009, 0.02, cw, 0.018, cd, bevel=0.003)  # bottom shelf
    box(bm, 0, 0.35, 0.02, cw, 0.018, cd, bevel=0.003)  # divider under the drawer
    box(bm, 0, 0.43, NF + 0.008, cw - 0.02, 0.14, 0.014, bevel=0.003)  # drawer box front plane in the opening
    box(bm, 0, 0.43, NF - 0.006, cw - 0.012, 0.15, 0.016, bevel=0.004)  # drawer front, proud
    tapered_legs(bm, NW, ND, 0.04, NH, N_LEG + 0.01)


PULL_W = 0.12


def pull_bar(bm):
    """Slim bar pull, 0.12 wide, standing off the drawer front. Place at the drawer front face."""
    z = NF - 0.014  # drawer front face
    for sx in (-1, 1):
        box(bm, sx * 0.045, 0.43, z - 0.007, 0.012, 0.012, 0.014, bevel=0.002, seg=1)
    box(bm, 0, 0.43, z - 0.017, PULL_W, 0.014, 0.014, bevel=0.003, seg=1)


F.piece("bs_night_case", "wood", night_case)
F.piece("bs_pull_bar", "metal", pull_bar)

# writing desk ---------------------------------------------------------------------------------
DW, DH, DD = 1.20, 0.75, 0.60
D_APRON_Y0, D_APRON_Y1 = 0.625, 0.72
D_FRONT = -DD / 2 + 0.06  # apron front plane


def desk_case(bm):
    box(bm, 0, DH - 0.015, 0, DW, 0.03, DD, bevel=0.007, seg=2)  # top
    aw, ad = DW - 0.12, DD - 0.12
    ay, ah = (D_APRON_Y0 + D_APRON_Y1) / 2, D_APRON_Y1 - D_APRON_Y0
    box(bm, 0, ay, D_FRONT + 0.008, aw, ah, 0.016, bevel=0.003)  # front apron
    box(bm, 0, ay, -D_FRONT - 0.008, aw, ah, 0.016, bevel=0.003)  # back apron
    for sx in (-1, 1):
        box(bm, sx * (aw / 2 - 0.008), ay, 0, 0.016, ah, ad, bevel=0.003)  # side aprons
    box(bm, 0, ay, D_FRONT - 0.006, 0.46, ah - 0.01, 0.018, bevel=0.004)  # drawer front, proud of the apron
    tapered_legs(bm, DW, DD, 0.045, D_APRON_Y1, DH - 0.03, wb=0.03, wt=0.048)


DESK_PULL_Y = 0.625 + (D_APRON_Y1 - D_APRON_Y0) / 2


F.piece("bs_desk_case", "wood", desk_case)


def pil_at(x):
    return ("bed_pillow", (x, None, None))


OAK = {"wood": "#D8C3A0", "metal": "#202020"}
WALNUT = {"wood": "#5E3F2C", "metal": "#202020"}
BLACK = {"wood": "#2B2B2B", "metal": "#B9A27A"}
LOOKS = [("White oak", OAK), ("Walnut", WALNUT), ("Matte black", BLACK)]

F.item("bed_platform_frame_only", "bedroom", ["bs_bed_frame", "bs_bed_headboard"], LOOKS,
       note="new pieces only; the controller adds bed_bedding_queen (0, 0.28, -0.0025) and two bed_pillow "
            "(+-0.37, 0.605, 0.83) from family bedroom")
F.item("nightstand_modern", "bedroom", ["bs_night_case", "bs_pull_bar"], LOOKS, expect=(0.50, 0.55, 0.418),
       note="one drawer over an open shelf, tapered legs; front at -z")
F.item("desk_writing", "bedroom", ["bs_desk_case", ("bs_pull_bar", (0.0, DESK_PULL_Y - 0.007, D_FRONT - 0.006 - 0.009 - 0.012))], LOOKS,
       expect=(1.20, 0.75, 0.60), note="slim apron, one drawer; pull z sits on the drawer front")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
