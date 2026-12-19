"""Closet piece kit (phase 5 task 11): white vinyl-coated wire shelf with a hanging rod.

Run: bash scripts/blender.sh --background --python art/closet/pieces.py -- art/out
Two pieces, a wire shelf with end brackets (paint slot, white) and a round rod (steel slot). Wall item:
the back of the shelf is at +z (the wall), the item origin is the centre of the shelf in x and z, y 0 is
the bottom of the rod. Wires are square 8 mm bars (12 triangles each), so the shelf stays cheap.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("closet")

SW, SD = 1.20, 0.305  # shelf width and depth
ROD_R = 0.0125
ROD_Y = 0.0125  # rod centre, so its bottom is y 0
DROP = 0.215  # shelf deck height above the rod centre
DECK = ROD_Y + DROP
WIRE = 0.008


def wire_shelf(bm):
    n_long = 8  # wires running along x, across the depth
    for i in range(n_long):
        z = -SD / 2 + WIRE / 2 + i * (SD - WIRE) / (n_long - 1)
        box(bm, 0, DECK + 0.006, z, SW, WIRE, WIRE, bevel=0)
    n_cross = 11  # supports under the deck, running front to back
    for i in range(n_cross):
        x = -SW / 2 + 0.01 + i * (SW - 0.02) / (n_cross - 1)
        box(bm, x, DECK - 0.002, 0, WIRE, WIRE, SD, bevel=0)
    box(bm, 0, DECK + 0.016, SD / 2 - 0.02, SW, 0.012, 0.012, bevel=0)  # back lip
    box(bm, 0, DECK + 0.016, -SD / 2 + 0.006, SW, 0.012, 0.012, bevel=0)  # front lip
    for sx in (-1, 1):  # end brackets that carry the rod
        box(bm, sx * (SW / 2 - 0.008), (DECK + 0.01) / 2, 0.0, 0.012, DECK + 0.01, 0.05, bevel=0.003)
    box(bm, 0, DECK - 0.004, SD / 2 - 0.012, SW - 0.03, 0.02, 0.012, bevel=0)  # wall rail under the lip


def rod(bm):
    tube_x(bm, -SW / 2 + 0.014, SW / 2 - 0.014, ROD_Y, 0.0, ROD_R, seg=12)


F.piece("closet_wire_shelf", "paint", wire_shelf)
F.piece("closet_rod", "steel", rod, smooth=50)

WHITE = {"paint": "#F2F0EA", "steel": "#C9CCCE"}
F.item("closet_shelf_rod", "closet", ["closet_wire_shelf", "closet_rod"], [("White wire", WHITE)],
       expect=(1.2, 0.25, 0.305), mount="wall", dated=True,
       note="back at +z (wall); origin at the rod bottom, centre x; mount so the deck sits about 1.75 m up")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
