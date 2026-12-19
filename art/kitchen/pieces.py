"""Kitchen piece kit (phase 4 task 8): sink base, wall cabinet, slab door, pantry and appliances.

Run: bash scripts/blender.sh --background --python art/kitchen/pieces.py -- art/out
Builds the pieces of family "kitchen" and "appliance" from art/out/pieces.json (sizes and sockets come
from src/shared/furniture/Pieces.luau, never hard-coded here) and exports one FBX per piece to
art/out/kitchen/. Reuses the helpers of the cabinet kit. Geometry is written in the Roblox frame
(x right, y up, z back, front = -z) exactly like art/cabinet/pieces.py. Colours here are only the
default of each slot; the catalog swatches decide the real ones.
"""
import bpy
import bmesh
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
import importlib.util  # noqa: E402

_spec = importlib.util.spec_from_file_location("cabinet_pieces", os.path.join(HERE, "..", "cabinet", "pieces.py"))
K = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(K)
from mathutils import Vector  # noqa: E402

FAMILIES = ("kitchen", "appliance")
box = K.box

K.COLORS.update({
    "steel": (0.72, 0.74, 0.76, 1),
    "almond": (0.91, 0.87, 0.78, 1),
    "glass": (0.06, 0.06, 0.07, 1),
})


# helpers --------------------------------------------------------------------------------

def to_bl(x, y, z):
    return (x, z, y)


def cyl(bm, cx, cy, cz, r, h, seg=14, axis="up"):
    """Cylinder centred at (cx, cy, cz) (Roblox frame). axis 'up' = along y, 'depth' = along z."""
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=h)
    for v in res["verts"]:
        lx, ly, lz = v.co.x, v.co.y, v.co.z  # cone axis is Blender Z
        if axis == "up":
            v.co = Vector((cx + lx, cz + ly, cy + lz))
        else:
            v.co = Vector((cx + lx, cz + lz, cy + ly))
    return res["verts"]


def torus(bm, cx, cy, cz, big, small, nu=20, nv=6):
    """Ring lying flat (axis along y), centre (cx, cy, cz) in the Roblox frame."""
    rows = []
    for i in range(nu):
        th = 2 * math.pi * i / nu
        row = []
        for j in range(nv):
            ph = 2 * math.pi * j / nv
            rr = big + small * math.cos(ph)
            row.append(bm.verts.new((cx + rr * math.cos(th), cz + rr * math.sin(th), cy + small * math.sin(ph))))
        rows.append(row)
    for i in range(nu):
        a, b = rows[i], rows[(i + 1) % nu]
        for j in range(nv):
            k = (j + 1) % nv
            bm.faces.new((a[j], b[j], b[k], a[k]))


def tube(bm, pts, r, sides=8):
    """Swept tube along points (z, y) in the x = 0 plane. Returns nothing; caps both ends."""
    rings = []
    n = len(pts)
    for i, (pz, py) in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, n - 1)]
        tz, ty = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(tz, ty)
        tz, ty = tz / ln, ty / ln
        # normal in the plane, perpendicular to the tangent; the other axis is x
        nz, ny = -ty, tz
        ring = []
        for s in range(sides):
            ang = 2 * math.pi * s / sides
            cx_ = r * math.cos(ang)
            cp = r * math.sin(ang)
            # Roblox (x, y, z) -> Blender (x, z, y)
            ring.append(bm.verts.new((cx_, pz + nz * cp, py + ny * cp)))
        rings.append(ring)
    for i in range(n - 1):
        for s in range(sides):
            t = (s + 1) % sides
            bm.faces.new((rings[i][s], rings[i + 1][s], rings[i + 1][t], rings[i][t]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


def ring_slab(bm, w, h, d, hw, hd, bevel, seg=1):
    """Slab w x h x d (base at y 0, centred on x and z) with a rectangular hole hw x hd through it."""
    def layer(y):
        o = [bm.verts.new(to_bl(sx * w / 2, y, sz * d / 2)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        i = [bm.verts.new(to_bl(sx * hw / 2, y, sz * hd / 2)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        return o, i

    ob_, ib_ = layer(0.0)
    ot, it = layer(h)
    for k in range(4):
        n = (k + 1) % 4
        bm.faces.new((ot[k], ot[n], it[n], it[k]))  # top ring
        bm.faces.new((ob_[n], ob_[k], ib_[k], ib_[n]))  # bottom ring
        bm.faces.new((ob_[k], ob_[n], ot[n], ot[k]))  # outer wall
        bm.faces.new((ib_[n], ib_[k], it[k], it[n]))  # hole wall
    edges = set()
    for loop in (ob_, ib_, ot, it):
        for k in range(4):
            a, b = loop[k], loop[(k + 1) % 4]
            for e in a.link_edges:
                if b in e.verts:
                    edges.add(e)
    bmesh.ops.bevel(bm, geom=list(edges), offset=bevel, segments=seg, profile=0.5, affect="EDGES")


# frames ---------------------------------------------------------------------------------

def carcass(bm, w, h, d, toe, rails="full", shelves=(), mid_board=None):
    """Cabinet box: sides, back, bottom and optional top rails, shelves and a middle board."""
    t = 0.018
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - t / 2), h / 2, 0, t, h, d, bevel=0.002)
    inner = w - 2 * t + 0.002
    box(bm, 0, (h + toe) / 2, d / 2 - 0.006, inner, h - toe, 0.012, bevel=0.0008)
    box(bm, 0, toe + t / 2, 0, inner, t, d - 0.02, bevel=0.0015)
    if toe > 0:
        box(bm, 0, toe / 2, -d / 2 + 0.065, inner, toe, 0.018, bevel=0.0015)
    if rails == "full":
        box(bm, 0, h - 0.025, -d / 2 + 0.04, inner, 0.05, 0.08, bevel=0.0015)
        box(bm, 0, h - 0.025, d / 2 - 0.04, inner, 0.05, 0.08, bevel=0.0015)
    elif rails == "ends":  # open middle so a sink can drop in
        rw = 0.15
        for sx in (-1, 1):
            cx = sx * (w / 2 - t - rw / 2 + 0.001)
            box(bm, cx, h - 0.025, -d / 2 + 0.04, rw, 0.05, 0.08, bevel=0.0015)
            box(bm, cx, h - 0.025, d / 2 - 0.04, rw, 0.05, 0.08, bevel=0.0015)
    elif rails == "board":  # closed top board (wall and tall cabinets)
        box(bm, 0, h - t / 2, 0, inner, t, d - 0.02, bevel=0.0015)
    for y in shelves:
        box(bm, 0, y, 0, inner, t, d - 0.02, bevel=0.0015)
    if mid_board is not None:
        box(bm, 0, mid_board, -d / 2 + 0.04, inner, 0.05, 0.08, bevel=0.0015)


def build_frame_sink(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    carcass(bm, w, h, d, toe=0.1, rails="ends")
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


def build_frame_wall(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    t = 0.018
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - t / 2), h / 2, 0, t, h, d, bevel=0.002)
    inner = w - 2 * t + 0.002
    box(bm, 0, h / 2, d / 2 - 0.006, inner, h - 2 * t, 0.012, bevel=0.0008)
    box(bm, 0, t / 2, 0, inner, t, d - 0.02, bevel=0.0015)
    box(bm, 0, h - t / 2, 0, inner, t, d - 0.02, bevel=0.0015)
    box(bm, 0, h / 2, 0, inner, t, d - 0.04, bevel=0.0015)  # shelf
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


def build_frame_tall(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    carcass(bm, w, h, d, toe=0.1, rails="board", shelves=(0.55, 1.6), mid_board=1.08)
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


# doors ----------------------------------------------------------------------------------

def build_door_pair(spec, raised):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    half = w / 2 - 0.002  # 4 mm gap between the two leaves
    for sx in (-1, 1):
        cx = sx * (half / 2 + 0.002)
        # leaf built in place: stiles and rails then a panel
        rail = 0.065 if raised else 0.062
        lx = cx
        box(bm, lx - (half / 2 - rail / 2), h / 2, 0, rail, h, t, bevel=0.0018)
        box(bm, lx + (half / 2 - rail / 2), h / 2, 0, rail, h, t, bevel=0.0018)
        iw = half - 2 * rail
        box(bm, lx, rail / 2, 0, iw + 0.002, rail, t, bevel=0.0018)
        box(bm, lx, h - rail / 2, 0, iw + 0.002, rail, t, bevel=0.0018)
        ow, oh = iw + 0.004, h - 2 * rail + 0.004
        if raised:
            box(bm, lx, h / 2, t / 2 - 0.0035, ow, oh, 0.007, bevel=0.0005)
            K.frustum(bm, lx, h / 2, -0.002, -0.0085, ow - 0.002, oh - 0.002, 0.016)
        else:
            box(bm, lx, h / 2, 0.0035, ow, oh, 0.006, bevel=0.0004)
    if raised:
        return K.finish(spec["id"], bm, "wood", K.COLORS["wood"])
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


def build_door_slab(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    box(bm, 0, h / 2, 0, w, h, t, bevel=0.003, seg=2)
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


def build_door_tall(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    rail = 0.062
    ow, oh = K.door_parts(bm, w, h, t, rail)
    box(bm, 0, h / 2, 0.0035, ow, oh, 0.006, bevel=0.0004)
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


# handles --------------------------------------------------------------------------------

def build_slim_pull(spec):
    sx, sy, sz = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    box(bm, 0, sy / 2, -sz / 2 + 0.008, sx, sy, 0.016, bevel=0.002)
    for x in (-sx / 2 + 0.02, sx / 2 - 0.02):
        box(bm, x, sy / 2, 0.004, 0.012, sy * 0.8, sz - 0.008, bevel=0.0008)
    return K.finish(spec["id"], bm, "metal", K.COLORS["brass"])


def build_bar_handle(spec):
    """Bar on the front (-z) with two posts toward the door. Vertical when taller than wide."""
    sx, sy, sz = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    chunky = "chunky" in spec["id"]
    bar = 0.022 if chunky else 0.012
    bev = 0.006 if chunky else 0.0015
    bm = bmesh.new()
    box(bm, 0, sy / 2, -sz / 2 + bar / 2, sx, sy, bar, bevel=bev, seg=2 if chunky else 1)
    post_d = sz - bar
    if sy >= sx:
        for y in (0.025, sy - 0.025):
            box(bm, 0, y, -sz / 2 + bar + post_d / 2 - 0.001, sx * 0.7, 0.024, post_d + 0.002, bevel=0.001)
    else:
        for x in (-sx / 2 + 0.035, sx / 2 - 0.035):
            box(bm, x, sy / 2, -sz / 2 + bar + post_d / 2 - 0.001, 0.024, sy * 0.7, post_d + 0.002, bevel=0.001)
    col = K.COLORS["almond"] if chunky else K.COLORS["steel"]
    return K.finish(spec["id"], bm, "metal", col)


# tops and sink --------------------------------------------------------------------------

def build_top_sink(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    lam = "laminate" in spec["id"]
    ring_slab(bm, w, h, d, 0.52, 0.42, bevel=0.0045 if lam else 0.0018, seg=2 if lam else 1)
    return K.finish(spec["id"], bm, "stone", K.COLORS["laminate"] if lam else K.COLORS["quartz"])


def build_sink_tap(spec):
    """Undermount basin (bottom at y 0, top flush under the counter) and a gooseneck tap above it."""
    sx, sy, sz = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    zb = -0.0275  # basin centre z, so the whole piece is centred in z
    bw, bd, bh, wall = 0.54, 0.44, 0.204, 0.012
    top_y = bh
    box(bm, 0, wall / 2, zb, bw - 2 * wall + 0.004, wall, bd - 2 * wall + 0.004, bevel=0.001)  # floor
    for sxn in (-1, 1):
        box(bm, sxn * (bw / 2 - wall / 2), bh / 2, zb, wall, bh, bd, bevel=0.0012)
    for szn in (-1, 1):
        box(bm, 0, bh / 2, zb + szn * (bd / 2 - wall / 2), bw - 2 * wall + 0.002, bh, wall, bevel=0.0012)
    # tap: base disc, gooseneck stem and arc, short spout, small lever
    surface = top_y + 0.03 - 0.002 + 0.0  # counter surface: basin top is 2 mm into the counter
    base_z = zb + 0.255
    cyl(bm, 0, surface + 0.01, base_z, 0.02, 0.02, seg=14)
    stem_top = surface + 0.17
    r_arc = 0.08
    pts = [(base_z, surface), (base_z, stem_top)]
    steps = 10
    for s in range(1, steps + 1):
        a = math.pi * s / steps
        pts.append((base_z - r_arc + r_arc * math.cos(a), stem_top + r_arc * math.sin(a)))
    zt = base_z - 2 * r_arc
    pts.append((zt, stem_top - 0.06))
    tube(bm, pts, 0.009, sides=8)
    box(bm, 0.03, surface + 0.07, base_z, 0.05, 0.01, 0.012, bevel=0.0015)  # side lever
    return K.finish(spec["id"], bm, "steel", K.COLORS["steel"])


# appliances -----------------------------------------------------------------------------

def build_body_fridge(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    box(bm, 0, 0.05 + (h - 0.05) / 2, 0, w, h - 0.05, d, bevel=0.006, seg=2)
    box(bm, 0, 0.025, 0.03, w - 0.06, 0.05, d - 0.06, bevel=0.002)
    return K.finish(spec["id"], bm, "paint", K.COLORS["almond"])


def build_door_fridge(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    box(bm, 0, h / 2, 0, w, h, t, bevel=0.008, seg=2)
    return K.finish(spec["id"], bm, "paint", K.COLORS["almond"])


def build_body_range(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    # main box is 2 cm shallower at the front so the knobs end exactly on the footprint
    box(bm, 0, 0.07 + (h - 0.07) / 2, 0.01, w, h - 0.07, d - 0.02, bevel=0.004, seg=2)
    box(bm, 0, 0.035, 0.03, w - 0.06, 0.07, d - 0.06, bevel=0.002)
    for x in (-0.27, -0.09, 0.09, 0.27):  # control knobs on the front strip
        cyl(bm, x, 0.795, -d / 2 + 0.015, 0.022, 0.03, seg=12, axis="depth")
    return K.finish(spec["id"], bm, "paint", K.COLORS["almond"])


def build_door_range(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    rail = 0.07
    ow, oh = K.door_parts(bm, w, h, t, rail)
    box(bm, 0, h / 2, 0.008, ow, oh, 0.016, bevel=0.0006)  # recessed oven window panel
    return K.finish(spec["id"], bm, "paint", K.COLORS["almond"])


def build_cooktop_coil(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            cx, cz = sx * 0.16, sz * 0.12
            cyl(bm, cx, 0.006, cz, 0.11, 0.012, seg=20)  # drip pan
            torus(bm, cx, h - 0.008, cz, 0.06, 0.008, nu=12, nv=6)
            torus(bm, cx, h - 0.008, cz, 0.035, 0.008, nu=9, nv=6)
    return K.finish(spec["id"], bm, "stone", K.COLORS["glass"])


def build_cooktop_glass(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    box(bm, 0, 0.005, 0, w, 0.010, d, bevel=0.002)
    for sx in (-1, 1):
        for sz in (-1, 1):
            cyl(bm, sx * 0.17, 0.0115, sz * 0.13, 0.085, 0.003, seg=20)
    return K.finish(spec["id"], bm, "stone", K.COLORS["glass"])


def build_body_dw(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    box(bm, 0, 0.1 + (h - 0.1) / 2, 0, w, h - 0.1, d, bevel=0.003)
    box(bm, 0, 0.05, 0.03, w - 0.04, 0.1, d - 0.06, bevel=0.002)
    return K.finish(spec["id"], bm, "paint", K.COLORS["almond"])


def build_door_dw(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    box(bm, 0, 0.35, 0, w, 0.70, t, bevel=0.003, seg=2)
    box(bm, 0, 0.745, 0.003, w, 0.07, t - 0.006, bevel=0.002)  # control strip, slightly recessed
    box(bm, 0, 0.71, 0.0, w, 0.008, t, bevel=0.001)  # bridge so there is no gap
    return K.finish(spec["id"], bm, "paint", K.COLORS["almond"])


BUILDERS = {
    "frame_sink90": build_frame_sink,
    "frame_wall60": build_frame_wall,
    "frame_tall60": build_frame_tall,
    "door_raised_pair_90": lambda s: build_door_pair(s, True),
    "door_shaker_pair_90": lambda s: build_door_pair(s, False),
    "door_slab_60": build_door_slab,
    "door_shaker_tall": build_door_tall,
    "pull_slim_30": build_slim_pull,
    "top_sink_laminate_90": build_top_sink,
    "top_sink_quartz_90": build_top_sink,
    "sink_undermount_tap": build_sink_tap,
    "body_fridge": build_body_fridge,
    "door_fridge_short": build_door_fridge,
    "door_fridge_long": build_door_fridge,
    "handle_bar_v32": build_bar_handle,
    "handle_chunky_v32": build_bar_handle,
    "handle_bar_h50": build_bar_handle,
    "handle_chunky_h45": build_bar_handle,
    "body_range": build_body_range,
    "door_range": build_door_range,
    "cooktop_coil": build_cooktop_coil,
    "cooktop_glass": build_cooktop_glass,
    "body_dishwasher": build_body_dw,
    "door_dishwasher": build_door_dw,
}


# smooth shading (crease angle in degrees) for the rounded pieces; every other piece stays flat shaded
SMOOTH = {
    "sink_undermount_tap": 50,
    "cooktop_coil": 50,
    "cooktop_glass": 50,
    "body_range": 50,
}


def own(spec):
    return [p for p in spec["pieces"] if p.get("family") in FAMILIES]


def builder_for(piece):
    return BUILDERS[piece["id"]]


def build_all():
    spec = K.load_spec()
    out = {}
    for p in own(spec):
        ob = builder_for(p)(p)
        ob.name = p["id"]
        if p["id"] in SMOOTH:
            K.smooth_by_angle(ob, SMOOTH[p["id"]])
        out[p["id"]] = ob
    return spec, out


def main(out_root):
    folder = os.path.join(out_root, "kitchen")
    os.makedirs(folder, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = K.load_spec()
    failed = False
    for p in own(spec):
        ob = builder_for(p)(p)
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
    print("KITCHEN PIECES", "FAILED" if failed else "OK")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(argv[0] if argv else os.path.join(HERE, "..", "out"))
