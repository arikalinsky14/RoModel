"""Cabinet piece kit. One builder per piece id, sizes read from art/out/pieces.json.

Run: bash scripts/blender.sh --background --python art/cabinet/pieces.py -- art/out
Modelling frame: Blender Z up, width along X, front facing -Y. Builders place parts with
Roblox-style coordinates (x right, y up, z back, front = -z) through `P`, so the numbers match
pieces.json; `P` maps them to Blender as (x, z, y). Origin = base centre of the bounding box.
"""
import bpy
import bmesh
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PIECES_JSON = os.path.join(HERE, "..", "out", "pieces.json")
STUD = 0.28

COLORS = {
    "paint": (0.93, 0.91, 0.85, 1),
    "wood": (0.62, 0.40, 0.19, 1),
    "stone": (0.80, 0.80, 0.78, 1),
    "brass": (0.80, 0.62, 0.22, 1),
    "black": (0.06, 0.06, 0.07, 1),
    "laminate": (0.74, 0.70, 0.60, 1),
    "quartz": (0.90, 0.90, 0.92, 1),
}


def load_spec():
    with open(PIECES_JSON) as f:
        return json.load(f)


def P(x, y, z):
    """Roblox-frame meters to Blender local."""
    return (x, z, y)


def box(bm, cx, cy, cz, sx, sy, sz, bevel=0.002, seg=1):
    """Axis-aligned box centred at (cx, cy, cz) in Roblox frame, bevelled edges."""
    res = bmesh.ops.create_cube(bm, size=1.0)
    verts = res["verts"]
    for v in verts:
        v.co.x = v.co.x * sx + cx
        v.co.y = v.co.y * sz + cz
        v.co.z = v.co.z * sy + cy
    b = min(bevel, min(sx, sy, sz) * 0.3)
    if b > 0.0002:
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=b, segments=seg, profile=0.5, affect="EDGES")
    return verts


def frustum(bm, cx, cy, z_base, z_top, sx, sy, inset, bevel=0.0015):
    """Raised panel: wide face at z_base, smaller face at z_top (toward -z = front)."""
    res = bmesh.ops.create_cube(bm, size=1.0)
    for v in res["verts"]:
        front = v.co.y < 0  # Blender -Y is front (-z)
        w = sx - (2 * inset if front else 0)
        h = sy - (2 * inset if front else 0)
        zz = z_top if front else z_base
        v.co.x = v.co.x * w + cx
        v.co.z = v.co.z * h + cy
        v.co.y = zz
    return res["verts"]


def finish(name, bm, slot, color):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    mat = bpy.data.materials.new(slot)
    mat.diffuse_color = color
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = color
        bsdf.inputs["Roughness"].default_value = 0.5
    me.materials.append(mat)
    for p in me.polygons:
        p.use_smooth = False
    return ob


# frames ---------------------------------------------------------------------------------

def build_frame(spec):
    w, h, d = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    t = 0.018
    toe = 0.1
    # side panels, full height and depth
    for sx in (-1, 1):
        box(bm, sx * (w / 2 - t / 2), h / 2, 0, t, h, d, bevel=0.002)
    inner = w - 2 * t + 0.002
    # back panel
    box(bm, 0, (h + toe) / 2, d / 2 - 0.006, inner, h - toe, 0.012, bevel=0.0008)
    # bottom shelf
    box(bm, 0, toe + t / 2, 0, inner, t, d - 0.02, bevel=0.0015)
    # toe kick board, recessed 5 cm
    box(bm, 0, toe / 2, -d / 2 + 0.065, inner, toe, 0.018, bevel=0.0015)
    # top front and back rails (visible above the door)
    box(bm, 0, h - 0.025, -d / 2 + 0.04, inner, 0.05, 0.08, bevel=0.0015)
    box(bm, 0, h - 0.025, d / 2 - 0.04, inner, 0.05, 0.08, bevel=0.0015)
    if w > 0.7:  # centre stile for the 90 cm frame
        box(bm, 0, (h + toe) / 2 - 0.025, -d / 2 + 0.01, 0.03, h - toe - 0.05, 0.02, bevel=0.0015)
    return finish(spec["id"], bm, "paint", COLORS["paint"])


# doors ----------------------------------------------------------------------------------

def door_parts(bm, w, h, t, rail):
    """Frame of stiles and rails, returns inner opening (w, h) and its centre y."""
    box(bm, -(w / 2 - rail / 2), h / 2, 0, rail, h, t, bevel=0.0018)
    box(bm, (w / 2 - rail / 2), h / 2, 0, rail, h, t, bevel=0.0018)
    iw = w - 2 * rail
    box(bm, 0, rail / 2, 0, iw + 0.002, rail, t, bevel=0.0018)
    box(bm, 0, h - rail / 2, 0, iw + 0.002, rail, t, bevel=0.0018)
    return iw + 0.004, h - 2 * rail + 0.004


def build_door_raised(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    rail = 0.065
    ow, oh = door_parts(bm, w, h, t, rail)
    # flat panel behind, then the bevelled raised field on top of it
    box(bm, 0, h / 2, t / 2 - 0.0035, ow, oh, 0.007, bevel=0.0005)
    frustum(bm, 0, h / 2, -0.002, -0.0085, ow - 0.002, oh - 0.002, 0.016)
    return finish(spec["id"], bm, "wood", COLORS["wood"])


def build_door_shaker(spec):
    w, h, t = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    rail = 0.062
    ow, oh = door_parts(bm, w, h, t, rail)
    box(bm, 0, h / 2, 0.0035, ow, oh, 0.006, bevel=0.0004)  # flat recessed panel, front at -0.0005
    return finish(spec["id"], bm, "paint", COLORS["paint"])


# handles --------------------------------------------------------------------------------

def build_knob(spec):
    s = spec["size"]["x"]
    bm = bmesh.new()
    # full sphere, bbox exactly s^3, bottom at y=0, back touching the door plane
    bmesh.ops.create_uvsphere(bm, u_segments=12, v_segments=8, radius=0.5)
    for v in bm.verts:
        v.co.x *= s
        v.co.y = v.co.y * s
        v.co.z = v.co.z * s + s / 2
    return finish(spec["id"], bm, "metal", COLORS["brass"])


def build_pull(spec):
    sx, sy, sz = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    # bar on the front (-z), two posts toward the door (+z)
    box(bm, 0, sy / 2, -sz / 2 + 0.006, sx, sy, 0.012, bevel=0.0015)
    for y in (0.02, sy - 0.02):
        box(bm, 0, y, 0.006, sx * 0.8, 0.016, sz - 0.012, bevel=0.001)
    return finish(spec["id"], bm, "metal", COLORS["black"])


# tops -----------------------------------------------------------------------------------

def build_top(spec):
    sx, sy, sz = spec["size"]["x"], spec["size"]["y"], spec["size"]["z"]
    bm = bmesh.new()
    if "laminate" in spec["id"]:
        box(bm, 0, sy / 2, 0, sx, sy, sz, bevel=0.0055, seg=2)
        col = COLORS["laminate"]
    else:
        box(bm, 0, sy / 2, 0, sx, sy, sz, bevel=0.0018)
        col = COLORS["quartz"]
    return finish(spec["id"], bm, "stone", col)


def builder_for(piece):
    i = piece["id"]
    if i.startswith("frame_"):
        return build_frame
    if i.startswith("door_raised"):
        return build_door_raised
    if i.startswith("door_shaker"):
        return build_door_shaker
    if i.startswith("knob_"):
        return build_knob
    if i.startswith("pull_"):
        return build_pull
    if i.startswith("top_"):
        return build_top
    raise ValueError(i)


def bbox(ob):
    xs, ys, zs = zip(*[v.co[:] for v in ob.data.vertices])
    return (min(xs), max(xs)), (min(zs), max(zs)), (min(ys), max(ys))  # x, up, depth (blender y)


def check_piece(ob, spec):
    """Verify size within 2 mm, centred on x and depth, bottom at 0. Returns problems."""
    (x0, x1), (u0, u1), (d0, d1) = bbox(ob)
    s = spec["size"]
    bad = []
    for label, got, want in (("x", x1 - x0, s["x"]), ("y", u1 - u0, s["y"]), ("z", d1 - d0, s["z"])):
        if abs(got - want) > 0.002:
            bad.append("%s size %.4f want %.4f" % (label, got, want))
    if abs(x0 + x1) > 0.002:
        bad.append("x not centred")
    if abs(d0 + d1) > 0.002:
        bad.append("depth not centred")
    if abs(u0) > 0.001:
        bad.append("bottom not at 0")
    return bad


# smooth shading (crease angle in degrees) for the rounded pieces; every other piece stays flat shaded
SMOOTH = {"knob_brass": 50}


def own(spec):
    """Pieces this script builds (family cabinet; older pieces.json files had no family)."""
    return [p for p in spec["pieces"] if p.get("family", "cabinet") == "cabinet"]


def build_all(prefix=""):
    spec = load_spec()
    out = {}
    for p in own(spec):
        ob = builder_for(p)(p)
        ob.name = prefix + p["id"]
        if p["id"] in SMOOTH:
            smooth_by_angle(ob, SMOOTH[p["id"]])
        out[p["id"]] = ob
    return spec, out


def smooth_by_angle(ob, deg):
    """Smooth shading with edges sharper than deg degrees kept hard (split normals; same triangles)."""
    me = ob.data
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(deg))


def export_one(ob, path, smooth=False):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    # forward 'Z' (not '-Z'): puts Blender -Y (front) on file -Z. Verified in the report.
    # 0.01/0.28 with apply_unit_scale writes file units = studs (metres / 0.28).
    bpy.ops.export_scene.fbx(
        filepath=path,
        use_selection=True,
        axis_forward="Z",
        axis_up="Y",
        apply_unit_scale=True,
        global_scale=0.01 / STUD,
        bake_space_transform=True,
        object_types={"MESH"},
        mesh_smooth_type="EDGE" if smooth else "FACE",
        add_leaf_bones=False,
        use_mesh_modifiers=True,
    )


def main(out_root):
    folder = os.path.join(out_root, "cabinet")
    os.makedirs(folder, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec = load_spec()
    failed = False
    for p in own(spec):
        ob = builder_for(p)(p)
        ob.name = p["id"]
        if p["id"] in SMOOTH:
            smooth_by_angle(ob, SMOOTH[p["id"]])
        problems = check_piece(ob, p)
        mats = [m.name.split(".")[0] for m in ob.data.materials]
        if mats != [p["slot"]]:
            problems.append("material %s want %s" % (mats, p["slot"]))
        if problems:
            failed = True
            print("PIECE FAIL", p["id"], problems)
        export_one(ob, os.path.join(folder, p["id"] + ".fbx"), smooth=p["id"] in SMOOTH)
        mat = ob.data.materials[0]
        bpy.data.objects.remove(ob)
        bpy.data.materials.remove(mat)
    print("PIECES", "FAILED" if failed else "OK")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(argv[0] if argv else os.path.join(HERE, "..", "out"))
