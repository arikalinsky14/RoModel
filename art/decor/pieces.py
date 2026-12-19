"""Lights and decor piece kit (phase 4 task 12): lamps, sconces, plants, rugs, prints, books and vase.

Run: bash scripts/blender.sh --background --python art/decor/pieces.py -- art/out
     bash scripts/blender.sh --background --python art/decor/pieces.py -- emit     (prints Pieces.luau lines)
Builds the pieces of family "decor" from art/out/pieces.json (sizes and sockets come from
src/shared/furniture/Pieces.luau, never hard-coded here) and exports one FBX per piece to
art/out/decor/. Geometry is written in the Roblox frame (x right, y up, z back, front = -z) in the
coordinates of the finished item, then every piece is re-centred (x and z centred, bottom at y 0).
The natural centre it had in the item is kept in NATURAL; sockets of pieces in the same group must equal
the difference of the natural centres, which the run checks against pieces.json (a typo fails the run).
`emit` prints the Pieces.luau definitions with sockets computed from the geometry, so sockets are never
typed by hand. Lamp shades are plain light warm fabric (no light objects). Wall pieces have their back
at +z, the wall side.
"""
import bpy
import bmesh
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
import importlib.util  # noqa: E402


def _load(name, rel):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, rel))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


KK = _load("kitchen_pieces", "../kitchen/pieces.py")
LV = _load("living_pieces", "../living/pieces.py")
K = KK.K
box, cyl, to_bl = K.box, KK.cyl, KK.to_bl
lathe, hull, post = LV.lathe, LV.hull, LV.post

FAMILY = "decor"
K.COLORS.update({
    "shade": (0.90, 0.78, 0.55, 1),
    "bulb": (0.95, 0.90, 0.75, 1),
    "leaf": (0.12, 0.30, 0.12, 1),
    "trim": (0.40, 0.33, 0.25, 1),
    "ink1": (0.55, 0.22, 0.10, 1),
    "ink2": (0.70, 0.60, 0.40, 1),
    "ink3": (0.20, 0.30, 0.25, 1),
    "pages": (0.85, 0.80, 0.68, 1),
    "accent": (0.20, 0.25, 0.35, 1),
    "vase": (0.80, 0.75, 0.65, 1),
    "fabric": (0.62, 0.58, 0.50, 1),
    "marble": (0.85, 0.85, 0.83, 1),
})
SLOT_COLOR = {"metal": "brass", "stone": "marble", "paint": "paint", "wood": "wood"}

NATURAL = {}  # piece id -> (cx, ybottom, cz, group) in the frame of its group
GROUP = {}


# helpers --------------------------------------------------------------------------------

def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def mul(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def norm(a):
    n = math.sqrt(a[0] ** 2 + a[1] ** 2 + a[2] ** 2) or 1.0
    return (a[0] / n, a[1] / n, a[2] / n)


def V(bm, p):
    return bm.verts.new(to_bl(*p))


def done(pid, bm, slot, group, color=None):
    """Re-centre (x and z centred, bottom at 0), remember the natural centre, make the object."""
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]  # Roblox z
    zs = [v.co.z for v in bm.verts]  # Roblox y
    cx, cz, y0 = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)
    NATURAL[pid] = (cx, y0, cz)
    GROUP[pid] = group
    for v in bm.verts:
        v.co.x -= cx
        v.co.y -= cz
        v.co.z -= y0
    return K.finish(pid, bm, slot, color or K.COLORS[SLOT_COLOR.get(slot, slot)])


def lathe_loop(bm, loop, seg=24):
    """Closed section (list of (r, y)) swept about y: rings, annuli."""
    rows = [[V(bm, (r * math.cos(2 * math.pi * i / seg), y, r * math.sin(2 * math.pi * i / seg)))
             for i in range(seg)] for r, y in loop]
    n = len(rows)
    for k in range(n):
        a, b = rows[k], rows[(k + 1) % n]
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((a[i], a[j], b[j], b[i]))


def tube(bm, pts, r, seg=6, radii=None):
    """Round bar of radius r (or per point radii, a taper) along a polyline (Roblox frame), capped at both ends."""
    rings = []
    for i, p in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        t = norm(sub(b, a))
        ref = (0, 0, 1) if abs(t[2]) < 0.9 else (1, 0, 0)
        n1 = norm(cross(ref, t))
        n2 = cross(t, n1)
        ring = []
        for k in range(seg):
            ang = 2 * math.pi * k / seg
            rr = radii[i] if radii else r
            off = add(mul(n1, rr * math.cos(ang)), mul(n2, rr * math.sin(ang)))
            ring.append(V(bm, add(p, off)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


# leaf attachment registry --------------------------------------------------------------
# Every plant piece records its stems (segments with radii), soil solids and the base row of each leaf in the
# raw frame shared by the pieces of one item. plant_check() fails the build when a leaf base row, or the start
# of a branch, petiole or vine, is more than 1 cm from the stem or soil it grows from.

REG = {}
CUR = [None]
PLANTS = {
    "fiddle": ("pot_floor_round", "trunk_fiddle", "leaves_fiddle"),
    "snake": ("pot_floor_round", "blades_snake"),
    "silk": ("pot_basket", "trunk_silk", "leaves_silk"),
    "pothos": ("pot_small", "leaves_pothos"),
    "succulent": ("pot_small", "leaves_succulent"),
}
ATTACH_MAX = 0.01


def begin(pid):
    REG[pid] = {"segs": [], "soil": [], "anchors": [], "bases": []}
    CUR[0] = pid


def add_soil(r, ybot, ytop):
    REG[CUR[0]]["soil"].append((r, ybot, ytop))


def stem(bm, pts, r0, r1, seg=4, anchor=True):
    """Tapered round stem along pts. Its first point must touch soil or another stem (checked)."""
    n = len(pts)
    radii = [r0 + (r1 - r0) * i / (n - 1) for i in range(n)]
    tube(bm, pts, 0, seg=seg, radii=radii)
    reg = REG[CUR[0]]
    sid = (CUR[0], len(reg["segs"]))
    for i in range(n - 1):
        reg["segs"].append((pts[i], pts[i + 1], radii[i], radii[i + 1], sid))
    if anchor:
        reg["anchors"].append((pts[0], sid))
    return sid


def along(pts, s):
    """Point and unit tangent at fraction s of a polyline's point index range."""
    f = min(max(s, 0.0), 1.0) * (len(pts) - 1)
    i = min(int(f), len(pts) - 2)
    u = f - i
    return add(pts[i], mul(sub(pts[i + 1], pts[i]), u)), norm(sub(pts[i + 1], pts[i]))


def _seg_dist(p, a, b, ra, rb):
    ab = sub(b, a)
    L2 = ab[0] ** 2 + ab[1] ** 2 + ab[2] ** 2
    u = 0.0 if L2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * ab[0] + (p[1] - a[1]) * ab[1] + (p[2] - a[2]) * ab[2]) / L2))
    q = add(a, mul(ab, u))
    d = math.sqrt(sum((p[k] - q[k]) ** 2 for k in range(3)))
    return max(0.0, d - (ra + (rb - ra) * u))


def _soil_dist(p, soil):
    r, y0, y1 = soil
    dy = max(y0 - p[1], 0.0, p[1] - y1)
    dr = max(math.hypot(p[0], p[2]) - r, 0.0)
    return math.hypot(dy, dr)


def _nearest(p, item, skip=None):
    best = 1e9
    for pid in PLANTS[item]:
        reg = REG.get(pid)
        if not reg:
            continue
        for a, b, ra, rb, sid in reg["segs"]:
            if sid != skip:
                best = min(best, _seg_dist(p, a, b, ra, rb))
        for so in reg["soil"]:
            best = min(best, _soil_dist(p, so))
    return best


def plant_check():
    """Returns a list of problems; empty when every leaf and branch start touches what it grows from."""
    bad = []
    for item, pids in PLANTS.items():
        if not all(p in REG for p in pids):
            continue
        nb = 0
        for pid in pids:
            for row, tag in REG[pid]["bases"]:
                nb += 1
                for p in row:
                    d = _nearest(p, item)
                    if d > ATTACH_MAX:
                        bad.append("%s %s leaf %s floats %.1f cm from stem or soil" % (item, pid, tag, d * 100))
                        break
            for p, sid in REG[pid]["anchors"]:
                d = _nearest(p, item, skip=sid)
                if d > ATTACH_MAX:
                    bad.append("%s %s stem %s starts %.1f cm from stem or soil" % (item, pid, sid[1], d * 100))
        if nb == 0:
            bad.append("%s has no leaves registered" % item)
    return bad


def leaf(bm, base, d, length, width, thick, rings, droop=0.0):
    """Closed lens-shaped leaf from base along d. rings = [(t, width factor)]. droop bends the tip down."""
    d = norm(d)
    ref = (0, 1, 0) if abs(d[1]) < 0.95 else (1, 0, 0)
    w = norm(cross(d, ref))
    n = cross(w, d)

    def at(t):
        p = add(base, mul(d, length * t))
        return (p[0], p[1] - droop * length * t * t, p[2])

    rows = []
    for t, wf in rings:
        p = at(t)
        hw, ht = width / 2 * wf, thick / 2 * min(1.0, wf + 0.3)
        rows.append([V(bm, add(p, mul(w, hw))), V(bm, add(p, mul(n, ht))),
                     V(bm, add(p, mul(w, -hw))), V(bm, add(p, mul(n, -ht)))])
    b0, tip = V(bm, base), V(bm, at(1.0))
    for k in range(4):
        j = (k + 1) % 4
        bm.faces.new((b0, rows[0][j], rows[0][k]))
        bm.faces.new((tip, rows[-1][k], rows[-1][j]))
        for a, b in zip(rows, rows[1:]):
            bm.faces.new((a[k], a[j], b[j], b[k]))


def polar(az, elev):
    """Unit direction from azimuth (about y) and elevation above the horizon, radians."""
    return (math.cos(elev) * math.cos(az), math.sin(elev), math.cos(elev) * math.sin(az))


def cleaf(bm, base, d, length, width, rows, bend=(0.0, 0.0, 0.0), fold=0.12, twist=0.0, thick=0.004):
    """Curved double sided leaf strip. rows = [(t, width factor, notch)] then a tip point.
    The midrib follows base + d*L*t + bend*L*t^2 (arch then droop). The centre vertex row is lowered by
    fold * width (a shallow cup; negative gives a ridge). twist rolls the strip about its length.
    A back face offset by thick makes the leaf read from both sides."""
    d = norm(d)
    ref = (0, 1, 0) if abs(d[1]) < 0.95 else (1, 0, 0)
    w0 = norm(cross(d, ref))
    n0 = cross(w0, d)
    front, back = [], []
    row0 = None
    for t, wf, notch in rows:
        p = add(base, add(mul(d, length * t), mul(bend, length * t * t)))
        a = twist * t
        w = add(mul(w0, math.cos(a)), mul(n0, math.sin(a)))
        n = add(mul(n0, math.cos(a)), mul(w0, -math.sin(a)))
        hw = width / 2 * wf
        mid = add(add(p, mul(n, -fold * width * wf)), mul(d, length * notch))
        row = (add(p, mul(w, hw)), mid, add(p, mul(w, -hw)))
        if row0 is None:
            row0 = row
        front.append([V(bm, q) for q in row])
        back.append([V(bm, add(q, mul(n, -thick))) for q in row])
    if CUR[0] in REG:
        REG[CUR[0]]["bases"].append((row0, "at (%.2f, %.2f, %.2f)" % tuple(base)))
    tp = add(base, add(mul(d, length), mul(bend, length)))
    ftip, btip = V(bm, tp), V(bm, add(tp, mul(n0, -thick)))
    for fr, tip, flip in ((front, ftip, False), (back, btip, True)):
        for a, b in zip(fr, fr[1:]):
            for q in ((a[0], b[0], b[1], a[1]), (a[1], b[1], b[2], a[2])):
                bm.faces.new(q[::-1] if flip else q)
        a = fr[-1]
        for tri in ((a[0], tip, a[1]), (a[1], tip, a[2])):
            bm.faces.new(tri[::-1] if flip else tri)


def dome_profile(r, h, n=7):
    pts = [(0.0, 0.0)]
    for i in range(n + 1):
        a = (math.pi / 2) * 0.93 * i / n
        pts.append((r * math.cos(a), h * math.sin(a) / math.sin(math.pi / 2 * 0.93)))
    pts.append((0.0, h))
    return pts


# lamps ----------------------------------------------------------------------------------

SHADE_FLOOR = (0.22, 0.17, 0.28)   # bottom radius, top radius, height
FLOOR_SHADE_Y = 1.40


def build_stem_floor_brass(pid):
    bm = bmesh.new()
    prof = [(0, 0), (0.17, 0), (0.17, 0.02), (0.14, 0.045), (0.04, 0.07), (0.013, 0.09), (0.013, 1.28),
            (0.024, 1.30), (0.024, 1.34), (0.013, 1.36), (0.013, 1.55), (0, 1.55)]
    lathe(bm, prof, seg=24)
    return done(pid, bm, "metal", "lamp_floor", K.COLORS["brass"])


def build_shade_floor_drum(pid):
    rb, rt, h = SHADE_FLOOR
    bm = bmesh.new()
    cx, cz = 0.0, 0.0
    lathe(bm, [(0, 0), (rb, 0), (rt, h), (0, h)], seg=24)
    ob = done(pid, bm, "shade", "lamp_floor")
    NATURAL[pid] = (cx, FLOOR_SHADE_Y, cz)
    return ob


ARC_R, ARC_BASE_TOP, ARC_END = 0.60, 0.05, math.radians(112)
ARC_POLE = 1.30


def arc_path():
    pts = [(0, 0, 0), (0, 0.65, 0), (0, ARC_POLE, 0)]
    n = 14
    for i in range(1, n + 1):
        a = ARC_END * i / n
        pts.append((ARC_R - ARC_R * math.cos(a), ARC_POLE + ARC_R * math.sin(a), 0))
    return pts


def build_base_arc(pid):
    bm = bmesh.new()
    LV.soft(bm, 0, 0.025, 0, 0.34, 0.05, 0.30, r=0.012, seg=1)
    return done(pid, bm, "stone", "arc", K.COLORS["marble"])


def build_stem_arc(pid):
    bm = bmesh.new()
    tube(bm, arc_path(), 0.012, seg=8)
    ob = done(pid, bm, "metal", "arc", K.COLORS["brass"])
    cx, y0, cz = NATURAL[pid]
    NATURAL[pid] = (cx, ARC_BASE_TOP, cz)  # the foot stands on the base top
    # Roblox's FBX import turns the mesh half a turn about y, so x comes out mirrored. The sockets are in
    # the item frame, so the mesh is written mirrored in x: the pole then lands on the base centre in Studio.
    for v in ob.data.vertices:
        v.co.x = -v.co.x
    ob.data.flip_normals()
    ob.data.update()
    return ob


ARC_SHADE = (0.18, 0.205)


def build_shade_arc_dome(pid):
    r, h = ARC_SHADE
    end = arc_path()[-1]
    bm = bmesh.new()
    lathe(bm, dome_profile(r, h), seg=24)
    ob = done(pid, bm, "shade", "arc")
    NATURAL[pid] = (end[0], ARC_BASE_TOP + end[1] - h + 0.015, 0.0)  # tube tip sits just inside the dome top
    return ob


def build_base_lamp_ceramic(pid):
    bm = bmesh.new()
    prof = [(0, 0), (0.07, 0), (0.095, 0.05), (0.10, 0.12), (0.085, 0.20), (0.045, 0.26), (0.025, 0.29),
            (0.025, 0.40), (0, 0.40)]
    lathe(bm, prof, seg=24)
    return done(pid, bm, "paint", "lamp_table")


def build_shade_table(pid):
    bm = bmesh.new()
    lathe(bm, [(0, 0), (0.17, 0), (0.14, 0.24), (0, 0.24)], seg=24)
    ob = done(pid, bm, "shade", "lamp_table")
    NATURAL[pid] = (0.0, 0.27, 0.0)
    return ob


SCONCE_Y = 0.10


def build_sconce_bracket(pid):
    bm = bmesh.new()
    box(bm, 0, 0.12, 0.104, 0.07, 0.24, 0.012, bevel=0.004, seg=1)  # backplate
    cyl(bm, 0, SCONCE_Y, 0.035, 0.009, 0.13, seg=10, axis="depth")  # arm, wall to cup
    cyl(bm, 0, SCONCE_Y + 0.005, -0.03, 0.075, 0.01, seg=20)  # cup under the shade
    ob = done(pid, bm, "metal", "sconce", K.COLORS["black"])
    return ob


def build_sconce_shade(pid):
    bm = bmesh.new()
    lathe(bm, [(0, 0), (0.07, 0), (0.058, 0.17), (0, 0.17)], seg=20)
    ob = done(pid, bm, "shade", "sconce")
    NATURAL[pid] = (0.0, SCONCE_Y + 0.01, -0.03)
    return ob


BULBS = [-0.25, -0.125, 0.0, 0.125, 0.25]


def build_bar_hollywood(pid):
    bm = bmesh.new()
    box(bm, 0, 0.05, 0.040, 0.70, 0.10, 0.012, bevel=0.003, seg=1)  # backplate
    for sx in (-1, 1):
        box(bm, sx * 0.344, 0.05, 0.0, 0.012, 0.10, 0.086, bevel=0.002, seg=1)  # end caps, full depth
    for x in BULBS:
        cyl(bm, x, 0.05, 0.026, 0.016, 0.026, seg=10, axis="depth")  # socket
    ob = done(pid, bm, "metal", "bar", K.COLORS["brass"])
    return ob


def build_bar_bulbs(pid):
    bm = bmesh.new()
    prof = [(0, 0.0)]
    n = 6
    for i in range(1, n):
        a = -math.pi / 2 + math.pi * i / n
        prof.append((0.034 * math.cos(a), 0.034 * math.sin(a) + 0.034))
    prof.append((0, 0.068))
    for x in BULBS:
        sub_bm = bmesh.new()
        lathe(sub_bm, prof, seg=12)
        # sphere stands on y: rotate so it sits in the bar frame, centred at (x, 0.05, 0.0)
        for v in sub_bm.verts:
            v.co.x += x
            v.co.z += 0.05 - 0.034
        me = bpy.data.meshes.new("tmp")
        sub_bm.to_mesh(me)
        sub_bm.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    ob = done(pid, bm, "bulb", "bar")
    return ob


# plants ---------------------------------------------------------------------------------

POT_FLOOR_TOP = 0.27


def pot_profile(rb, rt, h, rim=0.012, wall=0.014):
    return [(0, 0), (rb, 0), (rb + 0.006, 0.012), (rt, h - 0.02), (rt + rim, h), (rt + rim - wall, h),
            (rt - 0.002, h - 0.03), (0, h - 0.03)]


def build_pot_floor_round(pid):
    begin(pid)
    bm = bmesh.new()
    lathe(bm, pot_profile(0.12, 0.165, 0.30), seg=24)
    add_soil(0.14, 0.0, POT_FLOOR_TOP)  # the pot floor is the soil surface of the snake plant
    return done(pid, bm, "paint", "pot_floor")


def soil(bm, r, y0):
    cyl(bm, 0, y0 + 0.01, 0, r, 0.02, seg=16)
    add_soil(r, y0, y0 + 0.02)


FIDDLE_TRUNK = [(0.0, POT_FLOOR_TOP - 0.01, 0.0), (0.015, 0.55, 0.01), (0.02, 0.85, 0.0), (0.0, 1.10, -0.015),
                (-0.02, 1.30, -0.01)]
FIDDLE_R = [0.026, 0.02, 0.015, 0.011, 0.006]


def trunk_at(y):
    pts = FIDDLE_TRUNK
    for i in range(len(pts) - 1):
        if pts[i][1] <= y <= pts[i + 1][1]:
            u = (y - pts[i][1]) / (pts[i + 1][1] - pts[i][1])
            return add(pts[i], mul(sub(pts[i + 1], pts[i]), u))
    return pts[-1]


def fiddle_branches():
    """Short branches off the trunk: (start point, branch points, azimuth)."""
    out = []
    for i in range(8):
        y = 0.80 + 0.06 * i
        az = i * 2.399963 + 0.3
        p = trunk_at(y)
        o = (math.cos(az), 0.0, math.sin(az))
        pts = [p, add(p, add(mul(o, 0.06), (0, 0.03, 0))), add(p, add(mul(o, 0.12), (0, 0.07, 0)))]
        out.append((pts, az))
    return out


def build_trunk_fiddle(pid):
    begin(pid)
    bm = bmesh.new()
    soil(bm, 0.145, POT_FLOOR_TOP - 0.005)
    tube(bm, FIDDLE_TRUNK, 0, seg=6, radii=FIDDLE_R)
    reg = REG[pid]
    reg["segs"].extend((FIDDLE_TRUNK[i], FIDDLE_TRUNK[i + 1], FIDDLE_R[i], FIDDLE_R[i + 1], (pid, "trunk"))
                       for i in range(len(FIDDLE_TRUNK) - 1))
    reg["anchors"].append((FIDDLE_TRUNK[0], (pid, "trunk")))
    for pts, az in fiddle_branches():
        stem(bm, pts, 0.008, 0.004)
    return done(pid, bm, "wood", "pot_floor", K.COLORS["wood"])


def build_leaves_fiddle(pid):
    rnd = random.Random(7)
    begin(pid)
    bm = bmesh.new()
    rows = [(0.0, 0.1, 0.0), (0.22, 0.8, 0.0), (0.5, 1.0, 0.0), (0.78, 0.7, 0.0)]
    # (stem point, azimuth) for 22 leaves: two per branch (middle and tip), then six straight off the upper trunk
    spots = []
    for pts, az in fiddle_branches():
        spots.append((pts[2], az + 0.5))
        spots.append((pts[1], az - 0.6))
    for k in range(6):
        spots.append((trunk_at(1.14 + 0.03 * k), k * 2.399963 + 1.0))
    spots.sort(key=lambda sp: sp[0][1])
    for i, (sp, az) in enumerate(spots):
        f = i / (len(spots) - 1)
        el = math.radians(34 + 14 * (1 - f) - 8 * f) + rnd.uniform(-0.12, 0.12)
        pd = polar(az, math.radians(28))
        base = add(sp, mul(pd, 0.05))
        stem(bm, [sp, base], 0.0045, 0.003)
        ln = 0.30 - 0.05 * f
        cleaf(bm, base, polar(az, el), ln, 0.19 - 0.03 * f, rows, bend=(0, -0.55 - rnd.uniform(0, 0.15), 0),
              fold=0.13, twist=rnd.uniform(-0.35, 0.35), thick=0.004)
    return done(pid, bm, "leaf", "pot_floor")


def build_blades_snake(pid):
    rnd = random.Random(3)
    begin(pid)
    bm = bmesh.new()
    n = 15
    rows = [(0.0, 0.75, 0.0), (0.3, 1.0, 0.0), (0.62, 0.9, 0.0), (0.88, 0.5, 0.0)]
    for i in range(n):
        az = i * 2.399963
        rad = 0.02 + 0.07 * math.sqrt(i / n)
        base = (rad * math.cos(az), POT_FLOOR_TOP - 0.005, rad * math.sin(az))
        el = math.radians(82 - 12 * (i / n) + rnd.uniform(-4, 4))
        length = 0.78 - 0.34 * (i / n) + rnd.uniform(-0.05, 0.05)
        lean = rnd.uniform(0.04, 0.12)
        out = (math.cos(az), 0.0, math.sin(az))
        side = (-math.sin(az), 0.0, math.cos(az))
        bend = add(add(mul(out, lean), mul(side, rnd.uniform(-0.06, 0.06))), (0, -0.04, 0))
        cleaf(bm, base, polar(az, el), length, 0.085, rows, bend=bend, fold=0.14,
              twist=rnd.uniform(-0.5, 0.5), thick=0.005)
    return done(pid, bm, "leaf", "pot_floor")


def build_pot_basket(pid):
    begin(pid)
    bm = bmesh.new()
    prof = [(0, 0), (0.17, 0), (0.20, 0.02), (0.21, 0.30), (0.225, 0.32), (0.21, 0.32), (0.195, 0.29), (0, 0.29)]
    lathe(bm, prof, seg=24)
    add_soil(0.18, 0.0, BASKET_TOP)
    return done(pid, bm, "paint", "basket")


BASKET_TOP = 0.29
SILK_STEMS = 8
SILK_LEAVES = 11


def silk_stem(j):
    az = j * 2.399963 + 0.5
    frac = j / (SILK_STEMS - 1)
    reach = 0.16 + 0.17 * ((j * 5) % SILK_STEMS) / (SILK_STEMS - 1)
    height = 0.72 + 0.26 * frac
    out = (math.cos(az), 0.0, math.sin(az))
    pts = []
    for i in range(6):
        s = i / 5
        r = 0.02 + reach * s ** 1.4
        pts.append((out[0] * r, BASKET_TOP - 0.01 + height * s - 0.06 * s * s, out[2] * r))
    return pts, az


def build_trunk_silk(pid):
    begin(pid)
    bm = bmesh.new()
    soil(bm, 0.18, BASKET_TOP - 0.005)
    for j in range(SILK_STEMS):
        pts, az = silk_stem(j)
        stem(bm, pts, 0.008, 0.004)
    return done(pid, bm, "wood", "basket", K.COLORS["wood"])


def build_leaves_silk(pid):
    rnd = random.Random(11)
    begin(pid)
    bm = bmesh.new()
    rows = [(0.0, 0.1, 0.0), (0.45, 1.0, 0.0), (0.8, 0.6, 0.0)]
    for j in range(SILK_STEMS):
        pts, az = silk_stem(j)
        out = (math.cos(az), 0.0, math.sin(az))
        side = (-math.sin(az), 0.0, math.cos(az))
        for k in range(SILK_LEAVES):
            s = 0.28 + 0.72 * k / (SILK_LEAVES - 1)
            p, tan = along(pts, s)
            sg = 1 if k % 2 else -1
            if k == SILK_LEAVES - 1:
                d = norm(add(mul(tan, 0.8), mul(out, 0.4)))
            else:
                d = norm(add(add(mul(tan, 0.35), mul(out, 0.5)), add(mul(side, 0.8 * sg), (0, 0.1, 0))))
            cleaf(bm, p, d, 0.15, 0.095, rows, bend=(0, -0.35 - rnd.uniform(0, 0.1), 0), fold=0.13,
                  twist=rnd.uniform(-0.5, 0.5), thick=0.003)
    return done(pid, bm, "leaf", "basket")


def build_pot_small(pid):
    begin(pid)
    bm = bmesh.new()
    lathe(bm, pot_profile(0.045, 0.063, 0.11, rim=0.008, wall=0.008), seg=20)
    add_soil(0.055, 0.0, SMALL_TOP)  # the inside floor of the small pot is its soil surface
    return done(pid, bm, "paint", "pot_small")


SMALL_TOP = 0.08


def build_leaves_pothos(pid):
    rnd = random.Random(5)
    begin(pid)
    bm = bmesh.new()
    heart = [(0.0, 0.12, 0.1), (0.28, 1.0, 0.0), (0.62, 0.65, 0.0)]
    # five short upright stems from the soil carry the mound leaves
    for i in range(5):
        az = i * 2.399963 + 0.4
        o = (math.cos(az), 0.0, math.sin(az))
        r0 = 0.012 + 0.006 * (i % 3)
        top = 0.05 + 0.012 * (i % 3)
        pts = [add(mul(o, r0), (0, SMALL_TOP - 0.006, 0)),
               add(mul(o, r0 + 0.012), (0, SMALL_TOP + top * 0.55, 0)),
               add(mul(o, r0 + 0.028), (0, SMALL_TOP + top, 0))]
        stem(bm, pts, 0.003, 0.002, seg=4)
        for k, (s, el) in enumerate(((0.55, 40), (1.0, 66), (1.0, 28))):
            if i * 3 + k >= 14:
                break
            p, tan = along(pts, s)
            a2 = az + (0.0 if k == 1 else (0.8 if k == 0 else -0.8))
            cleaf(bm, p, polar(a2, math.radians(el + rnd.uniform(-5, 5))), 0.105, 0.07, heart,
                  bend=(0, -0.3, 0), fold=0.12, twist=rnd.uniform(-0.4, 0.4), thick=0.003)
    for az in (0.6, 3.5, 5.2):
        # vine: starts in the soil, climbs over the rim and trails down the outside of the pot
        raw = [(0.035, 0.078), (0.055, 0.100), (0.066, 0.1175), (0.077, 0.105), (0.075, 0.090), (0.074, 0.072),
               (0.073, 0.055)]
        path = []
        for k, (rad, y) in enumerate(raw):
            a2 = az + 0.25 * k / 6
            path.append((rad * math.cos(a2), y, rad * math.sin(a2)))
        stem(bm, path, 0.0025, 0.0025, seg=4)
        for k in range(3, 7):
            p = path[k]
            a2 = az + 0.25 * k / 6
            sideways = (-math.sin(a2), 0.0, math.cos(a2))
            out = (math.cos(a2), 0.0, math.sin(a2))
            sg = 1 if k % 2 else -1
            d = norm(add(add(mul(sideways, 0.45 * sg), mul(out, 0.3)), (0, -0.85, 0)))
            cleaf(bm, p, d, 0.05, 0.04, [(0.0, 0.2, 0.1), (0.3, 1.0, 0.0), (0.65, 0.6, 0.0)],
                  fold=0.1, twist=rnd.uniform(-0.4, 0.4), thick=0.0025)
    return done(pid, bm, "leaf", "pot_small")


def build_leaves_succulent(pid):
    rnd = random.Random(9)
    begin(pid)
    bm = bmesh.new()
    y0 = SMALL_TOP - 0.004
    rows = [(0.0, 0.5, 0.0), (0.4, 1.0, 0.0), (0.8, 0.75, 0.0)]
    for ring, (n, el, ln, wd) in enumerate(((7, 14, 0.062, 0.036), (6, 42, 0.056, 0.034), (5, 68, 0.045, 0.03))):
        for i in range(n):
            az = i * 2 * math.pi / n + ring * 0.5
            # every leaf springs from the soil, the steeper rings closer to the centre
            rb = 0.010 - 0.003 * ring
            base = (rb * math.cos(az), y0, rb * math.sin(az))
            cleaf(bm, base, polar(az, math.radians(el + rnd.uniform(-4, 4))), ln, wd, rows,
                  bend=(0, 0.2 - 0.05 * ring, 0), fold=0.2, thick=0.008)
    cleaf(bm, (0, y0, 0), (0, 1, 0), 0.06, 0.022, rows, fold=0.1, thick=0.006)
    return done(pid, bm, "leaf", "pot_small")


# rugs -----------------------------------------------------------------------------------

RUG_W, RUG_D, RUG_H = 2.40, 1.70, 0.0145
RUG_BAND, RUG_LINE_IN, RUG_LINE = 0.09, 0.15, 0.02
RUND_R = 0.90


def ring_rect(bm, w, d, band, h):
    box(bm, 0, h / 2, -(d / 2 - band / 2), w, h, band, bevel=0)
    box(bm, 0, h / 2, d / 2 - band / 2, w, h, band, bevel=0)
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - band / 2), h / 2, 0, band, h, d - 2 * band, bevel=0)


def build_rug_border_rect(pid):
    bm = bmesh.new()
    ring_rect(bm, RUG_W, RUG_D, RUG_BAND, RUG_H)
    ring_rect(bm, RUG_W - 2 * RUG_LINE_IN, RUG_D - 2 * RUG_LINE_IN, RUG_LINE, RUG_H - 0.0015)
    return done(pid, bm, "trim", "rug_rect")


def build_rug_field_rect(pid):
    bm = bmesh.new()
    box(bm, 0, 0.005, 0, RUG_W - 0.008, 0.010, RUG_D - 0.008, bevel=0.003)
    return done(pid, bm, "fabric", "rug_rect")


def build_rug_border_round(pid):
    bm = bmesh.new()
    h = RUG_H
    lathe_loop(bm, [(RUND_R, 0), (RUND_R, h), (RUND_R - RUG_BAND, h), (RUND_R - RUG_BAND, 0)], seg=64)
    ri = RUND_R - RUG_LINE_IN
    lathe_loop(bm, [(ri, 0), (ri, h - 0.0015), (ri - RUG_LINE, h - 0.0015), (ri - RUG_LINE, 0)], seg=64)
    return done(pid, bm, "trim", "rug_round")


def build_rug_field_round(pid):
    bm = bmesh.new()
    lathe(bm, [(0, 0), (RUND_R - 0.004, 0), (RUND_R - 0.004, 0.010), (0, 0.010)], seg=64)
    return done(pid, bm, "fabric", "rug_round")


# prints ---------------------------------------------------------------------------------

OPEN_W, OPEN_H = 0.50, 0.70
MAT_W, MAT_H = 0.51, 0.71
MAT_Z0, MAT_Z1 = -0.004, 0.0104
ART_Z0, ART_Z1 = -0.0075, -0.0035


def build_frame_print_thin(pid):
    bm = bmesh.new()
    a, d = 0.015, 0.025
    W, H = OPEN_W + 2 * a, OPEN_H + 2 * a
    for sy in (0, 1):
        box(bm, 0, a / 2 + sy * (H - a), 0, W, a, d, bevel=0.002)
    for sx in (-1, 1):
        box(bm, sx * (W / 2 - a / 2), H / 2, 0, a, H - 2 * a, d, bevel=0.002)
    return done(pid, bm, "metal", "frame_thin", K.COLORS["black"])


BRASS_OUT, BRASS_IN = 0.04, 0.02


def build_frame_print_brass(pid):
    bm = bmesh.new()
    a, b, d, d2 = BRASS_OUT, BRASS_IN, 0.035, 0.024
    ow, oh = OPEN_W + 2 * (a + b), OPEN_H + 2 * (a + b)
    for sy in (0, 1):
        box(bm, 0, a / 2 + sy * (oh - a), 0, ow, a, d, bevel=0.003, seg=2)
    for sx in (-1, 1):
        box(bm, sx * (ow / 2 - a / 2), oh / 2, 0, a, oh - 2 * a, d, bevel=0.003, seg=2)
    iw = OPEN_W + 2 * b
    for sy in (0, 1):
        box(bm, 0, a + b / 2 + sy * (OPEN_H + b), 0, iw + 0.004, b, d2, bevel=0.002)
    for sx in (-1, 1):
        box(bm, sx * (OPEN_W / 2 + b / 2), a + b + OPEN_H / 2, 0, b, OPEN_H, d2, bevel=0.002)
    return done(pid, bm, "metal", "frame_brass", K.COLORS["brass"])


def build_mat_print(pid):
    bm = bmesh.new()
    box(bm, 0, MAT_H / 2, (MAT_Z0 + MAT_Z1) / 2, MAT_W, MAT_H, MAT_Z1 - MAT_Z0, bevel=0.001)
    return done(pid, bm, "paint", "mat", (0.93, 0.90, 0.82, 1))


def ink_prism(bm, pts, z0=ART_Z0, z1=ART_Z1):
    """Convex flat shape (x, y) points extruded from z0 to z1."""
    hull(bm, [(x, y, z) for x, y in pts for z in (z0, z1)])


def build_ink_1(pid):  # circle
    bm = bmesh.new()
    cx, cy, r = 0.10, 0.50, 0.075
    ink_prism(bm, [(cx + r * math.cos(2 * math.pi * i / 28), cy + r * math.sin(2 * math.pi * i / 28))
                   for i in range(28)])
    return done(pid, bm, "ink1", "mat")


def build_ink_2(pid):  # arch
    bm = bmesh.new()
    x0, x1, y0, y1 = -0.18, 0.04, 0.09, 0.32
    r = (x1 - x0) / 2
    pts = [(x0, y0), (x1, y0)] + [((x0 + x1) / 2 + r * math.cos(math.pi * i / 14), y1 + r * math.sin(math.pi * i / 14))
                                  for i in range(15)]
    ink_prism(bm, pts)
    return done(pid, bm, "ink2", "mat")


def build_ink_3(pid):  # three bars
    bm = bmesh.new()
    for x in (0.085, 0.13, 0.175):
        ink_prism(bm, [(x - 0.0125, 0.09), (x + 0.0125, 0.09), (x + 0.0125, 0.32), (x - 0.0125, 0.32)])
    return done(pid, bm, "ink3", "mat")


# books and vase -------------------------------------------------------------------------

BOOK_Z = 0.0


def book(bm_cover, bm_pages, cx, cz, y0, w, d, t, rot):
    """One book lying flat, spine toward -z. Covers into bm_cover, pages into bm_pages."""
    ca, sa = math.cos(rot), math.sin(rot)

    def put(bm, x, y, z, sx, sy, sz):
        res = bmesh.ops.create_cube(bm, size=1.0)
        for v in res["verts"]:
            lx, ly, lz = v.co.x * sx + x, v.co.y * sz + z, v.co.z * sy + y  # blender (x, depth, up)
            v.co.x = cx + lx * ca - ly * sa
            v.co.y = cz + lx * sa + ly * ca
            v.co.z = y0 + lz

    c = 0.004
    put(bm_cover, 0, c / 2, 0.004, w, c, d - 0.008)  # bottom board, behind the spine
    put(bm_cover, 0, t - c / 2, 0.004, w, c, d - 0.008)  # top board
    put(bm_cover, 0, t / 2, -d / 2 + 0.004, w, t, 0.008)  # spine, front
    put(bm_pages, 0, t / 2, -0.001, w - 0.01, t - 2 * c + 0.002, d - 0.014)


def build_books(which):
    def make(pid):
        cov, acc, pag = bmesh.new(), bmesh.new(), bmesh.new()
        book(cov, pag, 0.0, 0.0, 0.0, 0.30, 0.22, 0.04, 0.0)
        book(acc, pag, 0.01, 0.0, 0.04, 0.24, 0.18, 0.032, math.radians(7))
        book(cov, pag, -0.005, 0.005, 0.072, 0.19, 0.14, 0.028, math.radians(-5))
        if which == "main":
            acc.free()
            pag.free()
            return done(pid, cov, "paint", "books")
        if which == "accent":
            cov.free()
            pag.free()
            return done(pid, acc, "accent", "books")
        cov.free()
        acc.free()
        return done(pid, pag, "pages", "books")
    return make


def build_vase(pid):
    bm = bmesh.new()
    prof = [(0, 0), (0.045, 0), (0.06, 0.04), (0.068, 0.11), (0.058, 0.19), (0.032, 0.245), (0.028, 0.265),
            (0.04, 0.29), (0.03, 0.29), (0.022, 0.265), (0, 0.265)]
    lathe(bm, prof, seg=24)
    ob = done(pid, bm, "vase", "books")
    cx, y0, cz = NATURAL[pid]
    NATURAL[pid] = (0.045, 0.100, 0.0)  # stands on the top book, a little off centre
    return ob


# piece table: id -> (builder, kind, slot, price, {socket name: child id}) --------------------

PIECES = [
    ("stem_floor_brass", build_stem_floor_brass, "lamp", "metal", 70, {"ShadeSocket": "shade_floor_drum"}),
    ("shade_floor_drum", build_shade_floor_drum, "lamp", "shade", 40, {}),
    ("base_arc", build_base_arc, "lamp", "stone", 60, {"ArcSocket": "stem_arc"}),
    ("stem_arc", build_stem_arc, "lamp", "metal", 110, {"ShadeSocket": "shade_arc_dome"}),
    ("shade_arc_dome", build_shade_arc_dome, "lamp", "shade", 50, {}),
    ("base_lamp_ceramic", build_base_lamp_ceramic, "lamp", "paint", 75, {"ShadeSocket": "shade_table"}),
    ("shade_table", build_shade_table, "lamp", "shade", 35, {}),
    ("sconce_bracket", build_sconce_bracket, "lamp", "metal", 70, {"ShadeSocket": "sconce_shade"}),
    ("sconce_shade", build_sconce_shade, "lamp", "shade", 40, {}),
    ("bar_hollywood", build_bar_hollywood, "lamp", "metal", 90, {"BulbSocket": "bar_bulbs"}),
    ("bar_bulbs", build_bar_bulbs, "lamp", "bulb", 60, {}),
    ("pot_floor_round", build_pot_floor_round, "decor", "paint", 40,
     {"TrunkSocket": "trunk_fiddle", "LeafSocket": "leaves_fiddle", "BladeSocket": "blades_snake"}),
    ("trunk_fiddle", build_trunk_fiddle, "decor", "wood", 30, {}),
    ("leaves_fiddle", build_leaves_fiddle, "decor", "leaf", 110, {}),
    ("blades_snake", build_blades_snake, "decor", "leaf", 80, {}),
    ("pot_basket", build_pot_basket, "decor", "paint", 30, {"TrunkSocket": "trunk_silk", "LeafSocket": "leaves_silk"}),
    ("trunk_silk", build_trunk_silk, "decor", "wood", 20, {}),
    ("leaves_silk", build_leaves_silk, "decor", "leaf", 50, {}),
    ("pot_small", build_pot_small, "decor", "paint", 15,
     {"LeafSocket": "leaves_pothos", "SucculentSocket": "leaves_succulent"}),
    ("leaves_pothos", build_leaves_pothos, "decor", "leaf", 35, {}),
    ("leaves_succulent", build_leaves_succulent, "decor", "leaf", 30, {}),
    ("rug_border_rect", build_rug_border_rect, "decor", "trim", 80, {"FieldSocket": "rug_field_rect"}),
    ("rug_field_rect", build_rug_field_rect, "decor", "fabric", 220, {}),
    ("rug_border_round", build_rug_border_round, "decor", "trim", 70, {"FieldSocket": "rug_field_round"}),
    ("rug_field_round", build_rug_field_round, "decor", "fabric", 180, {}),
    ("frame_print_brass", build_frame_print_brass, "decor", "metal", 90, {"MatSocket": "mat_print"}),
    ("frame_print_thin", build_frame_print_thin, "decor", "metal", 50, {"MatSocket": "mat_print"}),
    ("mat_print", build_mat_print, "decor", "paint", 30,
     {"Ink1Socket": "ink_print_1", "Ink2Socket": "ink_print_2", "Ink3Socket": "ink_print_3"}),
    ("ink_print_1", build_ink_1, "decor", "ink1", 15, {}),
    ("ink_print_2", build_ink_2, "decor", "ink2", 15, {}),
    ("ink_print_3", build_ink_3, "decor", "ink3", 15, {}),
    ("books_main", build_books("main"), "decor", "paint", 25,
     {"AccentSocket": "book_accent", "PagesSocket": "books_pages", "VaseSocket": "vase_neutral"}),
    ("book_accent", build_books("accent"), "decor", "accent", 10, {}),
    ("books_pages", build_books("pages"), "decor", "pages", 10, {}),
    ("vase_neutral", build_vase, "decor", "vase", 30, {}),
]
BY_ID = {p[0]: p for p in PIECES}

# mat bottom inside each frame (y); the mat sits 5 mm behind the opening edge so it tucks under the bars
MAT_Y = {"frame_print_thin": 0.015 - 0.005,
         "frame_print_brass": BRASS_OUT + BRASS_IN - 0.005}


def manual_sockets():
    cz = NATURAL["mat_print"][2]
    return {(f, "MatSocket"): (0.0, y, cz) for f, y in MAT_Y.items()}


def sockets_for(pid):
    """Sockets computed from the geometry: child natural minus parent natural (same group)."""
    out = {}
    man = manual_sockets()
    for name, child in BY_ID[pid][5].items():
        if (pid, name) in man:
            out[name] = man[(pid, name)]
        else:
            out[name] = sub(NATURAL[child], NATURAL[pid])
    return out


def bbox_size(ob):
    xs, ys, zs = zip(*[v.co[:] for v in ob.data.vertices])
    return max(xs) - min(xs), max(zs) - min(zs), max(ys) - min(ys)  # roblox x, y, z


def r3(n):
    n = round(n + 1e-9, 3)
    return "0" if n == 0 else ("%.3f" % n).rstrip("0").rstrip(".")


def emit():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = {}
    for pid, fn, kind, slot, price, socks in PIECES:
        objs[pid] = fn(pid)
    lines = []
    for pid, fn, kind, slot, price, socks in PIECES:
        sx, sy, sz = bbox_size(objs[pid])
        v = "v(%s, %s, %s)" % (r3(sx), r3(sy), r3(sz))
        sk = sockets_for(pid)
        if sk:
            body = "{\n" + "".join("\t\t%s = v(%s, %s, %s),\n" % (n, r3(p[0]), r3(p[1]), r3(p[2]))
                                   for n, p in sk.items()) + "\t}"
        else:
            body = "{}"
        lines.append('\tdecor("%s", "%s", %s, %s, "%s", %d),' % (pid, kind, v, body, slot, price))
    print("EMIT BEGIN")
    print("\n".join(lines))
    print("EMIT END")


# checks and export ----------------------------------------------------------------------

# smooth shading (crease angle in degrees) for the rounded pieces; every other piece stays flat shaded
SMOOTH = {
    "stem_floor_brass": 50,
    "shade_floor_drum": 50,
    "shade_arc_dome": 50,
    "shade_table": 50,
    "sconce_shade": 50,
    "sconce_bracket": 50,
    "base_lamp_ceramic": 50,
    "stem_arc": 50,
    "pot_floor_round": 50,
    "pot_basket": 50,
    "pot_small": 50,
    "vase_neutral": 50,
    "bar_bulbs": 50,
    "bar_hollywood": 50,
    "trunk_fiddle": 50,
    "trunk_silk": 50,
}


def own(spec):
    return [p for p in spec["pieces"] if p.get("family") == FAMILY]


def build_all():
    spec = K.load_spec()
    out = {}
    for p in own(spec):
        ob = BY_ID[p["id"]][1](p["id"])
        ob.name = p["id"]
        if p["id"] in SMOOTH:
            K.smooth_by_angle(ob, SMOOTH[p["id"]])
        out[p["id"]] = ob
    return spec, out


def socket_check(spec):
    by_id = {p["id"]: p for p in spec["pieces"]}
    man = manual_sockets()
    bad = []
    for item in spec["catalog"]:
        for i, part in enumerate(item["parts"]):
            if i == 0 or "to" not in part:
                continue
            parent = item["parts"][part["to"] - 1]["piece"]
            child = part["piece"]
            if child not in NATURAL or parent not in NATURAL:
                continue
            s = by_id[parent]["sockets"][part["socket"]]
            got = (s["x"], s["y"], s["z"])
            key = (parent, part["socket"])
            want = man[key] if key in man else sub(NATURAL[child], NATURAL[parent])
            if GROUP[child] != GROUP[parent] and key not in man:
                bad.append("%s: %s to %s cross groups" % (item["id"], child, parent))
                continue
            if max(abs(a - b) for a, b in zip(got, want)) > 0.003:
                bad.append("%s %s.%s: socket (%.3f, %.3f, %.3f) want (%.3f, %.3f, %.3f)" % (
                    item["id"], parent, part["socket"], *got, *want))
    return bad


def main(out_root):
    folder = os.path.join(out_root, "decor")
    os.makedirs(folder, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = K.load_spec()
    failed = False
    for p in own(spec):
        ob = BY_ID[p["id"]][1](p["id"])
        ob.name = p["id"]
        if p["id"] in SMOOTH:
            K.smooth_by_angle(ob, SMOOTH[p["id"]])
        problems = K.check_piece(ob, p)
        mats = [m.name.split(".")[0] for m in ob.data.materials]
        if mats != [p["slot"]]:
            problems.append("material %s want %s" % (mats, p["slot"]))
        if problems:
            failed = True
            print("PIECE FAIL", p["id"], problems)
        K.export_one(ob, os.path.join(folder, p["id"] + ".fbx"), smooth=p["id"] in SMOOTH)
        mat = ob.data.materials[0]
        bpy.data.objects.remove(ob)
        bpy.data.materials.remove(mat)
    ids = {p["id"] for p in own(spec)}
    for pid, *_ in PIECES:
        if pid not in ids:
            failed = True
            print("PIECE MISSING in Pieces.luau", pid)
    for line in socket_check(spec):
        failed = True
        print("SOCKET FAIL", line)
    for line in plant_check():
        failed = True
        print("ATTACH FAIL", line)
    print("DECOR PIECES", "FAILED" if failed else "OK")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if argv and argv[0] == "emit":
        emit()
    else:
        main(argv[0] if argv else os.path.join(HERE, "..", "out"))
