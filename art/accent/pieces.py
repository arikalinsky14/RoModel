"""Accent piece kit (furniture batch 1, task 5): paper lantern floor lamp, arched floor mirror, gallery frame
set, slatted credenza. Japandi, mid-century and art deco looks (white oak, walnut, black, brass).

Run: bash scripts/blender.sh --background --python art/accent/pieces.py -- art/out
Builds the pieces of family "accent" (see art/common/kit.py). Fronts at -z (the gallery set and the mirror
face -z; the wall or the back leg is at +z). Lantern shade uses the linen slot so it can glow, stands, legs
and base the metal slot, frames and the credenza case the wood slot, mirror glass the glass slot, prints
the paint slot.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402

F = KIT.Family("accent")


def prism(bm, pts, z0, z1):
    """Convex polygon (x, y points, Roblox frame) extruded from z0 to z1."""
    a = [bm.verts.new(to_bl(x, y, z0)) for x, y in pts]
    b = [bm.verts.new(to_bl(x, y, z1)) for x, y in pts]
    n = len(pts)
    bm.faces.new(a)
    bm.faces.new(b[::-1])
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], a[j], b[j], b[i]))


# lantern lamp --------------------------------------------------------------------------------

SHADE_R = 0.225
SHADE_Y0 = 0.93  # bottom of the sphere
STAND_TOP = 1.0


def lantern_shade(bm):
    cy = SHADE_Y0 + SHADE_R
    angs = [-90]
    for c in (-60, -30, 0, 30, 60):
        angs += [c - 11, c - 4, c + 4, c + 11]
    angs.append(90)
    prof = []
    for a in angs:
        r = SHADE_R * math.cos(math.radians(a))
        if a in (-90, 90):
            r = 0.0
        elif any(abs(a - c) == 4 for c in (-60, -30, 0, 30, 60)):
            r += 0.009  # rib ring
        prof.append((r, cy + SHADE_R * math.sin(math.radians(a))))
    lathe(bm, prof, seg=18)


def lantern_stand(bm):
    lathe(bm, [(0, 0), (0.17, 0), (0.17, 0.012), (0.14, 0.026), (0.02, 0.034), (0.009, 0.05),
               (0.009, STAND_TOP), (0, STAND_TOP)], seg=24)


F.piece("acc_lantern_stand", "metal", lantern_stand, smooth=50)
F.piece("acc_lantern_shade", "linen", lantern_shade, smooth=50)

# arched mirror --------------------------------------------------------------------------------

MW, MH = 0.70, 1.80
MR = MW / 2
BAR = 0.045
MD = 0.04  # frame depth
ARCH_Y = MH - MR


def arc_pts(r, n):
    return [(r * math.cos(math.pi * i / n), ARCH_Y + r * math.sin(math.pi * i / n)) for i in range(n + 1)]


def mirror_frame(bm):
    n = 16  # one continuous swept arch (shared vertices) so the curve smooths
    rings = []
    for i in range(n + 1):
        th = math.pi * i / n
        c, s_ = math.cos(th), math.sin(th)
        ring = []
        for r, z in ((MR, -MD / 2), (MR, MD / 2), (MR - BAR, MD / 2), (MR - BAR, -MD / 2)):
            ring.append(bm.verts.new(to_bl(r * c, ARCH_Y + r * s_, z)))
        rings.append(ring)
    for a_, b_ in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a_[k], a_[(k + 1) % 4], b_[(k + 1) % 4], b_[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    for sx in (-1, 1):
        box(bm, sx * (MR - BAR / 2), ARCH_Y / 2, 0, BAR, ARCH_Y, MD, bevel=0.003)
    box(bm, 0, 0.03, 0, MW - 2 * BAR + 0.004, 0.06, MD, bevel=0.003)
    # back stand leg
    post(bm, 0, 0.52, 0.045, 0, MD / 2 + 0.005, 0.035, 0.0, 1.25)


def mirror_glass(bm):
    r = MR - BAR + 0.008
    pts = [(r, 0.05)] + arc_pts(r, 14) + [(-r, 0.05)]
    prism(bm, pts, -0.006, 0.002)


F.piece("acc_mirror_frame", "wood", mirror_frame, smooth=50)
F.piece("acc_mirror_glass", "glass", mirror_glass)

# gallery frame set (wall mount, origin bottom centre, wall at +z) -------------------------------

# (x0, x1, y0, y1) outer rectangles, a 1.2 x 0.8 cluster with 0.04 gaps
GALLERY = [
    (-0.60, -0.22, 0.00, 0.52),
    (-0.60, -0.22, 0.56, 0.80),
    (-0.18, 0.30, 0.28, 0.80),
    (-0.18, 0.30, 0.00, 0.24),
    (0.34, 0.60, 0.10, 0.70),
]
FB, FD = 0.025, 0.025


def gallery_frames(bm):
    for x0, x1, y0, y1 in GALLERY:
        w, h = x1 - x0, y1 - y0
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
        for sy in (-1, 1):
            box(bm, cx, cy + sy * (h / 2 - FB / 2), 0, w, FB, FD, bevel=0.003)
        for sx in (-1, 1):
            box(bm, cx + sx * (w / 2 - FB / 2), cy, 0, FB, h - 2 * FB, FD, bevel=0.003)


def gallery_prints(bm):
    for x0, x1, y0, y1 in GALLERY:
        box(bm, (x0 + x1) / 2, (y0 + y1) / 2, 0.004, x1 - x0 - 2 * FB + 0.012, y1 - y0 - 2 * FB + 0.012, 0.004,
            bevel=0.0008)


F.piece("acc_gallery_frames", "wood", gallery_frames)
F.piece("acc_gallery_prints", "paint", gallery_prints)

# slatted credenza ------------------------------------------------------------------------------

CW, CD = 1.60, 0.45
LEG_H = 0.20
CH = 0.70
SIDE = 0.025
FRONT = -CD / 2 + 0.02  # carcass front, slat doors stand in front of it


def credenza_case(bm):
    top_t = 0.035
    box(bm, 0, CH - top_t / 2, 0, CW, top_t, CD, bevel=0.005, seg=2)
    bw = CW - 0.04  # body slightly inside the top overhang
    bd = CD - 0.04
    body_h = CH - top_t - LEG_H
    by = LEG_H + body_h / 2
    for sx in (-1, 1):
        box(bm, sx * (bw / 2 - SIDE / 2), by, 0.01, SIDE, body_h, bd - 0.02, bevel=0.002)
    box(bm, 0, LEG_H + 0.01, 0.01, bw, 0.02, bd - 0.02, bevel=0.002)
    box(bm, 0, by, 0.215 - 0.01, bw, body_h, 0.012, bevel=0.001)  # back
    box(bm, 0, by, 0.01, 0.02, body_h, bd - 0.02, bevel=0.002)  # divider
    # door slats: two doors, rails top and bottom behind the slats
    y0, y1 = LEG_H + 0.03, CH - top_t - 0.005
    inner = bw / 2 - SIDE
    dw = inner - 0.012
    n = 21
    pitch = dw / n
    zc = -CD / 2 + 0.03
    for sd in (-1, 1):
        xc = sd * (0.012 + dw / 2)
        for yy in (y0 + 0.02, y1 - 0.02):
            box(bm, xc, yy, zc + 0.012, dw, 0.04, 0.012, bevel=0.001)
        for i in range(n):
            x = sd * 0.012 + sd * pitch * (i + 0.5)
            box(bm, x, (y0 + y1) / 2, zc, pitch - 0.011, y1 - y0, 0.018, bevel=0.0015)


def credenza_legs(bm):
    for sx in (-1, 1):
        for sz in (-1, 1):
            bx, bz = sx * 0.70, sz * 0.14
            post(bm, bx + sx * 0.03, bz + sz * 0.025, 0.026, bx, bz, 0.048, 0.0, LEG_H + 0.01)


F.piece("acc_credenza_case", "wood", credenza_case)
F.piece("acc_credenza_legs", "metal", credenza_legs)

# items -------------------------------------------------------------------------------------

WHITE_OAK, WALNUT, BLACK, BRASS = "#D8C3A0", "#6B4A33", "#1F1F20", "#B08D3A"
GLASS = "#8FA3AD"

F.item("lamp_lantern_floor", "light", ["acc_lantern_stand", "acc_lantern_shade"],
       [("Brass", {"metal": BRASS, "linen": "#F2E8D0"}), ("Matte black", {"metal": BLACK, "linen": "#F2E8D0"}),
        ("Walnut", {"metal": WALNUT, "linen": "#EFE4CC"})],
       expect=(0.465, 1.38, 0.46), kind="lamp", note="shade is linen so it can glow; sphere centre y 1.155")
F.item("mirror_arch_floor", "decor", ["acc_mirror_frame", "acc_mirror_glass"],
       [("Walnut", {"wood": WALNUT, "glass": GLASS}), ("White oak", {"wood": WHITE_OAK, "glass": GLASS}),
        ("Matte black", {"wood": BLACK, "glass": GLASS}), ("Brass", {"wood": BRASS, "glass": GLASS})],
       note="front -z, back stand leg at +z")
F.item("gallery_set_five", "decor", ["acc_gallery_frames", "acc_gallery_prints"],
       [("Walnut", {"wood": WALNUT, "paint": "#EFE8D8"}), ("White oak", {"wood": WHITE_OAK, "paint": "#EFE8D8"}),
        ("Matte black", {"wood": BLACK, "paint": "#EFE8D8"})],
       expect=(1.2, 0.8, 0.025), mount="wall", note="origin bottom centre of the cluster, wall at +z")
F.item("credenza_slatted", "living", ["acc_credenza_case", "acc_credenza_legs"],
       [("Walnut and brass", {"wood": WALNUT, "metal": BRASS}), ("White oak and black", {"wood": WHITE_OAK, "metal": BLACK}),
        ("Walnut and black", {"wood": WALNUT, "metal": BLACK})],
       expect=(1.6, 0.7, 0.45), note="slat doors on -z; hosts decor on top")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
