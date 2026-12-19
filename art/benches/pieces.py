"""Bench piece kit (furniture batch 2, group 3): dining bench, bed-end bench, entry console, bar cart.
Farmhouse, Japandi and art deco looks (oak, walnut, black, brass, oatmeal, charcoal, navy).

Run: bash scripts/blender.sh --background --python art/benches/pieces.py -- art/out
Builds the pieces of family "benches" (see art/common/kit.py). Fronts at -z. Each item is centred on its
footprint (x and z) with the floor at y 0. Wood slot: tops, frames, legs and trays. Metal slot: feet, rods,
cart frame. Fabric slot: bed bench pad. Glass slot: cart top tray. Knob slot: cart wheels.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("benches")

# dining bench 1.4 wide, 0.35 deep, 0.45 tall ------------------------------------------------------------

DW, DD, DH, DT = 1.40, 0.35, 0.45, 0.045


def dbench_wood(bm):
    box(bm, 0, DH - DT / 2, 0, DW, DT, DD, bevel=0.006, seg=2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 0.60 + sx * 0.02, sz * 0.115 + sz * 0.015, 0.032, sx * 0.60, sz * 0.115, 0.04,
                 0.0, DH - DT + 0.002)


def dbench_metal(bm):
    # low stretcher rod between the leg pairs and brass feet
    for sx in (-1, 1):
        box(bm, sx * 0.60, 0.14, 0, 0.014, 0.014, 0.23, bevel=0.002)
    box(bm, 0, 0.14, 0, 1.20, 0.014, 0.014, bevel=0.002)
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 0.60 + sx * 0.02, sz * 0.115 + sz * 0.015, 0.034, sx * 0.60 + sx * 0.0178,
                 sz * 0.115 + sz * 0.0133, 0.0345, 0.0, 0.03)


F.piece("bch_dining_wood", "wood", dbench_wood)
F.piece("bch_dining_metal", "metal", dbench_metal)

# bed-end bench 1.3 wide, 0.40 deep, 0.48 tall -----------------------------------------------------------

BW, BD, BH = 1.30, 0.40, 0.48
PAD_T = 0.12


def bbench_frame(bm):
    y_rail = BH - PAD_T
    box(bm, 0, y_rail - 0.04, 0, BW - 0.04, 0.08, BD - 0.04, bevel=0.004, seg=2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * (BW / 2 - 0.07) + sx * 0.02, sz * (BD / 2 - 0.06) + sz * 0.02, 0.03,
                 sx * (BW / 2 - 0.07), sz * (BD / 2 - 0.06), 0.05, 0.0, y_rail - 0.04)


def bbench_pad(bm):
    soft(bm, 0, BH - PAD_T / 2, 0, BW, PAD_T, BD, r=0.04, seg=3)


def bbench_caps(bm):
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (BW / 2 - 0.07), sz * (BD / 2 - 0.06)
            w = 0.03 + (0.05 - 0.03) * 0.03 / (BH - PAD_T - 0.04)
            post(bm, x + sx * 0.02, z + sz * 0.02, 0.031, x + sx * 0.02 * (1 - 0.03 / (BH - PAD_T - 0.04)),
                 z + sz * 0.02 * (1 - 0.03 / (BH - PAD_T - 0.04)), w + 0.001, 0.0, 0.03)


F.piece("bch_bed_frame", "wood", bbench_frame)
F.piece("bch_bed_pad", "fabric", bbench_pad)
F.piece("bch_bed_caps", "metal", bbench_caps)

# entry console 1.1 wide, 0.35 deep, 0.8 tall ------------------------------------------------------------

CW, CD, CH, CT = 1.10, 0.35, 0.80, 0.035
SHELF_Y = 0.22


def console_wood(bm):
    box(bm, 0, CH - CT / 2, 0, CW, CT, CD, bevel=0.004, seg=2)
    box(bm, 0, CH - CT - 0.03, 0, CW - 0.10, 0.06, CD - 0.10, bevel=0.002)  # apron
    box(bm, 0, SHELF_Y, 0, CW - 0.10, 0.022, CD - 0.08, bevel=0.003, seg=2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * (CW / 2 - 0.06) + sx * 0.02, sz * (CD / 2 - 0.05) + sz * 0.02, 0.026,
                 sx * (CW / 2 - 0.06), sz * (CD / 2 - 0.05), 0.045, 0.0, CH - CT + 0.002)


def console_metal(bm):
    h = 0.035
    k = h / (CH - CT)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (CW / 2 - 0.06), sz * (CD / 2 - 0.05)
            post(bm, x + sx * 0.02, z + sz * 0.02, 0.027, x + sx * 0.02 * (1 - k), z + sz * 0.02 * (1 - k),
                 0.026 + 0.019 * k + 0.002, 0.0, h)
    # slim brass edge strip along the shelf front
    box(bm, 0, SHELF_Y + 0.0, -(CD - 0.08) / 2 - 0.002, CW - 0.10, 0.026, 0.004, bevel=0.001)


F.piece("bch_console_wood", "wood", console_wood)
F.piece("bch_console_metal", "metal", console_metal)

# bar cart 0.8 wide, 0.45 deep, 0.85 tall ----------------------------------------------------------------

XW, XD, XH = 0.72, 0.40, 0.85
PX, PZ = XW / 2 - 0.012, XD / 2 - 0.012
WR = 0.06  # wheel radius
LOW_Y, TOP_Y = 0.20, 0.72  # tray tops


def cart_frame(bm):
    s = 0.024
    for sx in (-1, 1):
        post(bm, sx * PX, -PZ, s, sx * PX, -PZ, s, 0.0, TOP_Y + 0.07)  # front posts
        post(bm, sx * PX, PZ, s, sx * PX, PZ, s, WR, XH)  # back posts
    # tray supports and rails
    for y, rail in ((LOW_Y, 0.05), (TOP_Y, 0.07)):
        for sx in (-1, 1):
            box(bm, sx * PX, y - 0.02, 0, 0.016, 0.016, 2 * PZ, bevel=0.002)  # side support
            box(bm, sx * PX, y + rail * 0.7, 0, 0.012, 0.012, 2 * PZ, bevel=0.0015)  # side rail
        box(bm, 0, y - 0.02, -PZ, 2 * PX, 0.016, 0.016, bevel=0.002)
        box(bm, 0, y + rail * 0.7, -PZ, 2 * PX, 0.012, 0.012, bevel=0.0015)
        box(bm, 0, y + rail * 0.7, PZ, 2 * PX, 0.012, 0.012, bevel=0.0015)
    box(bm, 0, XH - 0.006, PZ, 2 * PX, 0.016, 0.02, bevel=0.003)  # handle bar
    box(bm, 0, LOW_Y - 0.02, PZ, 2 * PX, 0.016, 0.016, bevel=0.002)
    # axle between the wheels
    tube_x(bm, -PX - 0.01, PX + 0.01, WR, PZ, 0.007, seg=8)


def cart_trays(bm):
    box(bm, 0, LOW_Y - 0.0075, 0, 2 * PX - 0.016, 0.03, 2 * PZ - 0.016, bevel=0.004, seg=2)


def cart_glass(bm):
    box(bm, 0, TOP_Y - 0.006, 0, 2 * PX - 0.016, 0.012, 2 * PZ - 0.016, bevel=0.002)


def cart_wheels(bm):
    for sx in (-1, 1):
        tube_x(bm, sx * (PX + 0.012) - 0.0125, sx * (PX + 0.012) + 0.0125, WR, PZ, WR, seg=14)


F.piece("bch_cart_frame", "metal", cart_frame, smooth=50)
F.piece("bch_cart_tray", "wood", cart_trays)
F.piece("bch_cart_glass", "glass", cart_glass)
F.piece("bch_cart_wheels", "knob", cart_wheels, smooth=50)

# items ----------------------------------------------------------------------------------------------

OAK, WALNUT, BLACK, BRASS = "#D8C3A0", "#6B4A33", "#1F1F20", "#B08D3A"
OATMEAL, CHARCOAL, NAVY = "#D9CDB4", "#3E4247", "#243252"
GLASS = "#8FA3AD"

F.item("bench_dining", "living", ["bch_dining_wood", "bch_dining_metal"],
       [("Oak black", {"wood": OAK, "metal": BLACK}), ("Walnut brass", {"wood": WALNUT, "metal": BRASS}),
        ("Black brass", {"wood": BLACK, "metal": BRASS})],
       expect=(1.4, 0.45, 0.35), note="front -z; slab seat, stretcher rod between end legs")
F.item("bench_bed_end", "bedroom", ["bch_bed_frame", "bch_bed_pad", "bch_bed_caps"],
       [("Oatmeal oak", {"wood": OAK, "fabric": OATMEAL, "metal": BRASS}),
        ("Charcoal walnut", {"wood": WALNUT, "fabric": CHARCOAL, "metal": BRASS}),
        ("Navy black", {"wood": BLACK, "fabric": NAVY, "metal": BRASS})],
       expect=(1.3, 0.48, 0.4), note="padded top in fabric on wood legs")
F.item("console_entry", "living", ["bch_console_wood", "bch_console_metal"],
       [("Walnut brass", {"wood": WALNUT, "metal": BRASS}), ("Oak black", {"wood": OAK, "metal": BLACK}),
        ("Black brass", {"wood": BLACK, "metal": BRASS})],
       expect=(1.1, 0.8, 0.35), note="hostsDecor on the top; lower shelf at y 0.21")
F.item("bar_cart", "kitchen", ["bch_cart_frame", "bch_cart_tray", "bch_cart_glass", "bch_cart_wheels"],
       [("Brass walnut", {"metal": BRASS, "wood": WALNUT, "glass": GLASS, "knob": BLACK}),
        ("Black oak", {"metal": BLACK, "wood": OAK, "glass": GLASS, "knob": BLACK}),
        ("Brass black", {"metal": BRASS, "wood": BLACK, "glass": GLASS, "knob": BLACK})],
       expect=(0.745, 0.852, 0.448), note="two tiers, wheels at +z back, handle at +z")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
