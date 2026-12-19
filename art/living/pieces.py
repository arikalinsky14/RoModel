"""Living room piece kit (phase 4 task 10): seat kit, armoire, tables, media console and bookshelf.

Run: bash scripts/blender.sh --background --python art/living/pieces.py -- art/out
Builds the pieces of family "living" from art/out/pieces.json (sizes and sockets come from
src/shared/furniture/Pieces.luau, never hard-coded here) and exports one FBX per piece to
art/out/living/. Reuses the helpers of the cabinet, kitchen and bath kits. Geometry is written in the
Roblox frame (x right, y up, z back, front = -z) in the coordinates of the finished item, then each
piece is re-centred (x and z centred, bottom at y 0). The natural centre it had in the item is kept
in NATURAL and checked against the socket chain of every catalog item that uses it, so a socket
typo in Pieces.luau fails the run. Colours here are only defaults; swatches decide the real ones.
Soft shapes (cushions, rolled arms) are boxes with big bevels, no more than 3 segments.
"""
import bpy
import bmesh
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
import importlib.util  # noqa: E402


def _load(name, rel):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, rel))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


KK = _load("kitchen_pieces", "../kitchen/pieces.py")
K = KK.K
box, cyl, to_bl = K.box, KK.cyl, KK.to_bl

FAMILY = "living"
K.COLORS.update({
    "fabric": (0.62, 0.58, 0.50, 1),
    "travertine": (0.85, 0.79, 0.69, 1),
})
SLOT_COLOR = {"fabric": "fabric", "wood": "wood", "paint": "paint", "metal": "black", "stone": "travertine"}

NATURAL = {}  # piece id -> (cx or None, ybottom, cz) in the finished item frame

AW = 0.19  # track arm width
FOOT = 0.12  # track sofa foot height


# helpers --------------------------------------------------------------------------------

def soft(bm, cx, cy, cz, sx, sy, sz, r=0.03, seg=2, lean=0.0):
    """Rounded box centred at (cx, cy, cz), Roblox frame. lean shifts the top back (+z) by that much."""
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    for v in verts:
        up = v.co.x * 0 + (v.co.z + 0.5)  # 0 at the bottom, 1 at the top (Blender z is Roblox y)
        v.co.x = v.co.x * sx + cx
        v.co.y = v.co.y * sz + cz + lean * up
        v.co.z = v.co.z * sy + cy
    b = min(r, min(sx, sy, sz) * 0.4)
    if b > 0.0003:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=b, segments=seg, profile=0.5, affect="EDGES")
    return verts


def hull(bm, pts):
    """Convex solid through points given in the Roblox frame (tapered or splayed legs)."""
    vs = [bm.verts.new(to_bl(*p)) for p in pts]
    bmesh.ops.convex_hull(bm, input=vs, use_existing_faces=False)


def hullb(bm, pts, r=0.03, seg=2):
    """Bevelled convex solid through points in the Roblox frame (coplanar hull faces merged first)."""
    vs = [bm.verts.new(to_bl(*p)) for p in pts]
    res = bmesh.ops.convex_hull(bm, input=vs, use_existing_faces=False)
    geom = [g for g in res["geom"]]
    faces = [g for g in geom if isinstance(g, bmesh.types.BMFace)]
    edges = [g for g in geom if isinstance(g, bmesh.types.BMEdge)]
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(0.5), verts=vs, edges=edges)
    edges = list({e for v in vs if v.is_valid for e in v.link_edges})
    bmesh.ops.bevel(bm, geom=edges, offset=r, segments=seg, profile=0.5, affect="EDGES")


def post(bm, bx, bz, w_bot, tx, tz, w_top, y0, y1):
    """Square leg from a bottom centre (bx, y0, bz) to a top centre (tx, y1, tz)."""
    pts = []
    for y, x, z, w in ((y0, bx, bz, w_bot), (y1, tx, tz, w_top)):
        for sx in (-1, 1):
            for sz in (-1, 1):
                pts.append((x + sx * w / 2, y, z + sz * w / 2))
    hull(bm, pts)


def lathe(bm, profile, seg=32):
    """Solid of revolution about the y axis from (radius, y) points, bottom first. Radius 0 ends cap."""
    rows = []
    for r, y in profile:
        if r <= 1e-6:
            rows.append([bm.verts.new(to_bl(0, y, 0))])
        else:
            rows.append([bm.verts.new(to_bl(r * math.cos(2 * math.pi * i / seg), y,
                                            r * math.sin(2 * math.pi * i / seg))) for i in range(seg)])
    for a, b in zip(rows, rows[1:]):
        for i in range(seg):
            j = (i + 1) % seg
            if len(a) == 1:
                bm.faces.new((a[0], b[j], b[i]))
            elif len(b) == 1:
                bm.faces.new((a[i], a[j], b[0]))
            else:
                bm.faces.new((a[i], a[j], b[j], b[i]))


def done(spec, bm, slot, color=None):
    """Re-centre (x, z centred, bottom at 0), remember the natural centre, make the object."""
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]  # Roblox z
    zs = [v.co.z for v in bm.verts]  # Roblox y
    cx, cz, y0 = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)
    NATURAL[spec["id"]] = (cx, y0, cz)
    for v in bm.verts:
        v.co.x -= cx
        v.co.y -= cz
        v.co.z -= y0
    return K.finish(spec["id"], bm, slot, color or K.COLORS[SLOT_COLOR[slot]])


# track sofa and loveseat ----------------------------------------------------------------

def build_frame_sofa(spec):
    W = spec["size"]["x"]
    bm = bmesh.new()
    soft(bm, 0, 0.065, 0, W - 0.40, 0.13, 0.66, r=0.01, seg=1)  # set-back plinth, bottom at the floor
    soft(bm, 0, 0.21, 0, W - AW * 2 + 0.04, 0.18, 0.92, r=0.03, seg=2)  # deck, tucked 2 cm into each arm
    # back: a centre panel between the arms and an end block behind each arm. The end blocks stand
    # straight up from the arm's back face (z 0.255) to the arm top (y 0.63), then lean like the panel.
    soft(bm, 0, 0.47, 0.32, W - AW * 2 + 0.06, 0.70, 0.20, r=0.05, seg=3, lean=0.04)  # z 0.22 to 0.46
    for sx in (-1, 1):
        x0, x1 = sx * (W / 2 - AW), sx * W / 2
        pts = []
        for x in (x0, x1):
            for y, z in ((0.12, 0.255), (0.63, 0.255), (0.82, 0.30), (0.82, 0.46), (0.12, 0.42)):
                pts.append((x, y, z))
        hullb(bm, pts, r=0.03, seg=2)
    return done(spec, bm, "fabric")


def build_cushion_sofa(spec):
    n = 3 if spec["id"].endswith("3") else 2
    total = spec["size"]["x"]
    gap = 0.01
    w = (total - (n - 1) * gap) / n
    bm = bmesh.new()
    for i in range(n):
        cx = -total / 2 + w / 2 + i * (w + gap)
        # seat stops at z 0.005 so the back cushion (z 0.010 to 0.23, standing on the deck) never cuts into it
        soft(bm, cx, 0.30 + 0.09, -0.2325, w, 0.18, 0.475, r=0.045, seg=3)  # seat, z -0.47 to 0.005
        soft(bm, cx, 0.55, 0.1203, w, 0.50, 0.22, r=0.05, seg=3, lean=0.0286)  # back, y 0.30 to 0.80
    return done(spec, bm, "fabric")


def build_arm_track(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.255, 0, AW, 0.51, 0.72, r=0.035, seg=2)
    return done(spec, bm, "fabric")


def build_leg_pair(spec):
    bm = bmesh.new()
    for z in (-0.38, 0.38):
        post(bm, 0, z, 0.05, 0, z, 0.07, 0.0, FOOT)
    return done(spec, bm, "wood")


# floral overstuffed sofa ----------------------------------------------------------------

def build_frame_overstuffed(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.11, 0, 2.20, 0.22, 1.00, r=0.03, seg=2)  # skirt to the floor
    soft(bm, 0, 0.27, 0, 1.68 + 0.008, 0.14, 1.00, r=0.03, seg=2)  # deck, top y 0.34
    soft(bm, 0, 0.56, 0.40, 2.20, 0.72, 0.20, r=0.07, seg=3)  # back, z 0.30 to 0.50
    return done(spec, bm, "fabric")


def build_cushion_overstuffed(spec):
    total, n, gap = spec["size"]["x"], 3, 0.01
    w = (total - (n - 1) * gap) / n
    bm = bmesh.new()
    for i in range(n):
        cx = -total / 2 + w / 2 + i * (w + gap)
        soft(bm, cx, 0.34 + 0.10, -0.10, w, 0.20, 0.80, r=0.07, seg=3)
        soft(bm, cx, 0.68, 0.17, w, 0.44, 0.26, r=0.08, seg=3)  # back, z 0.04 to 0.30, top y 0.90
    return done(spec, bm, "fabric")


def build_arm_rolled(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.165, 0, 0.26, 0.33, 0.78, r=0.03, seg=2)  # 1 cm shorter than the roll, no coplanar caps
    cyl(bm, 0, 0.33, 0, 0.13, 0.80, seg=18, axis="depth")  # the roll along the top
    return done(spec, bm, "fabric")


# lounge armchair ------------------------------------------------------------------------

def build_leg_lounge(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 0.36, sz * 0.37, 0.04, sx * 0.27, sz * 0.28, 0.05, 0.0, 0.22)
    soft(bm, 0, 0.205, 0, 0.60, 0.03, 0.62, r=0.006, seg=1)  # plate the frame sits on
    K_ = K.finish(spec["id"], bm, "wood", K.COLORS["wood"])
    return K_


def build_frame_lounge(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.07, -0.045, 0.66, 0.14, 0.69, r=0.03, seg=2)  # deck, z -0.39 to 0.30
    soft(bm, 0, 0.37, 0.225, 0.66, 0.54, 0.17, r=0.04, seg=3, lean=0.08)  # shell back, y 0.10 to 0.64
    # frame local y 0 is world 0.22, so the bottom here is already 0
    return done(spec, bm, "fabric")


def build_cushion_lounge(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.05, -0.115, 0.62, 0.10, 0.53, r=0.03, seg=3)  # seat z -0.38 to 0.15
    soft(bm, 0, 0.24, 0.092, 0.62, 0.40, 0.12, r=0.035, seg=3, lean=0.059)  # back y 0.04 to 0.44
    return done(spec, bm, "fabric")


def build_arm_slim(spec):
    bm = bmesh.new()
    box(bm, 0, 0.38, 0, 0.05, 0.04, 0.50, bevel=0.01, seg=2)
    post(bm, 0, -0.225, 0.04, 0, -0.225, 0.04, 0.0, 0.37)
    return done(spec, bm, "wood")


# oak recliner ---------------------------------------------------------------------------

def build_frame_recliner(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.11, 0, 0.92, 0.22, 0.95, r=0.02, seg=2)  # base
    for sx in (-1, 1):  # back uprights: front face straight (z 0.20) up to the arm top, then leaning
        pts = []
        for x in (0.365, 0.46):
            for y, z in ((0.20, 0.20), (0.70, 0.20), (1.05, 0.29), (1.05, 0.475), (0.20, 0.395)):
                pts.append((sx * x, y, z))
        hullb(bm, pts, r=0.03, seg=2)
    soft(bm, 0, 0.985, 0.395, 0.84, 0.11, 0.14, r=0.03, seg=2)  # top rail between the posts, behind the head
    soft(bm, 0, 0.625, 0.325, 0.74, 0.81, 0.14, r=0.01, seg=1, lean=0.08)  # board behind the cushion
    return done(spec, bm, "wood")


def build_cushion_recliner(spec):
    bm = bmesh.new()
    CW = 0.51  # clear of the arms (inner face at 0.26)
    soft(bm, 0, 0.08, -0.385, CW, 0.16, 0.17, r=0.05, seg=3)  # footrest pad, folded
    soft(bm, 0, 0.10, -0.045, CW, 0.20, 0.53, r=0.05, seg=3)  # seat
    soft(bm, 0, 0.48, 0.131, CW, 0.60, 0.26, r=0.07, seg=3, lean=0.06)  # back, under the head
    soft(bm, 0, 0.65, 0.162, 0.72, 0.30, 0.26, r=0.07, seg=3, lean=0.029)  # wide head above the arms
    return done(spec, bm, "fabric")


def build_arm_recliner(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.22, 0, 0.20, 0.44, 0.52, r=0.05, seg=3)
    return done(spec, bm, "fabric")


# armoire --------------------------------------------------------------------------------

def leaf(bm, cx, y0, w, h, t, rail, raised=True):
    box(bm, cx - (w / 2 - rail / 2), y0 + h / 2, 0, rail, h, t, bevel=0.0018)
    box(bm, cx + (w / 2 - rail / 2), y0 + h / 2, 0, rail, h, t, bevel=0.0018)
    iw = w - 2 * rail
    box(bm, cx, y0 + rail / 2, 0, iw + 0.002, rail, t, bevel=0.0018)
    box(bm, cx, y0 + h - rail / 2, 0, iw + 0.002, rail, t, bevel=0.0018)
    ow, oh = iw + 0.004, h - 2 * rail + 0.004
    box(bm, cx, y0 + h / 2, t / 2 - 0.0035, ow, oh, 0.007, bevel=0.0005)
    K.frustum(bm, cx, y0 + h / 2, -0.002, -0.0085, ow - 0.002, oh - 0.002, 0.016)


def build_frame_armoire(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    t = 0.03
    bm = bmesh.new()
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - t / 2), h / 2, 0, t, h, d, bevel=0.003, seg=1)
    inner = w - 2 * t + 0.002
    box(bm, 0, h / 2, d / 2 - 0.007, inner, h, 0.014, bevel=0.001)
    box(bm, 0, 0.05, -d / 2 + 0.03, inner, 0.10, 0.03, bevel=0.002)  # plinth board
    box(bm, 0, 0.115, 0, inner, 0.03, d - 0.02, bevel=0.002)
    box(bm, 0, 0.785, 0, inner, 0.03, d - 0.02, bevel=0.002)  # shelf between drawers and doors
    box(bm, 0, h - 0.015, 0, inner, 0.03, d - 0.02, bevel=0.002)
    return done(spec, bm, "wood")


def build_doors_armoire(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    half = w / 2 - 0.002
    bm = bmesh.new()
    for sx in (-1, 1):
        leaf(bm, sx * (half / 2 + 0.002), 0.0, half, h, t, 0.075)
    return done(spec, bm, "wood")


def build_drawers_armoire(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    hh = (h - 0.004) / 2
    bm = bmesh.new()
    for y0 in (0.0, hh + 0.004):
        leaf(bm, 0, y0, w, hh, t, 0.06)
    return done(spec, bm, "wood")


def build_crown_armoire(spec):
    bm = bmesh.new()
    box(bm, 0, 0.02, 0, 1.14, 0.04, 0.60, bevel=0.006, seg=2)
    box(bm, 0, 0.06, 0, 1.18, 0.04, 0.64, bevel=0.008, seg=2)
    return done(spec, bm, "wood")


# tables ---------------------------------------------------------------------------------

def build_base_coffee_oak(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(bm, sx * 0.55 + -sx * 0.03, 0.20, sz * 0.30 - sz * 0.03, 0.06, 0.40, 0.06, bevel=0.006, seg=2)
    for sz in (-1, 1):
        box(bm, 0, 0.36, sz * 0.285, 1.04, 0.07, 0.03, bevel=0.004, seg=1)
    for sx in (-1, 1):
        box(bm, sx * 0.535, 0.36, 0, 0.03, 0.07, 0.54, bevel=0.004, seg=1)
    box(bm, 0, 0.115, 0, 1.04, 0.03, 0.54, bevel=0.005, seg=1)  # lower shelf
    return done(spec, bm, "wood")


def build_top_coffee_oak(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.02, 0, 1.10, 0.04, 0.60, r=0.014, seg=2)
    return done(spec, bm, "wood")


def build_base_coffee_frame(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(bm, sx * 0.535, 0.17, sz * 0.285, 0.03, 0.34, 0.03, bevel=0.003, seg=1)
    for sz in (-1, 1):
        box(bm, 0, 0.365, sz * 0.285, 1.04, 0.06, 0.03, bevel=0.003, seg=1)
    for sx in (-1, 1):
        box(bm, sx * 0.535, 0.365, 0, 0.03, 0.06, 0.60, bevel=0.003, seg=1)
    return done(spec, bm, "metal")


def build_top_coffee_rect(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.015, 0, 1.06, 0.03, 0.56, r=0.01, seg=2)
    return done(spec, bm, "wood")


def build_base_coffee_drum(spec):
    bm = bmesh.new()
    prof = [(0, 0.0), (0.38, 0.0), (0.40, 0.02), (0.40, 0.05), (0.34, 0.11), (0.33, 0.14), (0.33, 0.22),
            (0.34, 0.25), (0.40, 0.31), (0.40, 0.34), (0.39, 0.36), (0, 0.36)]
    lathe(bm, prof, seg=48)
    return done(spec, bm, "stone")


def build_top_coffee_round(spec):
    bm = bmesh.new()
    lathe(bm, [(0, 0.0), (0.38, 0.0), (0.40, 0.012), (0.40, 0.03), (0.39, 0.04), (0, 0.04)], seg=48)
    return done(spec, bm, "stone")


def build_base_side(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 0.19, sz * 0.19, 0.025, sx * 0.21, sz * 0.21, 0.04, 0.0, 0.47)
    for sz in (-1, 1):
        box(bm, 0, 0.435, sz * 0.205, 0.40, 0.06, 0.02, bevel=0.003, seg=1)
    for sx in (-1, 1):
        box(bm, sx * 0.205, 0.435, 0, 0.02, 0.06, 0.40, bevel=0.003, seg=1)
    return done(spec, bm, "wood")


def build_top_side(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.015, 0, 0.46, 0.03, 0.46, r=0.01, seg=2)
    return done(spec, bm, "wood")


# media console --------------------------------------------------------------------------

def build_leg_console(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 0.78, sz * 0.19, 0.04, sx * 0.74, sz * 0.17, 0.06, 0.0, 0.16)
    return done(spec, bm, "wood")


def build_frame_console(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    t = 0.02
    bm = bmesh.new()
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - t / 2), (h - t) / 2, 0, t, h - t, d, bevel=0.003, seg=1)  # stop under the top
    inner = w - 2 * t + 0.002
    box(bm, 0, h / 2, d / 2 - 0.006, inner, h - 0.004, 0.012, bevel=0.001)
    box(bm, 0, t / 2, 0, inner, t, d - 0.01, bevel=0.002)
    box(bm, 0, h - t / 2, 0, w, t, d, bevel=0.004, seg=2)
    for sx in (-1, 1):
        box(bm, sx * 0.255, h / 2, 0, 0.018, h - 0.02, d - 0.02, bevel=0.002)
    box(bm, 0, 0.23, 0, 0.49, 0.018, d - 0.02, bevel=0.002)  # shelf in the open bay
    return done(spec, bm, "paint")


def build_doors_console(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        box(bm, sx * 0.5225, 0.21, 0.003, 0.515, 0.42, 0.014, bevel=0.004, seg=2)
        box(bm, sx * 0.31, 0.21, -0.007, 0.012, 0.24, 0.006, bevel=0.002)  # pull strip on the inner edge
    return done(spec, bm, "paint")


# bookshelf ------------------------------------------------------------------------------

def build_frame_bookshelf(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    t = 0.02
    bm = bmesh.new()
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - t / 2), (h - 0.03) / 2, 0, t, h - 0.03, d, bevel=0.003, seg=1)  # under the top
    inner = w - 2 * t + 0.002
    box(bm, 0, 0.9, d / 2 - 0.006, inner, 1.70, 0.012, bevel=0.001)
    box(bm, 0, 0.04, -d / 2 + 0.03, inner, 0.08, 0.02, bevel=0.002)  # kick plate
    box(bm, 0, 0.09, -0.01, inner, 0.02, d - 0.03, bevel=0.002)
    box(bm, 0, h - 0.015, 0, w, 0.03, d, bevel=0.004, seg=2)
    return done(spec, bm, "paint")


def build_shelves_bookshelf(spec):
    bm = bmesh.new()
    for k in range(4):
        box(bm, 0, 0.0125 + k * 0.36, 0, 0.76, 0.025, 0.30, bevel=0.003, seg=1)
    return done(spec, bm, "wood")


BUILDERS = {
    "frame_sofa3": build_frame_sofa, "frame_sofa2": build_frame_sofa,
    "cushion_sofa3": build_cushion_sofa, "cushion_sofa2": build_cushion_sofa,
    "arm_track": build_arm_track, "leg_pair_track": build_leg_pair,
    "frame_overstuffed": build_frame_overstuffed, "cushion_overstuffed": build_cushion_overstuffed,
    "arm_rolled": build_arm_rolled,
    "leg_lounge": build_leg_lounge, "frame_lounge": build_frame_lounge,
    "cushion_lounge": build_cushion_lounge, "arm_slim": build_arm_slim,
    "frame_recliner": build_frame_recliner, "cushion_recliner": build_cushion_recliner,
    "arm_recliner": build_arm_recliner,
    "frame_armoire": build_frame_armoire, "doors_armoire": build_doors_armoire,
    "drawers_armoire": build_drawers_armoire, "crown_armoire": build_crown_armoire,
    "base_coffee_oak": build_base_coffee_oak, "top_coffee_oak": build_top_coffee_oak,
    "base_coffee_frame": build_base_coffee_frame, "top_coffee_rect": build_top_coffee_rect,
    "base_coffee_drum": build_base_coffee_drum, "top_coffee_round": build_top_coffee_round,
    "base_side": build_base_side, "top_side": build_top_side,
    "leg_console": build_leg_console, "frame_console": build_frame_console,
    "doors_console": build_doors_console,
    "frame_bookshelf": build_frame_bookshelf, "shelves_bookshelf": build_shelves_bookshelf,
}

# Pieces drawn in item coordinates (x and z), so the geometry itself says where the socket must put them.
ITEM_COORDS = ("cushion_sofa3", "cushion_sofa2", "cushion_overstuffed", "cushion_lounge", "cushion_recliner")


# smooth shading (crease angle in degrees) for the rounded pieces; every other piece stays flat shaded
SMOOTH = {
    "cushion_sofa3": 50,
    "cushion_sofa2": 50,
    "cushion_overstuffed": 50,
    "cushion_lounge": 50,
    "cushion_recliner": 50,
    "arm_rolled": 50,
    "arm_recliner": 50,
    "arm_slim": 50,
    "arm_track": 50,
    "base_coffee_drum": 50,
    "top_coffee_round": 50,
    "top_coffee_oak": 50,
    "top_coffee_rect": 50,
    "top_side": 50,
}


def own(spec):
    return [p for p in spec["pieces"] if p.get("family") == FAMILY]


def build_all():
    spec = K.load_spec()
    out = {}
    for p in own(spec):
        ob = BUILDERS[p["id"]](p)
        ob.name = p["id"]
        if p["id"] in SMOOTH:
            K.smooth_by_angle(ob, SMOOTH[p["id"]])
        out[p["id"]] = ob
    return spec, out


def socket_check(spec):
    """For pieces drawn in item coordinates, the socket chain must land on the drawn x and z."""
    by_id = {p["id"]: p for p in spec["pieces"]}
    bad = []
    for item in spec["catalog"]:
        world = []
        for i, part in enumerate(item["parts"]):
            if i == 0:
                pos = (0.0, 0.0, 0.0)
            elif "to" not in part:
                pos = (0.0, 0.0, 0.0)  # placed with "at", not a socket chain; nothing to check
            else:
                s = by_id[item["parts"][part["to"] - 1]["piece"]]["sockets"][part["socket"]]
                b = world[part["to"] - 1]
                pos = (b[0] + s["x"], b[1] + s["y"], b[2] + s["z"])
            world.append(pos)
            pid = part["piece"]
            if pid in ITEM_COORDS:
                cx, _, cz = NATURAL[pid]
                if abs(pos[0] - cx) > 0.003 or abs(pos[2] - cz) > 0.003:
                    bad.append("%s %s: socket x %.3f z %.3f, drawn x %.3f z %.3f" % (
                        item["id"], pid, pos[0], pos[2], cx, cz))
    return bad


def main(out_root):
    folder = os.path.join(out_root, "living")
    os.makedirs(folder, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = K.load_spec()
    failed = False
    for p in own(spec):
        ob = BUILDERS[p["id"]](p)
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
    for pid in ITEM_COORDS:
        print("NATURAL", pid, tuple(round(q, 4) for q in NATURAL[pid]))
    for line in socket_check(spec):
        failed = True
        print("SOCKET FAIL", line)
    print("LIVING PIECES", "FAILED" if failed else "OK")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(argv[0] if argv else os.path.join(HERE, "..", "out"))
