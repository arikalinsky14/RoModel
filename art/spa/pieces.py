"""Spa piece kit (furniture batch 1, task 4): freestanding tub with floor filler, walk-in shower.

Run: bash scripts/blender.sh --background --python art/spa/pieces.py -- art/out
Family "spa" (art/common/kit.py writes the FBX files and items.json). Modern spa look: white porcelain,
matte black or brass fixtures. Slots: porcelain (tub), stone (shower tray), glass (shower panel), metal
(filler, frame, riser, rain head). The tub long axis is x; the shower has its back at +z against a wall
and its open side at -z. Slots porcelain and stone are not in the kit defaults, so they are added here.
"""
import math
import os
import sys

import bpy  # noqa: F401
import bmesh

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

KIT.HEX.update({"porcelain": "#F4F2EC", "stone": "#B9B2A6"})
KIT.SURF.update({"porcelain": (0.0, 0.25), "stone": (0.0, 0.7), "glass": (0.0, 0.05)})

F = KIT.Family("spa")

BRASS = "#C9A13A"
BLACK = "#1F1F21"
CHROME = "#C4C8CC"


# tub ------------------------------------------------------------------------------------

# (half length a, half width b, y) rings from the outer base up over a rolled rim and down into the basin
TUB_PROFILE = [
    (0.72, 0.32, 0.00), (0.72, 0.32, 0.07),            # plinth
    (0.80, 0.36, 0.085), (0.835, 0.388, 0.20),        # shell flares out
    (0.85, 0.40, 0.45), (0.848, 0.398, 0.54),
    (0.836, 0.386, 0.585), (0.81, 0.36, 0.60),         # rolled rim, outer side
    (0.775, 0.325, 0.60), (0.755, 0.305, 0.585),       # rim top, inner lip
    (0.74, 0.29, 0.53), (0.68, 0.25, 0.36),            # basin wall
    (0.58, 0.19, 0.22), (0.44, 0.12, 0.17),
    (0.0, 0.0, 0.16),                                  # basin floor centre
]
TUB_SEG = 40


def tub_body(bm):
    first = bm.verts.new(to_bl(0, 0, 0))  # centre of the underside
    rows = []
    for a, b, y in TUB_PROFILE:
        if a < 1e-6:
            rows.append([bm.verts.new(to_bl(0, y, 0))])
            continue
        rows.append([bm.verts.new(to_bl(a * math.cos(2 * math.pi * i / TUB_SEG),
                                        y, b * math.sin(2 * math.pi * i / TUB_SEG)))
                     for i in range(TUB_SEG)])
    for i in range(TUB_SEG):
        j = (i + 1) % TUB_SEG
        bm.faces.new((first, rows[0][j], rows[0][i]))
    for r0, r1 in zip(rows, rows[1:]):
        for i in range(TUB_SEG):
            j = (i + 1) % TUB_SEG
            if len(r1) == 1:
                bm.faces.new((r0[i], r0[j], r1[0]))
            else:
                bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


FX = 0.97  # filler stand x, just past the foot end of the tub


def tub_filler(bm):
    cyl(bm, FX, 0.01, 0, 0.055, 0.02, seg=14)          # floor flange
    cyl(bm, FX, 0.40, 0, 0.018, 0.78, seg=10)          # standpipe
    ball(bm, FX, 0.79, 0, 0.026, u=10, v_=6)           # elbow
    tube_x(bm, FX - 0.24, FX, 0.79, 0, 0.015, seg=10)  # spout arm reaching over the rim
    cyl(bm, FX - 0.24, 0.755, 0, 0.016, 0.07, seg=10)  # downturned outlet
    for sz in (-1, 1):                                 # two lever handles
        cyl(bm, FX, 0.58, sz * 0.035, 0.007, 0.07, seg=8, axis="depth")
        ball(bm, FX, 0.58, sz * 0.07, 0.014, u=8, v_=5)


# shower ---------------------------------------------------------------------------------

TW, TD, TH = 1.2, 0.9, 0.06  # tray size
GX0, GX1 = -0.60, 0.20  # glass panel x range (about two thirds of the width), open gap on the +x side
GZ = -TD / 2 + 0.03  # glass panel plane, just inside the -z edge
GH = 1.94  # glass height above the tray top
RX = 0.0  # riser x
RZ = TD / 2 - 0.035  # riser z (wall side)


def shower_tray(bm):
    box(bm, 0, 0.015, 0, TW, 0.03, TD, bevel=0.004)  # base slab
    # raised lip round a lower floor so the tray reads as a tray
    lip = 0.05
    box(bm, 0, 0.045, -TD / 2 + lip / 2, TW, 0.03, lip, bevel=0.004)
    box(bm, 0, 0.045, TD / 2 - lip / 2, TW, 0.03, lip, bevel=0.004)
    for sx in (-1, 1):
        box(bm, sx * (TW / 2 - lip / 2), 0.045, 0, lip, 0.03, TD - 2 * lip, bevel=0.004)


def shower_glass(bm):
    box(bm, (GX0 + GX1) / 2, TH + GH / 2, GZ, GX1 - GX0 - 0.03, GH, 0.010, bevel=0.002)


def shower_frame(bm):
    t = 0.018  # thin black or brass frame section
    cx = (GX0 + GX1) / 2
    box(bm, cx, TH + GH - 0.01, GZ, GX1 - GX0, 0.02, t, bevel=0.002)  # top rail
    for x in (GX0 + t / 2, GX1 - t / 2):
        box(bm, x, TH + GH / 2, GZ, t, GH, t, bevel=0.002)  # edge posts
    box(bm, cx, TH + 0.01, GZ, GX1 - GX0, 0.02, t, bevel=0.002)  # bottom channel
    # stabiliser bar from the free top corner back to the wall
    tube_z(bm, GZ, TD / 2, GX1 - t / 2, TH + GH - 0.04, 0.009, seg=8)
    box(bm, GX1 - t / 2, TH + GH - 0.04, TD / 2 - 0.01, 0.05, 0.05, 0.02, bevel=0.003)  # wall plate
    # wall riser, arm and rain head
    cyl(bm, RX, 1.12 + TH / 2, RZ, 0.014, 2.12 - TH, seg=10)
    tube_z(bm, RZ - 0.30, RZ, RX, 2.13, 0.012, seg=8)
    ball(bm, RX, 2.13, RZ, 0.022, u=8, v_=5)
    cyl(bm, RX, 2.115, RZ - 0.32, 0.15, 0.02, seg=24)  # round rain head
    cyl(bm, RX, 2.095, RZ - 0.32, 0.13, 0.015, seg=24)  # lower face plate
    cyl(bm, RX, 1.1, RZ - 0.03, 0.035, 0.03, seg=14, axis="depth")  # valve plate
    cyl(bm, RX, 1.1, RZ - 0.065, 0.012, 0.045, seg=8, axis="depth")  # lever stub
    ball(bm, RX, 1.1, RZ - 0.09, 0.016, u=8, v_=5)


F.piece("spa_tub_body", "porcelain", tub_body, smooth=65)
F.piece("spa_tub_filler", "metal", tub_filler, smooth=50)
F.piece("spa_shower_tray", "stone", shower_tray)
F.piece("spa_shower_glass", "glass", shower_glass)
F.piece("spa_shower_frame", "metal", shower_frame)

TUB_LOOKS = [
    ("White and brass", {"porcelain": "#F4F2EC", "metal": BRASS}),
    ("White and matte black", {"porcelain": "#F4F2EC", "metal": BLACK}),
    ("Matte black and brass", {"porcelain": "#2B2B2E", "metal": BRASS}),
]
SHOWER_LOOKS = [
    ("Warm stone and matte black", {"stone": "#B9B2A6", "glass": "#BFD6DD", "metal": BLACK}),
    ("White and brass", {"stone": "#EDEAE2", "glass": "#BFD6DD", "metal": BRASS}),
    ("Charcoal and chrome", {"stone": "#3D3D40", "glass": "#BFD6DD", "metal": CHROME}),
]

F.item("spa_tub", "bath", ["spa_tub_body", "spa_tub_filler"], TUB_LOOKS,
       note="oval freestanding tub 1.7 x 0.8 x 0.6 on a plinth; long axis x; filler at the +x end over the rim")
F.item("spa_shower", "bath", ["spa_shower_tray", "spa_shower_glass", "spa_shower_frame"], SHOWER_LOOKS,
       expect=(1.2, 2.18, 0.9),
       note="walk-in; back (wall) at +z, open side -z; glass panel on the -x two thirds of the -z edge")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
