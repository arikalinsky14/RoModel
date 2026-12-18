"""Softseat piece kit (furniture batch 1, task 2): curved sofa and round pouf, retro revival and boho.

Run: bash scripts/blender.sh --background --python art/softseat/pieces.py -- art/out
Family "softseat" (see art/common/kit.py). Front (seat) faces -z. The sofa is one continuous arc in plan
view (centre of the arc in front of it, ends swing toward the sitter, no separate arms): body and seat
cushion in the fabric slot, short tapered legs in the wood slot. The pouf is one fabric drum.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
from common.kit import *  # noqa: E402,F401,F403
from common import kit as KIT  # noqa: E402
import bmesh  # noqa: E402

F = KIT.Family("softseat")

R_MID = 1.9  # radius of the sofa mid line, arc centre at the origin, sofa behind it at +z
HALF = 0.52  # half angle of the body, radians
SEAT_HALF = 0.47
ZOFF = 1.8  # puts the sofa footprint near the item origin


def round_poly(pts, rad, n=2):
    """Closed (d, y) polygon with every corner replaced by a quadratic arc of reach rad."""
    out = []
    m = len(pts)
    for i in range(m):
        p0, p1, p2 = pts[i - 1], pts[i], pts[(i + 1) % m]
        def toward(a, b):
            dx, dy = a[0] - b[0], a[1] - b[1]
            l = math.hypot(dx, dy)
            k = min(rad, l * 0.45) / l
            return (b[0] + dx * k, b[1] + dy * k)
        a, c = toward(p0, p1), toward(p2, p1)
        for j in range(n + 1):
            t = j / n
            out.append(((1 - t) ** 2 * a[0] + 2 * t * (1 - t) * p1[0] + t * t * c[0],
                        (1 - t) ** 2 * a[1] + 2 * t * (1 - t) * p1[1] + t * t * c[1]))
    return out


def round_end(gain, s_end, k=5):
    """End stations (angle gain, scale) following a quarter ellipse, so the end reads as one rounded curve."""
    top = math.radians(90 * 0.94)
    out = []
    for i in range(k):
        t = top * i / (k - 1)
        out.append((gain * math.sin(t) / math.sin(top), 1 - (1 - s_end) * (1 - math.cos(t)) / (1 - math.cos(top))))
    return tuple(out)


def stations(half, ends, steps):
    st = [(-half - g, s) for g, s in reversed(ends)]
    st += [(-half + 2 * half * i / steps, 1.0) for i in range(1, steps)]
    st += [(half + g, s) for g, s in ends]
    return st


def extent(prof, half, ends, steps):
    cd = sum(p[0] for p in prof) / len(prof)
    xs, zs = [], []
    for th, s in stations(half, ends, steps):
        for d, y in prof:
            r = R_MID + cd + (d - cd) * s
            xs.append(r * math.sin(th))
            zs.append(r * math.cos(th))
    return max(xs) - min(xs), max(zs) - min(zs)


def fit_ends(prof, half, steps, want):
    """Rounded end stations whose swept footprint equals the old (x, z) footprint `want`, to within a mm."""
    best = None
    for g0, g1, gs, s0, s1, ss in ((0.03, 0.12, 0.001, 0.06, 0.90, 0.02), (None, None, 0.0001, None, None, 0.002)):
        if g0 is None:
            g0, g1, s0, s1 = best[1] - 0.001, best[1] + 0.001, best[2] - 0.02, best[2] + 0.02
        gi = g0
        while gi <= g1 + 1e-9:
            si = s0
            while si <= s1 + 1e-9:
                ex, ez = extent(prof, half, round_end(gi, si), steps)
                err = max(abs(ex - want[0]), abs(ez - want[1]))
                if best is None or err < best[0]:
                    best = (err, gi, si)
                si += ss
            gi += gs
    return round_end(best[1], best[2])


def sweep(bm, prof, half, ends, steps=24):
    """Sweep a (d, y) profile along the arc from -half to +half, with rounded-off ends (angle gain, scale)."""
    cy = sum(p[1] for p in prof) / len(prof)
    cd = sum(p[0] for p in prof) / len(prof)
    rings = []
    for th, s in stations(half, ends, steps):
        ring = []
        for d, y in prof:
            dd, yy = cd + (d - cd) * s, cy + (y - cy) * s
            r = R_MID + dd
            ring.append(bm.verts.new((r * math.sin(th), r * math.cos(th) - ZOFF, yy)))
        rings.append(ring)
    n = len(prof)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def sofa_body(bm):
    prof = round_poly([(-0.40, 0.15), (0.40, 0.15), (0.40, 0.80), (0.13, 0.80), (0.13, 0.30), (-0.40, 0.30)],
                      0.06, 2)
    sweep(bm, prof, HALF, fit_ends(prof, HALF, 24, (2.3864, 0.9983)))


def sofa_seat(bm):
    prof = round_poly([(-0.395, 0.295), (0.15, 0.295), (0.15, 0.47), (-0.395, 0.47)], 0.055, 2)
    sweep(bm, prof, SEAT_HALF, ends=fit_ends(prof, SEAT_HALF, 20, (1.9730, 0.7101)), steps=20)


def leg(bm, x, z, h=0.17):
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=0.022, radius2=0.036, depth=h)
    for v in res["verts"]:
        v.co = Vector((x + v.co.x, z + v.co.y, h / 2 + v.co.z))


def sofa_legs(bm):
    for th in (-0.38, 0.38):
        for d in (-0.28, 0.28):
            r = R_MID + d
            leg(bm, r * math.sin(th), r * math.cos(th) - ZOFF)


def pouf_body(bm):
    R, H, b = 0.25, 0.40, 0.07
    prof = [(0.0, 0.0), (R - b, 0.0)]
    for k in range(1, 4):  # bottom bevel
        a = math.radians(90 * k / 3)
        prof.append((R - b + b * math.sin(a), b - b * math.cos(a)))
    prof += [(R, H / 2 - 0.02), (R - 0.014, H / 2), (R, H / 2 + 0.02)]  # subtle middle seam
    for k in range(0, 4):  # top bevel
        a = math.radians(90 * k / 3)
        prof.append((R - b + b * math.cos(a), H - b + b * math.sin(a)))
    prof += [(0.0, H)]
    seg = 32
    rings = []
    for d, y in prof:
        if d == 0.0:
            rings.append([bm.verts.new((0, 0, y))])
        else:
            rings.append([bm.verts.new((d * math.cos(2 * math.pi * i / seg), d * math.sin(2 * math.pi * i / seg), y))
                          for i in range(seg)])
    for a, b2 in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b2[j], b2[i]))
            elif len(b2) == 1:
                bm.faces.new((a[i], a[j], b2[0]))
            else:
                bm.faces.new((a[i], a[j], b2[j], b2[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


F.piece("curved_sofa_body", "fabric", sofa_body, smooth=60)
F.piece("curved_sofa_seat", "fabric", sofa_seat, smooth=60)
F.piece("curved_sofa_legs", "wood", sofa_legs, smooth=50)
F.piece("pouf_round", "fabric", pouf_body, smooth=60)

WALNUT = "#6B4528"
LOOKS = [
    ("Cream", {"fabric": "#E6DCC3", "wood": WALNUT}),
    ("Rust", {"fabric": "#B4552D", "wood": WALNUT}),
    ("Olive", {"fabric": "#6B6B35", "wood": "#C98E4B"}),
    ("Charcoal", {"fabric": "#3C3E42", "wood": "#C98E4B"}),
]
F.item("sofa_curved", "living", ["curved_sofa_body", "curved_sofa_seat", "curved_sofa_legs"], LOOKS,
       note="one rounded arc, no arms; seat cushion separate, seat top 0.47 m, back 0.80 m; front at -z")
F.item("pouf_round", "living", ["pouf_round"], LOOKS[:4], expect=(0.5, 0.4, 0.5),
       note="soft drum 0.5 across, 0.4 tall, seam at mid height")

if __name__ == "__main__":
    a = KIT.argv()
    F.export(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out"))
