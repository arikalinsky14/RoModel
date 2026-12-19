"""Patio piece kit (furniture batch 4, group 3): woven patio armchair, round fire pit table, small side table.

Run: bash scripts/blender.sh --background --python art/patio/pieces.py -- art/out
Family "patio" (see art/common/kit.py). Fronts face -z. Armchair: woven-look frame in the wood slot
(posts, slatted arm panels and back), seat and back cushion in fabric. Fire pit: stone drum in paint, metal
flame ring, low flame in the linen slot so it can glow. Side table: all metal. Round parts are smooth shaded.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("patio")

# armchair (0.70 wide, 0.75 deep, 0.80 tall) ---------------------------------------------------
def chair_frame(bm):
    for sx in (-1, 1):
        post(bm, sx * 0.32, -0.34, 0.05, sx * 0.32, -0.34, 0.05, 0.0, 0.50)          # front legs to the arm
        soft(bm, sx * 0.32, 0.40, 0.35, 0.06, 0.80, 0.05, r=0.008, seg=1)              # back posts
        soft(bm, sx * 0.32, 0.525, 0.0, 0.06, 0.05, 0.75, r=0.01, seg=1)               # arm rails
        for y in (0.295, 0.345, 0.395, 0.445):                                         # woven arm slats
            soft(bm, sx * 0.32, y, 0.0, 0.04, 0.03, 0.62, r=0.006, seg=1)
    soft(bm, 0, 0.23, 0.0, 0.58, 0.06, 0.70, r=0.01, seg=1)                            # seat frame
    soft(bm, 0, 0.23, -0.34, 0.60, 0.08, 0.04, r=0.01, seg=1)                          # front rail
    soft(bm, 0, 0.78, 0.35, 0.64, 0.04, 0.05, r=0.01, seg=1)                           # top rail
    for i in range(8):                                                                 # woven back slats
        soft(bm, 0, 0.31 + i * 0.0629, 0.355, 0.58, 0.035, 0.03, r=0.006, seg=1)


def chair_cushions(bm):
    soft(bm, 0, 0.325, -0.065, 0.56, 0.11, 0.55, r=0.04, seg=2)                        # seat, y 0.27 to 0.38
    soft(bm, 0, 0.56, 0.255, 0.56, 0.36, 0.12, r=0.04, seg=2, lean=0.05)               # back cushion


F.piece("pt_chair_frame", "wood", chair_frame)
F.piece("pt_chair_cushions", "fabric", chair_cushions, smooth=50)

# fire pit table (0.90 across, 0.50 tall) -------------------------------------------------------
def pit_body(bm):
    lathe(bm, [(0.0, 0.0), (0.42, 0.0), (0.45, 0.025), (0.45, 0.46), (0.43, 0.50), (0.31, 0.50), (0.29, 0.48),
               (0.29, 0.38), (0.0, 0.38)], seg=40)


def pit_ring(bm):
    lathe(bm, [(0.235, 0.38), (0.265, 0.38), (0.265, 0.47), (0.25, 0.485), (0.235, 0.47), (0.235, 0.38)], seg=32)


def pit_flame(bm):
    lathe(bm, [(0.0, 0.38), (0.20, 0.38), (0.19, 0.41), (0.12, 0.44), (0.0, 0.46)], seg=24)
    for i in range(6):
        a = i * math.pi / 3 + 0.3
        cx, cz = 0.10 * math.cos(a), 0.10 * math.sin(a)
        h = 0.50 if i % 2 else 0.475
        tx, tz = cx * 0.55, cz * 0.55
        pts = [(cx + dx, 0.43, cz + dz) for dx in (-0.045, 0.045) for dz in (-0.045, 0.045)]
        pts.append((tx, h, tz))
        hull(bm, pts)
    hull(bm, [(dx, 0.44, dz) for dx in (-0.06, 0.06) for dz in (-0.06, 0.06)] + [(0.0, 0.50, 0.0)])


F.piece("pt_pit_body", "paint", pit_body, smooth=45)
F.piece("pt_pit_ring", "metal", pit_ring, smooth=45)
F.piece("pt_pit_flame", "linen", pit_flame, smooth=60)

# small side table (0.45 across, 0.50 tall, metal) ----------------------------------------------
def side_table(bm):
    lathe(bm, [(0.0, 0.46), (0.205, 0.46), (0.225, 0.475), (0.225, 0.485), (0.205, 0.50), (0.0, 0.50)], seg=32)
    for k in range(3):
        a = math.radians(90 + k * 120)
        c, s = math.cos(a), math.sin(a)
        pts = []
        for r, y, w in ((0.15, 0.46, 0.018), (0.205, 0.0, 0.018)):
            for dx in (-1, 1):
                for dr in (-1, 1):
                    rr = r + dr * w
                    pts.append((rr * c - dx * w * s, y, rr * s + dx * w * c))
        hull(bm, pts)
    lathe(bm, [(0.17, 0.15), (0.20, 0.15), (0.20, 0.175), (0.17, 0.175), (0.17, 0.15)], seg=32)


F.piece("pt_side_table", "metal", side_table, smooth=45)

LOOKS_A = [
    ("Natural", {"wood": "#B58B57", "fabric": "#D9CDB4"}),
    ("White", {"wood": "#EDEAE2", "fabric": "#1F2E4F"}),
    ("Black", {"wood": "#2A2A2C", "fabric": "#D9CDB4"}),
    ("Grey", {"wood": "#8A8D90", "fabric": "#1F2E4F"}),
]
LOOKS_P = [
    ("Natural", {"paint": "#B9AE9A", "metal": "#7A6A4E", "linen": "#FF8A2A"}),
    ("White", {"paint": "#E4E0D8", "metal": "#D8D6D0", "linen": "#FF8A2A"}),
    ("Black", {"paint": "#3A3A3C", "metal": "#222224", "linen": "#FF8A2A"}),
    ("Grey", {"paint": "#8C8F92", "metal": "#55585B", "linen": "#FF8A2A"}),
]
LOOKS_S = [
    ("Natural", {"metal": "#A68B5B"}),
    ("White", {"metal": "#E6E3DC"}),
    ("Black", {"metal": "#2A2A2C"}),
    ("Grey", {"metal": "#8A8D90"}),
]
F.item("patio_armchair", "outdoor", ["pt_chair_frame", "pt_chair_cushions"], LOOKS_A,
       expect=(0.70, 0.80, 0.75), note="woven-look frame with slatted arms and back, seat and back cushions")
F.item("fire_pit_table", "outdoor", ["pt_pit_body", "pt_pit_ring", "pt_pit_flame"], LOOKS_P,
       expect=(0.90, 0.50, 0.90), kind="glow", note="stone drum, metal ring, flame in linen slot glows")
F.item("patio_side_table", "outdoor", ["pt_side_table"], LOOKS_S,
       expect=(0.45, 0.50, 0.45), note="round metal top, three legs, low ring shelf")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
