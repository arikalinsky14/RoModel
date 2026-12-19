"""Lounge piece kit (furniture batch 2, group 1): barrel chair and daybed, mid-century and boho.

Run: bash scripts/blender.sh --background --python art/lounge/pieces.py -- art/out
Family "lounge" (see art/common/kit.py). Fronts face -z. Barrel chair: wrap-around fabric shell open at the
front, separate seat cushion, four splayed wood legs. Daybed: wood frame (legs, rail, back along +z, two arms),
fabric mattress, linen bolsters and a back pillow. Parts are drawn in the item frame, so the kit keeps the
natural offsets and each item footprint is centred on the origin.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402
import bmesh  # noqa: E402

F = KIT.Family("lounge")

# barrel chair ------------------------------------------------------------------------------
H_ANG = 2.25  # half angle of the shell, radians from the back (+z); the opening faces -z
Y0 = 0.17


def shell(bm):
    base = [(0.27, Y0), (0.355, Y0), (0.375, 0.38), (0.37, 0.65), (0.345, 0.75), (0.30, 0.75), (0.275, 0.62),
            (0.265, 0.30)]
    stations = []
    steps = 22
    for g, s in ((-0.07, 0.55), (-0.03, 0.88)):
        stations.append((-H_ANG + g, s))
    for i in range(steps + 1):
        stations.append((-H_ANG + 2 * H_ANG * i / steps, 1.0))
    for g, s in ((0.03, 0.88), (0.07, 0.55)):
        stations.append((H_ANG + g, s))
    rings = []
    cr, cy = 0.32, 0.45
    for th, s in stations:
        ytop = 0.56 + 0.19 * (0.5 + 0.5 * math.cos(min(abs(th), H_ANG) * math.pi / H_ANG))
        k = (ytop - Y0) / (0.75 - Y0)
        ring = []
        for r, y in base:
            yy = Y0 + (y - Y0) * k
            rr, y2 = cr + (r - cr) * s, cy + (yy - cy) * s
            ring.append(bm.verts.new((rr * math.sin(th), rr * math.cos(th), y2)))
        rings.append(ring)
    n = len(base)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    # base plate under the seat, joined into the same fabric part
    lathe(bm, [(0.0, Y0), (0.33, Y0), (0.35, 0.21), (0.35, 0.30), (0.0, 0.30)], seg=20)


def cushion(bm):
    lathe(bm, [(0.0, 0.30), (0.245, 0.30), (0.27, 0.325), (0.27, 0.395), (0.245, 0.42), (0.0, 0.415)], seg=20)
    for v in bm.verts:
        v.co.y -= 0.105  # shifted forward, front edge at z -0.375


def barrel_legs(bm):
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 0.25, sz * 0.25, 0.03, sx * 0.20, sz * 0.20, 0.045, 0.0, 0.19)


F.piece("lg_barrel_shell", "fabric", shell, smooth=60)
F.piece("lg_barrel_cushion", "fabric", cushion, smooth=50)
F.piece("lg_barrel_legs", "wood", barrel_legs)

# daybed ------------------------------------------------------------------------------------
def daybed_frame(bm):
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 1.02, sz * 0.48, 0.05, sx * 1.02, sz * 0.48, 0.06, 0.0, 0.20)
    soft(bm, 0, 0.24, 0, 2.14, 0.12, 1.06, r=0.012, seg=1)       # rail frame, y 0.18 to 0.30
    soft(bm, 0, 0.55, 0.50, 2.14, 0.50, 0.06, r=0.015, seg=1)      # back panel, y 0.30 to 0.80
    for sx in (-1, 1):
        soft(bm, sx * 1.035, 0.46, 0, 0.07, 0.36, 1.06, r=0.018, seg=1)  # arms, y 0.28 to 0.64


def daybed_mattress(bm):
    soft(bm, 0, 0.39, -0.03, 2.0, 0.18, 1.0, r=0.045, seg=2)


def daybed_pillows(bm):
    for sx in (-1, 1):
        tube_z(bm, -0.42, 0.36, sx * 0.89, 0.57, 0.085, seg=10)
        ball(bm, sx * 0.89, 0.57, -0.42, 0.085, u=10, v_=4, sy=0.6)
        ball(bm, sx * 0.89, 0.57, 0.36, 0.085, u=10, v_=4, sy=0.6)
    soft(bm, 0.05, 0.62, 0.31, 0.62, 0.34, 0.14, r=0.05, seg=2, lean=0.07)


F.piece("lg_daybed_frame", "wood", daybed_frame)
F.piece("lg_daybed_mattress", "fabric", daybed_mattress, smooth=50)
F.piece("lg_daybed_pillows", "linen", daybed_pillows, smooth=60)

WALNUT = "#5E3F2C"
OAK = "#D8C3A0"
LOOKS = [
    ("Cream", {"fabric": "#E6DCC3", "wood": WALNUT, "linen": "#EFE8D8"}),
    ("Rust", {"fabric": "#B4552D", "wood": OAK, "linen": "#EFE8D8"}),
    ("Olive", {"fabric": "#6B6B35", "wood": WALNUT, "linen": "#EFE8D8"}),
    ("Charcoal", {"fabric": "#3C3E42", "wood": OAK, "linen": "#EFE8D8"}),
]
F.item("barrel_chair", "living", ["lg_barrel_shell", "lg_barrel_cushion", "lg_barrel_legs"], LOOKS,
       expect=(0.75, 0.75, 0.75), note="wrap-around shell open to -z, separate seat cushion, splayed legs")
F.item("daybed", "bedroom", ["lg_daybed_frame", "lg_daybed_mattress", "lg_daybed_pillows"], LOOKS,
       expect=(2.14, 0.80, 1.06), note="1.0 x 2.0 mattress, back along +z, two arms, bolsters and one pillow in linen")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
