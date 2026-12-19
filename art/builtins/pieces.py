"""Builtins piece kit (furniture batch 4): built-in bookcase wall and fireplace surround with mantel.

Run: bash scripts/blender.sh --background --python art/builtins/pieces.py -- art/out
Family "builtins" (art/common/kit.py writes the FBX files and items.json). Backs at +z (wall side), fronts at -z,
origin at the base centre. Bookcase 1.8 x 2.35 x 0.4: body in paint (base cabinet, shaker doors, shelves, dividers,
crown), pulls in metal, books in fabric (accent). Fireplace 1.5 x 1.25 x 0.4: surround, hearth and mantel in
stone (recolourable to paint colours), dark firebox in knob, logs in wood, flames in glow (local slot).
Round parts use the kit smooth option. Generic shapes, no real designs.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402
from common.kit import tube_x, tube_z  # noqa: E402,F401

KIT.HEX.update({"stone": "#B9B6AE", "glow": "#FF9A2E", "knob": "#1E1B1A"})
KIT.SURF.update({"stone": (0.0, 0.8), "glow": (0.0, 0.5), "knob": (0.0, 0.7)})

F = KIT.Family("builtins")

# bookcase wall ---------------------------------------------------------------------------------
W, D, H = 1.8, 0.4, 2.35
ZB, ZF = 0.2, -0.2                 # back and front of the 0.4 deep footprint
CZF = -0.17                        # base case front (doors sit in front of it)
DZ = -0.18                         # door centre (20 mm thick, 0.19 front face)
PLINTH, BASE_TOP, CT = 0.08, 0.90, 0.03
UY0 = BASE_TOP + CT                # upper case floor
UY1 = 2.27                         # under the crown
UZF = -0.10                        # upper case front (0.3 deep, back flush)
T = 0.025                          # side/shelf board
DIV_X = (-0.29, 0.29)
SHELF_Y = (1.28, 1.62, 1.95)       # shelf centres
DOORW = (W - 0.03) / 4


def bookcase_body(bm):
    box(bm, 0, PLINTH / 2, 0.0, W - 0.06, PLINTH, D - 0.06, bevel=0.002)                     # plinth
    zc = (CZF + ZB) / 2
    box(bm, 0, (PLINTH + BASE_TOP) / 2, zc, W - 0.03, BASE_TOP - PLINTH, ZB - CZF, bevel=0.002)  # base case
    box(bm, 0, BASE_TOP + CT / 2, 0.0, W, CT, D, bevel=0.004, seg=2)                         # counter slab
    # four shaker doors: slab with a raised centre panel
    dh = BASE_TOP - PLINTH - 0.015
    dy = PLINTH + 0.0075 + dh / 2
    for k in range(4):
        cx = -(W - 0.03) / 2 + (k + 0.5) * DOORW
        box(bm, cx, dy, DZ, DOORW - 0.004, dh, 0.02, bevel=0.0015)
        box(bm, cx, dy, DZ - 0.0105, DOORW - 0.12, dh - 0.12, 0.004, bevel=0.0008)
    # upper case: sides, top, back, shelves, dividers
    uh = UY1 - UY0
    ud = ZB - UZF
    zu = (ZB + UZF) / 2
    for sx in (-1, 1):
        box(bm, sx * (W / 2 - T / 2 - 0.01), UY0 + uh / 2, zu, T, uh, ud, bevel=0.0015)
    box(bm, 0, UY0 + 0.0125, zu, W - 0.02 - 2 * T, 0.025, ud, bevel=0.0015)                   # lowest board
    box(bm, 0, UY1 - 0.0125, zu, W - 0.02 - 2 * T, 0.025, ud, bevel=0.0015)                   # top board
    box(bm, 0, UY0 + uh / 2, ZB - 0.006, W - 0.02, uh, 0.012, bevel=0.001)                    # back
    for y in SHELF_Y:
        box(bm, 0, y, zu, W - 0.02 - 2 * T, 0.022, ud - 0.01, bevel=0.0012)
    for x in DIV_X:
        box(bm, x, UY0 + uh / 2, zu, 0.02, uh - 0.05, ud - 0.01, bevel=0.0012)
    # face frame strip on the front edge of the sides, and a crown of two steps
    box(bm, 0, UY1 + 0.035, 0.04, W, 0.07, 0.32, bevel=0.003, seg=2)
    box(bm, 0, UY1 + 0.07 + 0.005, 0.045, W - 0.03, 0.01, 0.31, bevel=0.002)
    # cove under the crown on the front
    box(bm, 0, UY1 - 0.008, UZF - 0.008, W - 0.02, 0.03, 0.03, bevel=0.003, seg=2)


def bookcase_pulls(bm):
    # vertical bar pulls near the meeting edges of each door pair, standing off on two posts
    for k in range(4):
        cx = -(W - 0.03) / 2 + (k + 0.5) * DOORW
        side = 1 if k % 2 == 0 else -1           # inner edge of the pair
        x = cx + side * (DOORW / 2 - 0.045)
        y0, y1 = 0.70, 0.84
        cyl(bm, x, (y0 + y1) / 2, DZ - 0.0145, 0.005, y1 - y0, seg=10)
        for y in (y0 + 0.015, y1 - 0.015):
            tube_z(bm, DZ - 0.0145, DZ - 0.0105, x, y, 0.004, seg=8)


BOOK_COLS = [(0.60, 0.44, 0.40), (0.50, 0.32, 0.30), (0.62, 0.28, 0.30), (0.30, 0.38, 0.45),
             (0.55, 0.45, 0.28), (0.35, 0.28, 0.35), (0.65, 0.50, 0.36)]


def bookcase_books(bm):
    # three bays x three shelf levels get partial rows of books, plain boxes with a bit of height and lean variety
    bays = [(-W / 2 + 0.035, DIV_X[0] - 0.01), (DIV_X[0] + 0.01, DIV_X[1] - 0.01), (DIV_X[1] + 0.01, W / 2 - 0.035)]
    levels = [UY0 + 0.025, SHELF_Y[0] + 0.011, SHELF_Y[1] + 0.011, SHELF_Y[2] + 0.011]
    zc = ZB - 0.012 - 0.095
    seed = 3
    plan = {(0, 0): "l", (2, 0): "r", (0, 1): "r", (1, 1): "l", (1, 2): "l", (2, 2): "r", (0, 3): "l", (2, 3): "l"}
    for (b, lv), side in plan.items():
        x0, x1 = bays[b]
        y = levels[lv]
        x = x0 + 0.01 if side == "l" else x1 - 0.01
        n = 7 if lv else 6
        for i in range(n):
            seed = (seed * 37 + 11) % 97
            w = 0.026 + (seed % 5) * 0.006
            h = 0.19 + (seed % 7) * 0.02
            d = 0.15 + (seed % 3) * 0.015
            if side == "r":
                x -= w / 2
            else:
                x += w / 2
            if x0 + 0.01 > x or x > x1 - 0.01:
                break
            box(bm, x, y + h / 2, zc - (0.19 - d) / 2 + 0.0, w, h, d, bevel=0)
            x += (w / 2 + 0.004) * (-1 if side == "r" else 1)


F.piece("bi_bookcase_body", "paint", bookcase_body)
F.piece("bi_bookcase_pulls", "metal", bookcase_pulls, smooth=40)
F.piece("bi_bookcase_books", "fabric", bookcase_books)

# fireplace surround ----------------------------------------------------------------------------
FW, FH, FD = 1.5, 1.25, 0.4
HEARTH = 0.05
LEG_W = 0.28
OPEN_W = FW - 2 * LEG_W            # 0.94
OPEN_TOP = 0.78
SUR_Y1 = 1.09
SZF = -0.10                        # surround front (0.3 deep, back flush)


def fire_surround(bm):
    box(bm, 0, HEARTH / 2, 0.0, FW, HEARTH, FD, bevel=0.003, seg=2)                         # hearth slab
    zs = (SZF + ZB) / 2
    sd = ZB - SZF
    for sx in (-1, 1):
        box(bm, sx * (OPEN_W / 2 + LEG_W / 2), (HEARTH + SUR_Y1) / 2, zs, LEG_W, SUR_Y1 - HEARTH, sd, bevel=0.003)
        # raised inset panel on each leg
        box(bm, sx * (OPEN_W / 2 + LEG_W / 2), (HEARTH + SUR_Y1) / 2 - 0.02, SZF - 0.003, LEG_W - 0.10,
            SUR_Y1 - HEARTH - 0.22, 0.008, bevel=0.002)
    box(bm, 0, (OPEN_TOP + SUR_Y1) / 2, zs, OPEN_W + 0.02, SUR_Y1 - OPEN_TOP, sd, bevel=0.003)  # lintel
    box(bm, 0, (OPEN_TOP + SUR_Y1) / 2, SZF - 0.003, OPEN_W - 0.20, SUR_Y1 - OPEN_TOP - 0.07, 0.008, bevel=0.002)
    # trim frame around the opening
    t = 0.025
    for sx in (-1, 1):
        box(bm, sx * (OPEN_W / 2 - t / 2 + 0.0), (HEARTH + OPEN_TOP) / 2, SZF - 0.006, t, OPEN_TOP - HEARTH, 0.012,
            bevel=0.002)
    box(bm, 0, OPEN_TOP - t / 2, SZF - 0.006, OPEN_W, t, 0.012, bevel=0.002)
    # mantel: moulding step then a shelf slab
    box(bm, 0, SUR_Y1 + 0.03, 0.02, FW - 0.1, 0.06, 0.36, bevel=0.004, seg=2)
    box(bm, 0, SUR_Y1 + 0.06 + 0.05, 0.0, FW, 0.10, FD, bevel=0.004, seg=2)


F_IN = OPEN_W / 2 - 0.025          # inner half width after the trim


def fire_firebox(bm):
    iw = OPEN_W
    box(bm, 0, HEARTH + (OPEN_TOP - HEARTH) / 2, ZB - 0.012, iw + 0.02, OPEN_TOP - HEARTH + 0.01, 0.024, bevel=0.002)  # back
    box(bm, 0, HEARTH + 0.01, (SZF + ZB) / 2, iw, 0.02, ZB - SZF - 0.01, bevel=0.002)                              # floor
    for sx in (-1, 1):
        box(bm, sx * (iw / 2 - 0.004), HEARTH + (OPEN_TOP - HEARTH) / 2, (SZF + ZB) / 2 + 0.01, 0.014,
            OPEN_TOP - HEARTH - 0.01, ZB - SZF - 0.02, bevel=0.001)
    box(bm, 0, OPEN_TOP - 0.006, (SZF + ZB) / 2 + 0.01, iw, 0.014, ZB - SZF - 0.02, bevel=0.001)


LOG_Y = HEARTH + 0.02 + 0.045


def fire_logs(bm):
    tube_x(bm, -0.26, 0.26, LOG_Y, 0.04, 0.045, seg=14)
    tube_x(bm, -0.24, 0.30, LOG_Y, 0.13, 0.045, seg=14)
    tube_x(bm, -0.20, 0.20, LOG_Y + 0.075, 0.085, 0.042, seg=14)
    # end grain discs read as lighter ring through the smooth normals; nothing extra needed


def fire_flame(bm):
    def blob(cx, cz, r, h, lean):
        pts = []
        y0 = LOG_Y + 0.07
        for k in range(8):
            a = 2 * math.pi * k / 8
            pts.append((cx + r * math.cos(a) * 0.7, y0, cz + r * math.sin(a) * 0.7))
            pts.append((cx + r * math.cos(a) * 0.9 + lean * 0.3, y0 + h * 0.35, cz + r * math.sin(a) * 0.9))
        for k in range(6):
            a = 2 * math.pi * k / 6
            pts.append((cx + r * 0.45 * math.cos(a) + lean * 0.7, y0 + h * 0.7, cz + r * 0.45 * math.sin(a)))
        pts.append((cx + lean, y0 + h, cz))
        hull(bm, pts)
    blob(0.0, 0.085, 0.075, 0.30, 0.0)
    blob(-0.15, 0.085, 0.055, 0.20, -0.03)
    blob(0.16, 0.085, 0.055, 0.22, 0.03)


F.piece("bi_fire_surround", "stone", fire_surround)
F.piece("bi_fire_firebox", "knob", fire_firebox)
F.piece("bi_fire_logs", "wood", fire_logs, smooth=40)
F.piece("bi_fire_flame", "glow", fire_flame, smooth=50)

# items -----------------------------------------------------------------------------------------
WHITE, NAVY, WALNUT, GREY, BRICK = "#EEEBE4", "#2F3F5C", "#6B4A33", "#8F9296", "#9A4A3C"
BRASS, BLACK, CHROME = "#B08D3A", "#1F1F20", "#C4C8CC"
BOOKS = "#B8574A"

F.item("bookcase_wall", "living", ["bi_bookcase_body", "bi_bookcase_pulls", "bi_bookcase_books"],
       [("White", {"paint": WHITE, "metal": BRASS, "fabric": "#B8574A"}),
        ("Navy", {"paint": NAVY, "metal": BRASS, "fabric": "#C9A45A"}),
        ("Walnut", {"paint": WALNUT, "metal": BRASS, "fabric": "#8FA38A"}),
        ("Stone grey", {"paint": GREY, "metal": CHROME, "fabric": "#D9D2C0"}),
        ("Brick red", {"paint": BRICK, "metal": BLACK, "fabric": "#E3DCCB"})],
       expect=(1.8, 2.35, 0.4), note="floor item, back at +z; base doors, open shelves, crown trim")
F.item("fireplace_mantel", "living", ["bi_fire_surround", "bi_fire_firebox", "bi_fire_logs", "bi_fire_flame"],
       [("White", {"stone": WHITE, "wood": "#5A3F2B", "glow": "#FFB347"}),
        ("Navy", {"stone": NAVY, "wood": "#5A3F2B", "glow": "#FFB347"}),
        ("Walnut", {"stone": WALNUT, "wood": "#4A3524", "glow": "#FFB347"}),
        ("Stone grey", {"stone": GREY, "wood": "#5A3F2B", "glow": "#FF9A2E"}),
        ("Brick red", {"stone": BRICK, "wood": "#5A3F2B", "glow": "#FFB347"})],
       expect=(1.5, 1.25, 0.4), note="floor item, back at +z; glow slot is the flame (emissive)")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
