"""Dining piece kit (phase 4 task 9): trestle, rectangular and pedestal tables, spindle and upholstered chairs.

Run: bash scripts/blender.sh --background --python art/dining/pieces.py -- art/out
Builds the pieces of family "dining" from art/out/pieces.json (sizes and sockets come from
src/shared/furniture/Pieces.luau, never hard-coded here) and exports one FBX per piece to
art/out/dining/. Reuses the helpers of the living kit. Geometry is written in the Roblox frame
(x right, y up, z back, front = -z) in the coordinates of the finished item with the root piece
centred on x = 0, z = 0; each piece is then re-centred (x and z centred, bottom at y 0). The natural
centre it had in the item is kept in NATURAL and checked against the socket chain of every catalog
item that uses it, so a socket typo in Pieces.luau fails the run. Colours here are only defaults.
Reused from the living kit: base_side (legs of the upholstered chair) and top_side (spindle seat).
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


LP = _load("living_pieces", "../living/pieces.py")
K = LP.K
box, cyl, soft, post, lathe, hull = K.box, LP.cyl, LP.soft, LP.post, LP.lathe, LP.hull

FAMILY = "dining"
SLOT_COLOR = {"wood": "wood", "paint": "paint", "fabric": "fabric"}
NATURAL = {}  # piece id -> (cx, ybottom, cz) in the finished item frame
LP.SLOT_COLOR = LP.SLOT_COLOR  # living's colour map already has wood, paint and fabric
TOP_H = 0.72  # underside of every table top


def done(spec, bm, slot):
    xs = [v.co.x for v in bm.verts]
    ys = [v.co.y for v in bm.verts]
    zs = [v.co.z for v in bm.verts]
    cx, cz, y0 = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)
    NATURAL[spec["id"]] = (cx, y0, cz)
    for v in bm.verts:
        v.co.x -= cx
        v.co.y -= cz
        v.co.z -= y0
    return K.finish(spec["id"], bm, slot, K.COLORS[LP.SLOT_COLOR[slot]])


# oak trestle table (dated) --------------------------------------------------------------

def build_base_trestle(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        x = sx * 0.58
        box(bm, x, 0.04, 0, 0.09, 0.08, 0.72, bevel=0.012, seg=2)  # foot bar
        box(bm, x, 0.355, 0, 0.07, 0.55, 0.42, bevel=0.01, seg=2)  # chunky slab leg
        box(bm, x, 0.675, 0, 0.12, 0.09, 0.76, bevel=0.012, seg=2)  # cleat under the top, top y 0.72
    box(bm, 0, 0.30, 0, 1.30, 0.08, 0.07, bevel=0.012, seg=2)  # stretcher through both legs
    for sz in (-1, 1):  # side rails, full length so the base is the footprint of the top
        box(bm, 0, 0.685, sz * 0.43, 1.80, 0.07, 0.04, bevel=0.006, seg=1)
    return done(spec, bm, "wood")


def build_top_trestle(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.02, 0, 1.80, 0.04, 0.90, r=0.016, seg=2)
    return done(spec, bm, "wood")


# rectangular table for 6 ----------------------------------------------------------------

def build_base_rect(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (-1, 1):
            post(bm, sx * 0.84, sz * 0.39, 0.05, sx * 0.84, sz * 0.39, 0.07, 0.0, 0.70)
    for sz in (-1, 1):
        box(bm, 0, 0.67, sz * 0.425, 1.80, 0.10, 0.05, bevel=0.005, seg=1)
    for sx in (-1, 1):
        box(bm, sx * 0.875, 0.67, 0, 0.05, 0.10, 0.80, bevel=0.005, seg=1)
    return done(spec, bm, "wood")


def build_top_rect(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.015, 0, 1.80, 0.03, 0.90, r=0.012, seg=2)
    return done(spec, bm, "wood")


# round pedestal table -------------------------------------------------------------------

def build_base_pedestal(spec):
    bm = bmesh.new()
    prof = [(0, 0.0), (0.34, 0.0), (0.36, 0.02), (0.36, 0.04), (0.26, 0.09), (0.15, 0.14), (0.11, 0.22),
            (0.09, 0.30), (0.09, 0.48), (0.12, 0.56), (0.30, 0.64), (0.58, 0.668), (0.60, 0.680),
            (0.60, 0.70), (0.58, 0.72), (0, 0.72)]
    lathe(bm, prof, seg=40)
    return done(spec, bm, "paint")


def build_top_pedestal(spec):
    bm = bmesh.new()
    prof = [(0, 0.0), (0.585, 0.0), (0.60, 0.006), (0.60, 0.02), (0.59, 0.03), (0, 0.03)]
    lathe(bm, prof, seg=40)
    return done(spec, bm, "wood")


# oak spindle chair (dated) --------------------------------------------------------------

def build_leg_spindle(spec):
    bm = bmesh.new()
    prof = [(0.0, 0.0), (0.016, 0.0), (0.022, 0.05), (0.020, 0.14), (0.025, 0.19), (0.020, 0.24), (0.020, 0.30),
            (0.024, 0.34), (0.024, 0.44), (0.0, 0.44)]
    seg = 12
    for sx in (-1, 1):
        for sz in (-1, 1):  # one turned leg per corner
            rows = []
            for r, y in prof:
                if r <= 1e-6:
                    rows.append([bm.verts.new(LP.to_bl(sx * 0.205, y, sz * 0.205))])
                else:
                    rows.append([bm.verts.new(LP.to_bl(sx * 0.205 + r * math.cos(2 * math.pi * i / seg), y,
                                                      sz * 0.205 + r * math.sin(2 * math.pi * i / seg)))
                                 for i in range(seg)])
            for a, b in zip(rows, rows[1:]):
                for i in range(seg):
                    j = (i + 1) % seg
                    if len(a) == 1:
                        bm.faces.new((a[0], b[j], b[i]))
                    elif len(b) == 1:
                        bm.faces.new((a[i], a[j], b[0]))
                    else:
                        bm.faces.new((a[i], a[j], b[j], b[i]))
    for sz in (-1, 1):
        box(bm, 0, 0.36, sz * 0.205, 0.39, 0.03, 0.025, bevel=0.004, seg=1)  # aprons under the seat
        box(bm, 0, 0.21, sz * 0.205, 0.39, 0.025, 0.02, bevel=0.003, seg=1)  # stretchers
    for sx in (-1, 1):
        box(bm, sx * 0.205, 0.36, 0, 0.025, 0.03, 0.39, bevel=0.004, seg=1)
        box(bm, sx * 0.205, 0.21, 0, 0.02, 0.025, 0.39, bevel=0.003, seg=1)
    return done(spec, bm, "wood")


def build_back_spindle(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        box(bm, sx * 0.205, 0.70, 0.205, 0.04, 0.46, 0.035, bevel=0.006, seg=1)  # posts, y 0.47 to 0.93
    box(bm, 0, 0.885, 0.205, 0.38, 0.07, 0.03, bevel=0.008, seg=2)  # crest rail, top y 0.92
    box(bm, 0, 0.62, 0.205, 0.38, 0.035, 0.025, bevel=0.005, seg=1)  # low rail
    for i in range(5):
        x = -0.136 + i * 0.068
        cyl(bm, x, 0.735, 0.205, 0.012, 0.26, seg=8, axis="up")  # spindles between the rails
    return done(spec, bm, "wood")


# upholstered dining chair (legs are living's base_side) ----------------------------------

def build_seat_pad(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.44, 0, 0.38, 0.06, 0.38, r=0.02, seg=2)  # drop-in seat between the rails, bottom 0.41
    return done(spec, bm, "fabric")


def build_back_posts(spec):
    bm = bmesh.new()
    for sx in (-1, 1):
        post(bm, sx * 0.21, 0.21, 0.034, sx * 0.21, 0.21, 0.034, 0.455, 0.93)
    box(bm, 0, 0.885, 0.21, 0.40, 0.07, 0.030, bevel=0.008, seg=2)  # top rail, top y 0.92
    box(bm, 0, 0.53, 0.21, 0.40, 0.05, 0.028, bevel=0.005, seg=1)  # low rail
    return done(spec, bm, "wood")


def build_back_pad(spec):
    bm = bmesh.new()
    soft(bm, 0, 0.70, 0.205, 0.37, 0.26, 0.04, r=0.014, seg=2)  # panel between the rails, y 0.57 to 0.83
    return done(spec, bm, "fabric")


BUILDERS = {
    "base_trestle": build_base_trestle, "top_trestle": build_top_trestle,
    "base_dtable": build_base_rect, "top_dtable": build_top_rect,
    "base_pedestal": build_base_pedestal, "top_pedestal": build_top_pedestal,
    "leg_spindle": build_leg_spindle, "back_spindle": build_back_spindle,
    "pad_dchair": build_seat_pad, "posts_dchair": build_back_posts, "back_dchair": build_back_pad,
}
# Drawn in item coordinates, so the geometry itself says where the socket must put them.
ITEM_COORDS = ("back_spindle", "pad_dchair", "posts_dchair", "back_dchair")


# smooth shading (crease angle in degrees) for the rounded pieces; every other piece stays flat shaded
SMOOTH = {
    "base_pedestal": 50,
    "top_pedestal": 50,
    "leg_spindle": 50,
    "back_spindle": 50,
    "top_trestle": 50,
    "top_dtable": 50,
    "pad_dchair": 50,
    "back_dchair": 50,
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
    """For pieces drawn in item coordinates, the socket chain must land on the drawn x, y and z."""
    by_id = {p["id"]: p for p in spec["pieces"]}
    bad = []
    for item in spec["catalog"]:
        world = []
        for i, part in enumerate(item["parts"]):
            if i == 0:
                pos = (0.0, 0.0, 0.0)
            else:
                s = by_id[item["parts"][part["to"] - 1]["piece"]]["sockets"][part["socket"]]
                b = world[part["to"] - 1]
                pos = (b[0] + s["x"], b[1] + s["y"], b[2] + s["z"])
            world.append(pos)
            pid = part["piece"]
            if pid in ITEM_COORDS:
                cx, y0, cz = NATURAL[pid]
                if max(abs(pos[0] - cx), abs(pos[1] - y0), abs(pos[2] - cz)) > 0.003:
                    bad.append("%s %s: socket %.3f %.3f %.3f, drawn %.3f %.3f %.3f" % (
                        item["id"], pid, pos[0], pos[1], pos[2], cx, y0, cz))
    return bad


def main(out_root, measure=False):
    folder = os.path.join(out_root, "dining")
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
        (x0, x1), (u0, u1), (d0, d1) = K.bbox(ob)
        print("SIZE", p["id"], round(x1 - x0, 3), round(u1 - u0, 3), round(d1 - d0, 3))
        K.export_one(ob, os.path.join(folder, p["id"] + ".fbx"), smooth=p["id"] in SMOOTH)
        mat = ob.data.materials[0]
        bpy.data.objects.remove(ob)
        bpy.data.materials.remove(mat)
    for pid, nat in NATURAL.items():
        print("NATURAL", pid, tuple(round(q, 4) for q in nat))
    for line in socket_check(spec):
        failed = True
        print("SOCKET FAIL", line)
    print("DINING PIECES", "FAILED" if failed else "OK")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(argv[0] if argv else os.path.join(HERE, "..", "out"))
