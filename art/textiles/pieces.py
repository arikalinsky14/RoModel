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
TW, TD, TT = 0.50, 0.35, 0.05  # width, depth, thickness of the folded throw (lies flat on a seat)
TRC = TT / 2  # edge radius


def throw_section(x, s, n=28):
    """Closed ring in the z-y plane at x: stadium section, scale s thins the ends, sag and one fold line on top."""
    d = TD / 2 - TRC
    h = TT * s
    r = h / 2
    sag = 0.006 * (1 - (2 * x / TW) ** 2) * s
    pts = []
    for k in range(n):
        a = 2 * math.pi * k / n
        c, sn = math.cos(a), math.sin(a)
        z = (d if c > 0 else -d) * s + c * r
        y = h / 2 + sn * r
        if sn > 0:  # top: sag across the middle, fold groove a third from the front
            y -= sag
            y -= 0.011 * math.exp(-((z + TD / 6) / 0.011) ** 2) * s
        pts.append((z, y))
    return pts


def throw_body(bm):
    rings = []
    xs = []
    r = TRC
    for k in range(6):  # rounded left end
        a = math.pi / 2 * (1 - k / 6) * 0.92
        xs.append((-TW / 2 + r - r * math.sin(a), math.cos(a)))
    for i in range(1, 12):
        xs.append((-TW / 2 + r + (TW - 2 * r) * i / 12, 1.0))
    for k in range(6):
        a = math.pi / 2 * (k / 6) * 0.92
        xs.append((TW / 2 - r + r * math.sin(a), math.cos(a)))
    for x, s in xs:
        rings.append([rv(bm, x, y, z) for z, y in throw_section(x, max(s, 0.2))])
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


F.item("throw_blanket", "decor", [("throw_fold", (Rel(0.0), None, Rel(0.0)))], looks(BRASS)[:4] + looks(BRASS)[4:], kind="decor",
       note="surface item; folded throw lying flat, 0.5 x 0.35 x 0.05, base at y 0")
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
