"""Laundry piece kit (phase 5 task 11): almond top-load washer and almond front-load style dryer.

Run: bash scripts/blender.sh --background --python art/laundry/pieces.py -- art/out
One cabinet piece (laundry_cabinet) is shared by washer and dryer; they differ in the control console,
the dials and the top lid (washer) or the round door and window (dryer). Almond plastic and enamel use the
paint slot, dials the metal slot (almond like the kitchen handles), the dryer window the glass slot.
Front at -z, 0.69 x 0.70 footprint, cabinet 0.92 tall plus a 0.14 console at the back.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("laundry")

W, D, H = 0.686, 0.70, 0.92
CON_H = 0.14


def cabinet(bm):
    box(bm, 0, 0.05 + (H - 0.05) / 2, 0, W, H - 0.05, D, bevel=0.012, seg=2)
    box(bm, 0, 0.025, 0.01, W - 0.05, 0.05, D - 0.04, bevel=0.004)  # recessed plinth


def console(bm, ctr_h=CON_H):
    """Back panel with a sloped face, sitting on the cabinet top at the back."""
    zb = D / 2
    zf_lo, zf_hi = zb - 0.10, zb - 0.04
    pts = []
    for x in (-W / 2, W / 2):
        pts += [(x, H, zb), (x, H, zf_lo), (x, H + ctr_h, zb), (x, H + ctr_h, zf_hi)]
    hull(bm, pts)


def lid(bm):
    box(bm, 0, H + 0.014, -0.07, W - 0.09, 0.028, 0.50, bevel=0.01, seg=2)
    box(bm, 0, H + 0.025, -0.28, 0.20, 0.010, 0.04, bevel=0.003)  # finger lip


def dial(bm, cx, cy, cz, r, tilt_z):
    """Short round knob on the sloped console face (axis along the face normal)."""
    cyl(bm, cx, cy, cz, r, 0.03, seg=12, axis="depth")


def washer_dials(bm):
    zface = D / 2 - 0.08  # middle of the slope
    for x, r in ((-0.20, 0.03), (0.0, 0.03), (0.20, 0.03)):
        cyl(bm, x, H + 0.075, zface - 0.015, r, 0.03, seg=12, axis="depth")
    for x in (-0.28, 0.28):
        box(bm, x, H + 0.075, zface - 0.015, 0.03, 0.03, 0.026, bevel=0.003)


def washer_console(bm):
    console(bm)


def dryer_console(bm):
    console(bm)
    # wide raised strip for the timer and two buttons (same paint slot, part of the same mesh)
    box(bm, 0, H + 0.10, D / 2 - 0.058, W - 0.1, 0.075, 0.018, bevel=0.005)


def dryer_dials(bm):
    zface = D / 2 - 0.08
    cyl(bm, 0.0, H + 0.075, zface - 0.022, 0.042, 0.03, seg=14, axis="depth")  # timer
    for x in (-0.22, 0.22):
        box(bm, x, H + 0.075, zface - 0.02, 0.07, 0.03, 0.025, bevel=0.004)


DOOR_Y = 0.47


def dryer_door(bm):
    cyl(bm, 0, DOOR_Y, -D / 2 - 0.012, 0.27, 0.05, seg=24, axis="depth")
    cyl(bm, 0, DOOR_Y, -D / 2 - 0.04, 0.215, 0.012, seg=24, axis="depth")  # raised rim of the window


def dryer_window(bm):
    cyl(bm, 0, DOOR_Y, -D / 2 - 0.048, 0.185, 0.012, seg=24, axis="depth")


F.piece("laundry_cabinet", "paint", cabinet)
F.piece("washer_lid", "paint", lid)
F.piece("washer_console", "paint", washer_console)
F.piece("washer_dials", "metal", washer_dials, smooth=50)
F.piece("dryer_console", "paint", dryer_console)
F.piece("dryer_dials", "metal", dryer_dials, smooth=50)
F.piece("dryer_door", "paint", dryer_door, smooth=50)
F.piece("dryer_window", "glass", dryer_window, smooth=50)

ALMOND = {"paint": "#E8DEC8", "metal": "#D9CFB8", "glass": "#2A2F33"}
WHITE = {"paint": "#EFEEEA", "metal": "#D8D8D4", "glass": "#2A2F33"}
BISQUE = {"paint": "#D8C7A5", "metal": "#C4B491", "glass": "#2A2F33"}
LOOKS = [("Almond", ALMOND), ("White", WHITE), ("Bisque", BISQUE)]

F.item("washer_almond", "laundry", ["laundry_cabinet", "washer_console", "washer_lid", "washer_dials"], LOOKS,
       expect=(0.686, 1.06, 0.70), dated=True, note="top loader; cabinet shared with the dryer")
F.item("dryer_almond", "laundry", ["laundry_cabinet", "dryer_console", "dryer_door", "dryer_window",
                                   "dryer_dials"], LOOKS, expect=(0.686, 1.06, 0.76), dated=True,
       note="round door stands 0.06 proud of the cabinet front")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
