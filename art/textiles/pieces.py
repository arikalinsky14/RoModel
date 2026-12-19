"""Textiles (furniture batch 4): folded throw blanket, throw pillow pair, curtains on a rod (1.6 and 2.4 m).

Run: bash scripts/blender.sh --background --python art/textiles/pieces.py -- art/out
Family "textiles" (see art/common/kit.py). Fronts at -z. Everything soft is in the fabric slot and shaded smooth.
Throw: origin base centre, top face 0.5 x 0.35 at y 0.25, fold hangs over the front (-z) edge down to y 0.
Pillows: two 0.45 square cushions, one flat and one leaning against the back. Curtains: wall items, wall at +z,
origin bottom centre, rod with finials (metal slot) across the full width at the top, two gathered panels
(fabric) at the ends reaching the floor.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402
import bmesh  # noqa: E402

F = KIT.Family("textiles")


def rv(bm, x, y, z):
    """Vertex from Roblox-frame coordinates."""
    return bm.verts.new((x, z, y))


def sweep_rings(bm, rings):
    """Close a stack of equal-size rings into a solid with ngon caps and outward normals."""
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])


# throw blanket -----------------------------------------------------------------------------------
TW, TD, TH, TT = 0.50, 0.35, 0.25, 0.026  # width, top depth, total height, cloth thickness
TR = 0.045  # radius of the roll over the edge


def throw_path(x):
    """Mid surface path (z, y, hang fraction) from the back of the top to the hem, x along the width."""
    yt = TH - TT / 2
    pts = []
    zb, zf = TD / 2, -TD / 2
    for k in range(7):  # flat top, back to the roll
        t = k / 6
        pts.append((zb + (zf + TR - zb) * t, yt + 0.003 * math.sin(math.pi * t) * math.cos(x * 9), 0.0))
    for k in range(1, 7):  # roll over the edge
        a = math.pi / 2 * k / 6
        pts.append((zf + TR - TR * math.sin(a), yt - TR + TR * math.cos(a), 0.0))
    y0 = yt - TR
    y1 = TT / 2
    for k in range(1, 11):  # hanging fold with soft ripples
        t = k / 10
        y = y0 + (y1 - y0) * t
        rip = 0.012 * math.sin(x * 2 * math.pi / 0.18 + 0.6) * t + 0.006 * t * t
        pts.append((zf - 0.0 - rip, y + 0.006 * math.sin(x * 20) * t * t, t))
    return pts


def throw_body(bm):
    rings = []
    for i in range(21):
        x = -TW / 2 + TW * i / 20
        pts = throw_path(x)
        out, back = [], []
        for k, (z, y, h) in enumerate(pts):
            a = pts[max(k - 1, 0)]
            b = pts[min(k + 1, len(pts) - 1)]
            dz, dy = b[0] - a[0], b[1] - a[1]
            ln = math.hypot(dz, dy) or 1.0
            nz, ny = dy / ln, -dz / ln  # right-hand normal of the path
            out.append(rv(bm, x, y + ny * TT / 2, z + nz * TT / 2))
            back.append(rv(bm, x, y - ny * TT / 2, z - nz * TT / 2))
        rings.append(out + list(reversed(back)))
    # soften the hem corners: pull the ends of the width in a little near the bottom
    sweep_rings(bm, rings)


F.piece("throw_fold", "fabric", throw_body, smooth=55)


# throw pillows -----------------------------------------------------------------------------------
PS = 0.45


def pillow(bm, cx, cz, base_y, tilt_deg, yaw_deg, thick=0.13, cuts=7):
    """Puffy square cushion (superellipsoid) of side PS, tilted about x then yawed, resting on y = base_y."""
    res = bmesh.ops.create_cube(bm, size=2.0)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=cuts, use_grid_fill=True)
    verts = list(bm.verts)
    n = 5.0
    ta, ya = math.radians(tilt_deg), math.radians(yaw_deg)
    pts = []
    for v in verts:
        px, py, pz = v.co.x, v.co.z, v.co.y  # px, up, depth
        s = (abs(px) ** n + abs(py) ** n + abs(pz) ** n) ** (1 / n) or 1.0
        px, py, pz = px / s, py / s, pz / s
        puff = 1.0 - 0.45 * (px * px + pz * pz) / 2  # thinner toward the edge
        x, y, z = px * PS / 2, py * thick / 2 * (0.75 + 0.5 * puff), pz * PS / 2
        y2, z2 = y * math.cos(ta) - z * math.sin(ta), y * math.sin(ta) + z * math.cos(ta)
        x3, z3 = x * math.cos(ya) - z2 * math.sin(ya), x * math.sin(ya) + z2 * math.cos(ya)
        pts.append((v, x3, y2, z3))
    low = min(p[2] for p in pts)
    for v, x, y, z in pts:
        v.co = Vector((x + cx, z + cz, y - low + base_y))


def pillow_flat(bm):
    pillow(bm, -0.03, -0.08, 0.0, 0.0, 8.0)


def pillow_lean(bm):
    pillow(bm, 0.05, 0.20, 0.0, 62.0, -10.0)


F.piece("throw_pillow_flat", "fabric", pillow_flat, smooth=60)
F.piece("throw_pillow_lean", "fabric", pillow_lean, smooth=60)


# curtains ----------------------------------------------------------------------------------------
CH = 2.30  # total height
ROD_Y = 2.272
ROD_R = 0.014
FIN_R = 0.03
CT = 0.012  # cloth thickness


def rod(half):
    def fn(bm):
        tube_x(bm, -half, half, ROD_Y, 0.0, ROD_R, seg=12)
        for s in (-1, 1):
            ball(bm, s * (half + 0.015), ROD_Y, 0.0, FIN_R, u=14, v_=10)
    return fn


def panels(width, panel_w, folds):
    top = ROD_Y - 0.02
    rows = 7
    def fn(bm):
        for side in (-1, 1):
            rings = []
            xc = side * (width / 2 - 0.045 - panel_w / 2)
            for r in range(rows):
                t = r / (rows - 1)  # 0 bottom, 1 top
                y = 0.0 + (top - 0.0) * t
                amp = 0.022 + 0.013 * (1 - t) ** 1.5
                half = panel_w / 2 * (0.88 + 0.12 * (1 - t) + 0.015 * math.sin(t * 9 + side))
                phase = 0.35 * math.sin(t * 5.0 + 1.3 * side) * (1 - t * 0.6)
                n = folds * 8
                front, back = [], []
                for i in range(n + 1):
                    u = i / n
                    x = xc + (u - 0.5) * 2 * half
                    z = amp * math.sin(u * folds * 2 * math.pi + phase + (0 if side < 0 else math.pi)) - CT / 2
                    z *= 1 - 0.35 * (math.sin(math.pi * u) ** 2 < 0.0)  # keep shape plain
                    front.append(rv(bm, x, y, z))
                    back.append(rv(bm, x, y, z + CT))
                rings.append(front + list(reversed(back)))
            sweep_rings(bm, rings)
    return fn


for w, pw, fo in ((1.6, 0.42, 4), (2.4, 0.6, 5)):
    tag = "%d" % round(w * 100)
    F.piece("curtain_rod_" + tag, "metal", rod(w / 2 - 0.045), smooth=50)
    F.piece("curtain_panels_" + tag, "fabric", panels(w, pw, fo), smooth=55)

# items -------------------------------------------------------------------------------------------
OAT, RUST, SAGE, NAVY, BLUSH = "#D9CBB0", "#A9502C", "#9CAF88", "#2B3A5C", "#E3B9B0"
BRASS, BLACK = "#B08D3A", "#1F1F20"


def looks(metal):
    return [("Oatmeal", {"fabric": OAT, "metal": metal}), ("Rust", {"fabric": RUST, "metal": metal}),
            ("Sage", {"fabric": SAGE, "metal": metal}), ("Navy", {"fabric": NAVY, "metal": metal}),
            ("Blush", {"fabric": BLUSH, "metal": metal})]


F.item("throw_blanket", "decor", [("throw_fold", (Rel(0.0), None, Rel(0.0152)))], looks(BRASS)[:4] + looks(BRASS)[4:], kind="decor",
       note="surface item; fold hangs over the front (-z) edge, top face at y 0.25")
F.item("throw_pillow_pair", "decor", [("throw_pillow_flat", (Rel(-0.0083), None, Rel(-0.025))),
                                            ("throw_pillow_lean", (Rel(-0.0083), None, Rel(-0.025)))], looks(BRASS), kind="decor",
       note="surface item; one cushion flat, one leaning on the back (+z)")
for w in ("160", "240"):
    F.item("curtains_" + w, "decor", ["curtain_rod_" + w, "curtain_panels_" + w],
           [("Oatmeal", {"fabric": OAT, "metal": BRASS}), ("Rust", {"fabric": RUST, "metal": BLACK}),
            ("Sage", {"fabric": SAGE, "metal": BRASS}), ("Navy", {"fabric": NAVY, "metal": BRASS}),
            ("Blush", {"fabric": BLUSH, "metal": BLACK})],
           mount="wall", note="origin bottom centre, wall at +z, rod at the top, panels floor length, height 2.3")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
