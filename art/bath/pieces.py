"""Bath piece kit (phase 4 task 11): vanities, toilets, tub, linen cabinet, mirrors and towel bars.

Run: bash scripts/blender.sh --background --python art/bath/pieces.py -- art/out
Builds the pieces of family "bath" from art/out/pieces.json (sizes and sockets come from
src/shared/furniture/Pieces.luau, never hard-coded here) and exports one FBX per piece to
art/out/bath/. Reuses the helpers of the cabinet and kitchen kits (carcass, box, cylinders). Geometry
is written in the Roblox frame (x right, y up, z back, front = -z). Colours here are only defaults.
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

FAMILY = "bath"
K.COLORS.update({
    "porcelain": (0.93, 0.92, 0.88, 1),
    "mirror": (0.80, 0.86, 0.88, 1),
    "chrome": (0.75, 0.77, 0.80, 1),
})


# helpers --------------------------------------------------------------------------------

def cylx(bm, cx, cy, cz, r, length, seg=12):
    """Cylinder along x centred at (cx, cy, cz) in the Roblox frame."""
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=length)
    for v in res["verts"]:
        # cone axis is Blender Z: send it to x; radial parts go to Roblox y (Blender Z) and z (Blender Y)
        ax, rx, ry = v.co.z, v.co.x, v.co.y
        v.co.x, v.co.y, v.co.z = cx + ax, cz + ry, cy + rx


def superellipse(n, a, b, p):
    pts = []
    for i in range(n):
        th = 2 * math.pi * i / n
        c, s = math.cos(th), math.sin(th)
        pts.append((a * math.copysign(abs(c) ** (2 / p), c), b * math.copysign(abs(s) ** (2 / p), s)))
    return pts


def ring(bm, y, a, b, p, cx=0.0, cz=0.0, n=24):
    return [bm.verts.new(to_bl(cx + x, y, cz + z)) for x, z in superellipse(n, a, b, p)]


def bridge(bm, r1, r2):
    n = len(r1)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((r1[i], r1[j], r2[j], r2[i]))


def loft(bm, rings):
    """Closed solid through rings (list of vertex lists, bottom to top) with flat caps."""
    for a, b in zip(rings, rings[1:]):
        bridge(bm, a, b)
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])


def sweep_section(bm, section, r_center_y, segs=36):
    """Ring around the z axis (a disc facing -z) from a closed (radius, z) section. Centre y given."""
    rows = []
    for i in range(segs):
        th = 2 * math.pi * i / segs
        c, s = math.cos(th), math.sin(th)
        rows.append([bm.verts.new(to_bl(r * c, r_center_y + r * s, z)) for r, z in section])
    for i in range(segs):
        a, b = rows[i], rows[(i + 1) % segs]
        m = len(section)
        for k in range(m):
            kk = (k + 1) % m
            bm.faces.new((a[k], b[k], b[kk], a[kk]))


def basin_block(bm, W, D, y_bot, y_top, hole, floor, y_floor, p, cz_h=0.0, chamfer=0.003, n=20,
                shell=None):
    """Slab W x D from y_bot to y_top (centred on x, z) with a tapered cavity in it.

    hole = (a, b) half sizes at the top face, floor = (a, b) half sizes at y_floor. shell = None
    for a solid block (tub: flat underside) or (th, y_low) for a moulded basin: the cavity wall
    continues under the slab as a thin shell down to y_low (counter top with a bowl).
    Corner points of the outer rectangle are inserted so every face is planar.
    """
    hw, hd = W / 2, D / 2
    hole_pts = superellipse(n, hole[0], hole[1], p)
    # outer perimeter: one point per hole point along the ray from the cavity centre, plus corners
    perim = []  # (x, z, hole index or None)
    prev_side = None
    first_side = None
    sides = []
    for i, (x, z) in enumerate(hole_pts):
        dx, dz = x, z
        tx = (hw if dx > 0 else -hw) - 0.0
        tz = (hd if dz > 0 else -hd) - cz_h
        kx = abs(tx / dx) if abs(dx) > 1e-9 else 1e9
        kz = abs(tz / dz) if abs(dz) > 1e-9 else 1e9
        k = min(kx, kz)
        ox, oz = dx * k, cz_h + dz * k
        side = ("x", 1 if dx > 0 else -1) if kx <= kz + 1e-9 else ("z", 1 if dz > 0 else -1)
        sides.append(side)
        if prev_side is not None and side != prev_side:
            # moving between faces: add the shared corner
            sx = prev_side[1] if prev_side[0] == "x" else side[1]
            sz = prev_side[1] if prev_side[0] == "z" else side[1]
            if prev_side[0] != side[0]:
                perim.append((sx * hw, sz * hd, None))
        perim.append((ox, oz, i))
        prev_side = side
    if sides[0] != sides[-1] and sides[0][0] != sides[-1][0]:
        sx = sides[0][1] if sides[0][0] == "x" else sides[-1][1]
        sz = sides[0][1] if sides[0][0] == "z" else sides[-1][1]
        perim.append((sx * hw, sz * hd, None))
    m = len(perim)

    c = chamfer

    def inset(x, z):
        ix = x - math.copysign(c, x) if abs(abs(x) - hw) < 1e-6 else x
        iz = z - math.copysign(c, z) if abs(abs(z) - hd) < 1e-6 else z
        return ix, iz

    top_in = [bm.verts.new(to_bl(*(inset(x, z)[0:1] + (y_top,) + inset(x, z)[1:]))) for x, z, _ in perim]
    top_out = [bm.verts.new(to_bl(x, y_top - c, z)) for x, z, _ in perim]
    bot_out = [bm.verts.new(to_bl(x, y_bot, z)) for x, z, _ in perim]
    h_top = [bm.verts.new(to_bl(x, y_top, cz_h + z)) for x, z in hole_pts]
    f_pts = superellipse(n, floor[0], floor[1], p)
    f_in = [bm.verts.new(to_bl(x, y_floor, cz_h + z)) for x, z in f_pts]

    idx = [e[2] for e in perim]
    ray_pos = {e[2]: k for k, e in enumerate(perim) if e[2] is not None}
    # top face ring faces: hole edge i to i+1 with the perimeter points between them
    for i in range(n):
        j = (i + 1) % n
        ka, kb = ray_pos[i], ray_pos[j]
        seq = []
        k = ka
        while True:
            seq.append(top_in[k])
            if k == kb:
                break
            k = (k + 1) % m
        bm.faces.new([h_top[i]] + seq + [h_top[j]][::1])
    # chamfer and outer wall
    for k in range(m):
        kk = (k + 1) % m
        bm.faces.new((top_in[k], top_in[kk], top_out[kk], top_out[k]))
        bm.faces.new((top_out[k], top_out[kk], bot_out[kk], bot_out[k]))
    # inner cavity wall and floor
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((h_top[i], h_top[j], f_in[j], f_in[i]))
    bm.faces.new(f_in[::-1])

    if shell is None:
        bm.faces.new(bot_out[::-1])
        return
    th, y_low = shell
    # slab underside ring around the shell, then the shell wall and its floor
    frac = (y_top - y_bot) / (y_top - y_floor)
    hb = []
    fo = []
    for (x, z) in hole_pts:
        a_, b_ = hole[0] + (floor[0] - hole[0]) * frac + th, hole[1] + (floor[1] - hole[1]) * frac + th
    for x, z in superellipse(n, hole[0] + (floor[0] - hole[0]) * frac + th,
                             hole[1] + (floor[1] - hole[1]) * frac + th, p):
        hb.append(bm.verts.new(to_bl(x, y_bot, cz_h + z)))
    for x, z in superellipse(n, floor[0] + th, floor[1] + th, p):
        fo.append(bm.verts.new(to_bl(x, y_low, cz_h + z)))
    for i in range(n):
        j = (i + 1) % n
        ka, kb = ray_pos[i], ray_pos[j]
        seq = []
        k = ka
        while True:
            seq.append(bot_out[k])
            if k == kb:
                break
            k = (k + 1) % m
        bm.faces.new([hb[i]] + seq + [hb[j]])
        bm.faces.new((hb[i], hb[j], fo[j], fo[i]))
    bm.faces.new(fo[::-1])


# vanities -------------------------------------------------------------------------------

def build_frame_vanity(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    KK.carcass(bm, w, h, d, toe=0.06, rails="ends")
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


def build_frame_float(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    KK.carcass(bm, w, h, d, toe=0.0, rails="full")
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


def build_frame_linen(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    KK.carcass(bm, w, h, d, toe=0.06, rails="board", shelves=(0.42, 0.78, 0.92, 1.06, 1.44))
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


def build_drawers(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    for y0 in (0.0, 0.19):
        box(bm, 0, y0 + 0.09, 0, w, 0.18, t, bevel=0.003, seg=2)
    return K.finish(spec["id"], bm, "paint", K.COLORS["paint"])


def build_vanity_top(spec):
    """Counter top with a moulded basin. The origin is the basin bottom (like the kitchen sink)."""
    pid = spec["id"]
    W, H, D = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    slab_t = 0.03
    if pid == "top_vanity_marble_90":
        d, splash = 0.12, 0.07
        hole, floor, p, ch = (0.23, 0.17), (0.15, 0.10), 2.6, 0.009
        color = K.COLORS["laminate"]
    elif pid == "top_vanity_quartz_90":
        d, splash = 0.12, 0.0
        hole, floor, p, ch = (0.24, 0.17), (0.20, 0.13), 4.5, 0.002
        color = K.COLORS["quartz"]
    else:  # slab 60, shallow bowl
        d, splash = 0.05, 0.0
        hole, floor, p, ch = (0.18, 0.13), (0.15, 0.10), 3.5, 0.002
        color = K.COLORS["quartz"]
    basin_block(bm, W, D, d, d + slab_t, hole, floor, 0.014, p, cz_h=-0.03, chamfer=ch,
                shell=(0.012, 0.0))
    if splash:
        box(bm, 0, d + slab_t + splash / 2, D / 2 - 0.01, W, splash, 0.02, bevel=0.004, seg=2)
    return K.finish(pid, bm, "stone", color)


def build_tap_twin(spec):
    bm = bmesh.new()
    z0 = 0.04
    box(bm, 0, 0.006, z0, 0.17, 0.012, 0.05, bevel=0.003)
    cyl(bm, 0, 0.05, z0, 0.012, 0.10, seg=10)
    box(bm, 0, 0.095, (z0 - 0.065) / 2, 0.022, 0.02, z0 + 0.065, bevel=0.004)
    for sx in (-1, 1):
        cyl(bm, sx * 0.075, 0.035, z0, 0.007, 0.07, seg=8)
        cyl(bm, sx * 0.075, 0.07, z0, 0.02, 0.035, seg=10)
    return K.finish(spec["id"], bm, "metal", K.COLORS["brass"])


def build_tap_lever(spec):
    bm = bmesh.new()
    z0 = 0.04
    cyl(bm, 0, 0.0075, z0, 0.025, 0.015, seg=12)
    cyl(bm, 0, 0.07, z0, 0.014, 0.14, seg=10)
    box(bm, 0, 0.12, (z0 - 0.065) / 2, 0.02, 0.02, z0 + 0.065, bevel=0.004)
    box(bm, 0, 0.146, z0 - 0.0225, 0.012, 0.012, 0.045, bevel=0.002)
    return K.finish(spec["id"], bm, "metal", K.COLORS["chrome"])


# toilet ---------------------------------------------------------------------------------

TOILETS = {
    # W, D, bowl half length b, bowl centre z, tank depth, rim exponent
    "round": dict(W=0.39, D=0.69, b=0.25, cz=-0.095, tank=0.19, p=2.6),
    "elong": dict(W=0.37, D=0.72, b=0.27, cz=-0.09, tank=0.18, p=2.2),
}


def build_toilet_body(spec):
    t = TOILETS["round" if "round" in spec["id"] else "elong"]
    W, D, b, cz, tank, p = t["W"], t["D"], t["b"], t["cz"], t["tank"], t["p"]
    a = W / 2
    bm = bmesh.new()
    sk = 1.15 if "elong" in spec["id"] else 1.0  # skirted base on the modern one
    prof = [
        (0.0, 0.10 * sk, (b - 0.05) * sk, 2.4),
        (0.12, 0.105 * sk, (b - 0.045) * sk, 2.4),
        (0.24, a - 0.055, b - 0.02, 2.4),
        (0.33, a - 0.01, b - 0.005, p),
        (0.41, a, b, p),
    ]
    # one extra ring between each pair, on a Catmull-Rom curve through the originals, so the bowl reads as
    # one continuous curve (the original rings stay, so the size is unchanged)
    dense = []
    for i in range(len(prof) - 1):
        p0, p1, p2, p3 = prof[max(i - 1, 0)], prof[i], prof[i + 1], prof[min(i + 2, len(prof) - 1)]
        mid = []
        for k in range(4):
            v = 0.5 * (2 * p1[k] + (-p0[k] + p2[k]) * 0.5 + (2 * p0[k] - 5 * p1[k] + 4 * p2[k] - p3[k]) * 0.25
                       + (-p0[k] + 3 * p1[k] - 3 * p2[k] + p3[k]) * 0.125)
            mid.append(min(max(v, min(p1[k], p2[k])), max(p1[k], p2[k])))
        dense += [prof[i], tuple(mid)]
    dense.append(prof[-1])
    rings = [ring(bm, y, ra, rb, rp, cz=cz) for y, ra, rb, rp in dense]
    loft(bm, rings)
    zt = D / 2 - tank / 2
    box(bm, 0, 0.15, (cz + D / 2) / 2 + 0.03, 0.20, 0.30, D / 2 - cz - 0.06, bevel=0.01, seg=2)
    box(bm, 0, 0.30 + 0.455 / 2, zt, W - 0.03, 0.455, tank, bevel=0.012, seg=2)
    box(bm, 0, 0.7675, zt - 0.005, W, 0.025, tank + 0.01, bevel=0.006, seg=2)
    return K.finish(spec["id"], bm, "paint", K.COLORS["porcelain"])


def build_toilet_seat(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    p = 2.6 if "round" in spec["id"] else 2.2
    a, b = w / 2, d / 2
    rings = [ring(bm, 0.0, a, b, p), ring(bm, h * 0.6, a, b, p), ring(bm, h, a - 0.012, b - 0.012, p)]
    loft(bm, rings)
    return K.finish(spec["id"], bm, "wood", K.COLORS["porcelain"])


def build_lever(spec):
    bm = bmesh.new()
    cyl(bm, -0.0225, 0.015, 0.019, 0.015, 0.012, seg=12, axis="depth")
    cyl(bm, -0.0225, 0.015, 0.0, 0.006, 0.05, seg=8, axis="depth")
    box(bm, 0.00375, 0.015, -0.019, 0.0675, 0.011, 0.012, bevel=0.002)
    return K.finish(spec["id"], bm, "metal", K.COLORS["brass"])


# tub ------------------------------------------------------------------------------------

def build_tub(spec):
    W, H, D = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    basin_block(bm, W, D, 0.0, H, (0.67, 0.28), (0.52, 0.17), 0.10, 3.0, cz_h=0.0, chamfer=0.014, n=24)
    return K.finish(spec["id"], bm, "paint", K.COLORS["porcelain"])


def build_tub_tap(spec):
    bm = bmesh.new()
    box(bm, 0, 0.05, 0.054, 0.22, 0.10, 0.012, bevel=0.004)
    for sx in (-1, 1):
        cyl(bm, sx * 0.075, 0.065, 0.032, 0.02, 0.03, seg=10, axis="depth")
    cyl(bm, 0, 0.04, -0.006, 0.014, 0.108, seg=10, axis="depth")
    return K.finish(spec["id"], bm, "metal", K.COLORS["brass"])


# mirrors and towel bars -----------------------------------------------------------------

def build_mirror_plate(spec):
    w, h = spec["size"]["x"], spec["size"]["y"]
    bm = bmesh.new()
    box(bm, 0, h / 2, 0.003, w, h, 0.006, bevel=0.0008)
    K.frustum(bm, 0, h / 2, 0.0, -0.006, w, h, 0.02)
    return K.finish(spec["id"], bm, "glass", K.COLORS["mirror"])


def build_mirror_ring(spec):
    r = spec["size"]["x"] / 2
    bm = bmesh.new()
    ri = r - 0.035
    section = [(r, 0.02), (r, -0.012), (r - 0.008, -0.02), (ri, -0.02), (ri, 0.02)]
    sweep_section(bm, section, r, segs=36)
    return K.finish(spec["id"], bm, "metal", K.COLORS["black"])


def build_mirror_glass(spec):
    r = spec["size"]["x"] / 2
    bm = bmesh.new()
    cyl(bm, 0, r, 0.0, r, 0.012, seg=36, axis="depth")
    return K.finish(spec["id"], bm, "glass", K.COLORS["mirror"])


def build_bar_round(spec):
    bm = bmesh.new()
    zb = -0.0325
    cylx(bm, 0, 0.025, zb, 0.01, 0.60, seg=10)
    for sx in (-1, 1):
        cylx(bm, sx * 0.3075, 0.025, zb, 0.0125, 0.015, seg=10)  # end cap
        cyl(bm, sx * 0.28, 0.025, 0.039, 0.025, 0.012, seg=12, axis="depth")  # wall plate
        cyl(bm, sx * 0.28, 0.025, 0.0, 0.008, 0.08, seg=8, axis="depth")  # arm
    return K.finish(spec["id"], bm, "metal", K.COLORS["brass"])


def build_bar_slim(spec):
    bm = bmesh.new()
    zb = -0.027
    box(bm, 0, 0.025, zb, 0.60, 0.014, 0.016, bevel=0.002)
    for sx in (-1, 1):
        box(bm, sx * 0.27, 0.025, 0.03, 0.03, 0.05, 0.010, bevel=0.002)
        box(bm, sx * 0.27, 0.025, 0.0, 0.012, 0.012, 0.06, bevel=0.0015)
    return K.finish(spec["id"], bm, "metal", K.COLORS["black"])


BUILDERS = {
    "frame_vanity90": build_frame_vanity,
    "top_vanity_marble_90": build_vanity_top,
    "top_vanity_quartz_90": build_vanity_top,
    "top_vanity_slab_60": build_vanity_top,
    "tap_vanity_twin": build_tap_twin,
    "tap_vanity_lever": build_tap_lever,
    "frame_float60": build_frame_float,
    "drawers_float": build_drawers,
    "toilet_body_round": build_toilet_body,
    "toilet_body_elong": build_toilet_body,
    "toilet_seat_round": build_toilet_seat,
    "toilet_seat_elong": build_toilet_seat,
    "toilet_lever": build_lever,
    "tub_alcove": build_tub,
    "tub_tap": build_tub_tap,
    "frame_linen60": build_frame_linen,
    "mirror_plate": build_mirror_plate,
    "mirror_ring_round": build_mirror_ring,
    "mirror_glass_round": build_mirror_glass,
    "towel_bar_round": build_bar_round,
    "towel_bar_slim": build_bar_slim,
}


# smooth shading (crease angle in degrees) for the rounded pieces; every other piece stays flat shaded
SMOOTH = {
    "toilet_body_round": 35, "toilet_body_elong": 35, "toilet_seat_round": 35, "toilet_seat_elong": 35,
    "tub_alcove": 30, "top_vanity_marble_90": 30, "top_vanity_quartz_90": 30, "top_vanity_slab_60": 30,
}


def finish_piece(p):
    ob = builder_for(p)(p)
    ob.name = p["id"]
    if p["id"] in SMOOTH:
        K.smooth_by_angle(ob, SMOOTH[p["id"]])
    return ob


def own(spec):
    return [p for p in spec["pieces"] if p.get("family") == FAMILY]


def builder_for(piece):
    return BUILDERS[piece["id"]]


def build_all():
    spec = K.load_spec()
    out = {}
    for p in own(spec):
        out[p["id"]] = finish_piece(p)
    return spec, out


def main(out_root):
    folder = os.path.join(out_root, "bath")
    os.makedirs(folder, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = K.load_spec()
    failed = False
    for p in own(spec):
        ob = finish_piece(p)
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
    print("BATH PIECES", "FAILED" if failed else "OK")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(argv[0] if argv else os.path.join(HERE, "..", "out"))
