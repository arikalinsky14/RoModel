"""Bedroom piece kit (phase 5 task 11): queen and twin bed, 6 drawer dresser, nightstand. 1994 honey oak.

Run: bash scripts/blender.sh --background --python art/bedroom/pieces.py -- art/out
Builds the pieces of family "bedroom" (see art/common/kit.py for the frame, the re-centring and the
items.json that the run writes). Head of the bed at +z (against the wall), front of the dresser and
nightstand at -z. Oak pieces use the wood slot, bedspread the fabric slot, pillows the linen slot,
pulls the metal slot (polished brass).
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("bedroom")

LEN = 2.03  # mattress length (queen and twin XL share it, so side rails and pillows are the same)
POST = 0.07
POST_Z = LEN / 2 + 0.045  # head and foot post centres, +z is the head
RAIL_Y0, RAIL_Y1 = 0.20, 0.36
MAT_Y0, MAT_Y1 = 0.28, 0.60


def post_with_finial(bm, x, z, h):
    box(bm, x, h / 2, z, POST, h, POST, bevel=0.006, seg=1)
    ball(bm, x, h + 0.035, z, 0.042, u=12, v_=8)


def board(bm, m, head):
    """Headboard (tall) or footboard (low) for a mattress half width m, as oak posts and a raised panel."""
    px = m + 0.075
    z = POST_Z if head else -POST_Z
    h = 1.24 if head else 0.64
    for sx in (-1, 1):
        post_with_finial(bm, sx * px, z, h)
    iw = 2 * px - POST + 0.01  # panel runs into the posts
    if head:
        box(bm, 0, 1.17, z, 2 * px + 0.02, 0.10, 0.05, bevel=0.01, seg=2)  # cap rail with overhang
        box(bm, 0, 0.30, z, iw, 0.20, 0.04, bevel=0.004)  # lower rail
        box(bm, 0, 0.745, z, iw, 0.76, 0.025, bevel=0.003)  # panel board up to the cap rail
        # raised panel on the front face (toward the foot, -z)
        K.frustum(bm, 0, 0.74, z - 0.0125, z - 0.0125 - 0.014, iw - 0.12, 0.52, 0.03)
    else:
        box(bm, 0, 0.60, z, 2 * px + 0.02, 0.07, 0.05, bevel=0.008, seg=2)
        box(bm, 0, 0.30, z, iw, 0.16, 0.04, bevel=0.004)
        box(bm, 0, 0.45, z, iw, 0.20, 0.025, bevel=0.003)
        K.frustum(bm, 0, 0.45, z + 0.0125, z + 0.0125 + 0.014, iw - 0.12, 0.14, 0.025)  # panel faces the foot side


def board_q_head(bm):
    board(bm, 0.76, True)


def board_q_foot(bm):
    board(bm, 0.76, False)


def board_t_head(bm):
    board(bm, 0.495, True)


def board_t_foot(bm):
    board(bm, 0.495, False)


def rails(bm, m):
    for sx in (-1, 1):
        box(bm, sx * (m + 0.075), (RAIL_Y0 + RAIL_Y1) / 2, 0, 0.04, RAIL_Y1 - RAIL_Y0, LEN + 0.02, bevel=0.004)


def bedding(bm, m):
    """Mattress under a quilted bedspread that hangs over the sides and foot, with a pillow roll at the head."""
    hw = m + 0.04
    zf, zh = -LEN / 2 - 0.005, LEN / 2
    soft(bm, 0, (MAT_Y0 + MAT_Y1) / 2, (zf + zh) / 2, 2 * hw, MAT_Y1 - MAT_Y0, zh - zf, r=0.035, seg=2)
    # quilted puffs on top, from the foot to the pillow roll
    nx = 4 if m > 0.6 else 3
    nz = 6
    z0, z1 = zf + 0.07, 0.36
    cw = (2 * m - 0.02) / nx
    cd = (z1 - z0) / nz
    for i in range(nx):
        for j in range(nz):
            box(bm, -m + 0.01 + cw * (i + 0.5), MAT_Y1 + 0.0015, z0 + cd * (j + 0.5), cw - 0.012, 0.007, cd - 0.012,
                bevel=0.003, seg=1)
    # roll that tucks the spread under the pillows
    tube_x(bm, -m + 0.01, m - 0.01, MAT_Y1 + 0.03, 0.47, 0.038, seg=8)


def pillow(bm):
    soft(bm, -0.37, MAT_Y1 + 0.07, 0.80, 0.68, 0.13, 0.46, r=0.05, seg=2, lean=0.06)


F.piece("bed_head_queen", "wood", board_q_head, smooth=50)
F.piece("bed_foot_queen", "wood", board_q_foot, smooth=50)
F.piece("bed_rails_queen", "wood", lambda bm: rails(bm, 0.76))
F.piece("bed_bedding_queen", "fabric", lambda bm: bedding(bm, 0.76), smooth=50)
F.piece("bed_head_twin", "wood", board_t_head, smooth=50)
F.piece("bed_foot_twin", "wood", board_t_foot, smooth=50)
F.piece("bed_rails_twin", "wood", lambda bm: rails(bm, 0.495))
F.piece("bed_bedding_twin", "fabric", lambda bm: bedding(bm, 0.495), smooth=50)
F.piece("bed_pillow", "linen", pillow, smooth=50)  # shared by every bed: queen uses it twice, twin once

BED_LOOKS = [
    ("Floral rose", {"fabric": "#C99A9A", "wood": "#C98E4B", "linen": "#EFE8D8"}),
    ("Hunter green", {"fabric": "#2F5A40", "wood": "#C98E4B", "linen": "#EFE8D8"}),
    ("Mauve", {"fabric": "#B79AA0", "wood": "#C98E4B", "linen": "#EFE8D8"}),
]

def pil_at(x):
    return ("bed_pillow", (x, None, None))


# dresser -----------------------------------------------------------------------------------

DW, DH, DD = 1.50, 0.85, 0.50
FRONT_Z = -0.235  # face of the carcass; drawer fronts stand 0.018 proud
COLS = 2
ROW_H = (0.19, 0.225, 0.25)  # top, middle, bottom
GAP = 0.012
Y_BOT = 0.085


def drawer_grid():
    """(cx, cy, w, h) of every drawer front, top row first."""
    inner = DW - 0.06
    w = (inner - GAP * (COLS - 1)) / COLS
    y = Y_BOT + sum(ROW_H) + GAP * 2
    out = []
    for h in ROW_H:
        y -= h
        for c in range(COLS):
            cx = -inner / 2 + w / 2 + c * (w + GAP)
            out.append((cx, y + h / 2, w, h))
        y -= GAP
    return out


def dresser_case(bm):
    box(bm, 0, DH - 0.018, 0.005, DW + 0.03, 0.036, DD + 0.01, bevel=0.007, seg=2)  # top with overhang
    box(bm, 0, (Y_BOT + DH - 0.036) / 2 + 0.0, 0.01, DW - 0.02, DH - 0.036 - Y_BOT + 0.01, 0.46, bevel=0.003)
    box(bm, 0, Y_BOT / 2, 0.0, DW - 0.07, Y_BOT, DD - 0.06, bevel=0.004)  # plinth, recessed
    for sx in (-1, 1):  # bracket feet at the corners
        box(bm, sx * (DW / 2 - 0.05), 0.04, -DD / 2 + 0.07, 0.10, 0.08, 0.10, bevel=0.005)


def dresser_drawers(bm):
    for cx, cy, w, h in drawer_grid():
        box(bm, cx, cy, FRONT_Z - 0.006, w, h, 0.025, bevel=0.004)
        K.frustum(bm, cx, cy, FRONT_Z - 0.0185, FRONT_Z - 0.0185 - 0.007, w - 0.05, h - 0.05, 0.016)


def pull_at(bm, cx, cy, z):
    """Brass bail: two round backplates and a bar. z is the drawer front face (-z side)."""
    for sx in (-1, 1):
        cyl(bm, cx + sx * 0.045, cy, z - 0.002, 0.016, 0.004, seg=8, axis="depth")
        box(bm, cx + sx * 0.045, cy, z - 0.012, 0.008, 0.008, 0.016, bevel=0)
    box(bm, cx, cy - 0.004, z - 0.022, 0.112, 0.012, 0.012, bevel=0.0025, seg=1)


def dresser_pulls(bm):
    for cx, cy, w, h in drawer_grid():
        pull_at(bm, cx, cy, FRONT_Z - 0.0185 - 0.007)


# nightstand ---------------------------------------------------------------------------------

NW, NH, ND = 0.52, 0.62, 0.42
NF = -0.17  # carcass front


def night_case(bm):
    box(bm, 0, NH - 0.017, 0.0, NW, 0.034, ND, bevel=0.006, seg=2)  # top
    for sx in (-1, 1):
        box(bm, sx * (NW / 2 - 0.03), (NH - 0.034) / 2, 0.02, 0.022, NH - 0.034, ND - 0.06, bevel=0.003)  # sides
    box(bm, 0, 0.30, 0.18, NW - 0.06, 0.52, 0.02, bevel=0.002)  # back
    box(bm, 0, 0.115, 0.0, NW - 0.06, 0.02, ND - 0.07, bevel=0.002)  # lower shelf
    box(bm, 0, 0.405, 0.0, NW - 0.06, 0.02, ND - 0.07, bevel=0.002)  # shelf under the drawer
    for sx in (-1, 1):
        box(bm, sx * (NW / 2 - 0.03), 0.045, -0.08, 0.05, 0.09, 0.06, bevel=0.004)  # front feet
        box(bm, sx * (NW / 2 - 0.03), 0.045, 0.11, 0.05, 0.09, 0.06, bevel=0.004)  # back feet
    box(bm, 0, 0.58, -0.17, NW - 0.05, 0.03, 0.03, bevel=0.003)  # top front rail
    box(bm, 0, 0.14, -0.17, NW - 0.05, 0.03, 0.03, bevel=0.003)  # lower front rail


def night_drawer(bm):
    cy, h = 0.485, 0.145
    w = NW - 0.07
    box(bm, 0, cy, NF - 0.004, w, h, 0.024, bevel=0.004)
    K.frustum(bm, 0, cy, NF - 0.016, NF - 0.016 - 0.007, w - 0.05, h - 0.045, 0.016)


def night_pull(bm):
    pull_at(bm, 0, 0.485, NF - 0.023)


F.piece("dresser_case", "wood", dresser_case)
F.piece("dresser_drawers", "wood", dresser_drawers)
F.piece("dresser_pulls", "metal", dresser_pulls, smooth=50)
F.piece("night_case", "wood", night_case)
F.piece("night_drawer", "wood", night_drawer)
F.piece("night_pull", "metal", night_pull, smooth=50)

OAK = {"wood": "#C98E4B", "metal": "#C9A13A"}
WHITE_ASH = {"wood": "#EDE6D6", "metal": "#C9A13A"}  # whitewashed repaint look for the swatch list
DARK = {"wood": "#6B4528", "metal": "#C9A13A"}

F.item("bed_queen_oak", "bedroom", ["bed_head_queen", "bed_foot_queen", "bed_rails_queen", "bed_bedding_queen",
                                    "bed_pillow", pil_at(0.37)], BED_LOOKS, expect=(1.754, 1.317, 2.204), dated=True,
       note="queen, head at +z, mattress top 0.60 m")
F.item("bed_twin_oak", "bedroom", ["bed_head_twin", "bed_foot_twin", "bed_rails_twin", "bed_bedding_twin",
                                   pil_at(0.0)], BED_LOOKS, expect=(1.224, 1.317, 2.204), dated=True,
       note="twin XL length, same rails length and pillow as the queen")
F.item("dresser_6_oak", "bedroom", ["dresser_case", "dresser_drawers", "dresser_pulls"],
       [("Honey oak", OAK), ("Whitewash", WHITE_ASH), ("Walnut", DARK)], expect=(1.53, 0.85, 0.548), dated=True,
       note="two columns of three drawers; front at -z")
F.item("nightstand_oak", "bedroom", ["night_case", "night_drawer", "night_pull"],
       [("Honey oak", OAK), ("Whitewash", WHITE_ASH), ("Walnut", DARK)], expect=(0.52, 0.62, 0.431), dated=True,
       note="one drawer over an open shelf; front at -z")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
