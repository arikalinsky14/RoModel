"""Shared kit for the phase 5 families (bedroom, laundry, closet, doors).

Run through the family scripts, for example:
    bash scripts/blender.sh --background --python art/bedroom/pieces.py -- art/out
    bash scripts/blender.sh --background --python art/bedroom/preview.py -- out.png 800 cycles

A family registers pieces (one mesh, one material slot each) and items (a list of parts, at most 6).
Geometry is written in the Roblox frame (x right, y up, z back, front = -z) in the coordinates of the
finished item (origin at the floor centre; wall and door items say where their origin is). Every piece
is then re-centred (x and z centred, bottom at y 0) and the natural centre it had in the item is kept,
so item part offsets come from the geometry and are never typed by hand. Pieces that two items share
(bed rails, hinge set) are built once and given an explicit offset in the second item.
Besides the FBX files the run writes art/out/<family>/items.json (pieces with size, slot and triangles;
items with parts, offsets, size and suggested looks) which tricount.py checks (3,000 triangles and
6 parts per item). Nothing here registers catalog items; a Luau task does that from items.json.
"""
import bpy
import bmesh
import importlib.util
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name, rel):
    spec = importlib.util.spec_from_file_location(name, os.path.join(HERE, rel))
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    spec.loader.exec_module(mod)
    return mod


LV = _load("living_pieces", "../living/pieces.py")
KK = LV.KK
K = LV.K
box, cyl, to_bl = K.box, KK.cyl, KK.to_bl
lathe, hull, post, soft = LV.lathe, LV.hull, LV.post, LV.soft
from mathutils import Vector  # noqa: E402

MAX_PARTS = 6
ITEM_TRIS = 3000

# default colour per slot (sRGB hex), the era palette of docs/design/house-1990s.md
HEX = {
    "wood": "#C98E4B",
    "paint": "#E8DEC8",
    "metal": "#C9A13A",
    "steel": "#B8BBBE",
    "fabric": "#C99A9A",
    "linen": "#EFE8D8",
    "glass": "#2A2F33",
    "knob": "#3A342C",
}
# slot -> (metallic, roughness) for preview materials, as the Roblox Material choice will read
SURF = {
    "wood": (0.0, 0.55),
    "paint": (0.0, 0.35),
    "metal": (0.9, 0.3),
    "steel": (0.8, 0.35),
    "fabric": (0.0, 0.95),
    "linen": (0.0, 0.95),
    "glass": (0.0, 0.1),
    "knob": (0.0, 0.5),
}


def lin(h):
    def f(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    r, g, b = (int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
    return (f(r), f(g), f(b), 1.0)


def material(hex_, slot, name=None):
    m = bpy.data.materials.new(name or slot)
    c = lin(hex_)
    m.diffuse_color = c
    m.use_nodes = True
    b = m.node_tree.nodes.get("Principled BSDF")
    metal, rough = SURF.get(slot, (0.0, 0.6))
    b.inputs["Base Color"].default_value = c
    b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    return m


def tube_x(bm, x0, x1, cy, cz, r, seg=10):
    """Round bar along x between x0 and x1 at (y cy, z cz), Roblox frame."""
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=x1 - x0)
    for v in res["verts"]:
        # cone axis is Blender z; turn it to Blender x
        ax, a1, a2 = v.co.z, v.co.x, v.co.y
        v.co = Vector(((x0 + x1) / 2 + ax, cz + a2, cy + a1))
    return res["verts"]


def tube_z(bm, z0, z1, cx, cy, r, seg=8):
    res = bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=z1 - z0)
    for v in res["verts"]:
        ax, a1, a2 = v.co.z, v.co.x, v.co.y
        v.co = Vector((cx + a1, (z0 + z1) / 2 + ax, cy + a2))
    return res["verts"]


def ball(bm, cx, cy, cz, r, u=8, v_=6, sy=1.0):
    res = bmesh.ops.create_uvsphere(bm, u_segments=u, v_segments=v_, radius=r)
    for v in res["verts"]:
        v.co = Vector((cx + v.co.x, cz + v.co.y, cy + v.co.z * sy))
    return res["verts"]


smooth_by_angle = K.smooth_by_angle


class Rel(float):
    """In an explicit part offset: the natural coordinate plus this amount."""


class Family:
    def __init__(self, name):
        self.name = name
        self.pdefs = {}  # id -> (slot, fn)
        self.order = []
        self.nat = {}  # id -> (cx, ybottom, cz) in the item frame it was drawn in
        self.size = {}
        self.items = []
        self.smooth = {}

    def piece(self, pid, slot, fn, smooth=None):
        """smooth: None keeps flat shading (default, output unchanged). A number is the crease angle in
        degrees: faces are shaded smooth and edges sharper than that stay hard (normals are exported)."""
        self.pdefs[pid] = (slot, fn)
        self.smooth[pid] = smooth
        self.order.append(pid)

    def item(self, iid, category, parts, looks, expect=None, dated=False, mount="floor", kind=None,
             note=""):
        """parts: list of piece id, or (piece id, (x, y, z)) with the base centre offset in the item frame.
        looks: list of (name, {slot: hex}) suggested swatches. expect: (sx, sy, sz) item size to assert."""
        self.items.append(dict(id=iid, category=category, parts=parts, looks=looks, expect=expect,
                               dated=dated, mount=mount, kind=kind, note=note))

    # building ---------------------------------------------------------------------------
    def build(self, pid):
        slot, fn = self.pdefs[pid]
        bm = bmesh.new()
        fn(bm)
        xs = [v.co.x for v in bm.verts]
        ys = [v.co.y for v in bm.verts]  # Roblox z
        zs = [v.co.z for v in bm.verts]  # Roblox y
        cx, cz, y0 = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)
        for v in bm.verts:
            v.co.x -= cx
            v.co.y -= cz
            v.co.z -= y0
        self.nat[pid] = (cx, y0, cz)
        self.size[pid] = (max(xs) - min(xs), max(zs) - min(zs), max(ys) - min(ys))
        ob = K.finish(pid, bm, slot, K.COLORS.get("paint"))
        ob.data.materials.clear()
        ob.data.materials.append(material(HEX[slot], slot))
        ob.name = pid
        ang = self.smooth.get(pid)
        if ang is not None:
            smooth_by_angle(ob, ang)
        return ob

    def build_all(self):
        out = {}
        for pid in self.order:
            out[pid] = self.build(pid)
        return out

    def offset(self, part):
        if isinstance(part, str):
            return part, self.nat[part]
        nat = self.nat[part[0]]
        return part[0], tuple(nat[i] if part[1][i] is None else (nat[i] + float(part[1][i]) if isinstance(part[1][i], Rel)
                                                       else part[1][i]) for i in range(3))

    def item_bounds(self, it):
        lo = [1e9] * 3
        hi = [-1e9] * 3
        for part in it["parts"]:
            pid, at = self.offset(part)
            sx, sy, sz = self.size[pid]
            for a, (c, h) in enumerate(((at[0], sx / 2), (at[1] + sy / 2, sy / 2), (at[2], sz / 2))):
                lo[a] = min(lo[a], c - h)
                hi[a] = max(hi[a], c + h)
        return lo, hi

    def check(self):
        bad = []
        for it in self.items:
            if len(it["parts"]) > MAX_PARTS:
                bad.append("%s has %d parts" % (it["id"], len(it["parts"])))
            if it["expect"]:
                lo, hi = self.item_bounds(it)
                got = [hi[i] - lo[i] for i in range(3)]
                for g, w, ax in zip(got, it["expect"], "xyz"):
                    if abs(g - w) > 0.012:
                        bad.append("%s size %s %.3f want %.3f" % (it["id"], ax, g, w))
        return bad

    def export(self, out_root):
        folder = os.path.join(out_root, self.name)
        os.makedirs(folder, exist_ok=True)
        bpy.ops.wm.read_factory_settings(use_empty=True)
        objs = self.build_all()
        taken = set()
        for fam in os.listdir(out_root):
            p = os.path.join(out_root, fam)
            if fam != self.name and os.path.isdir(p):
                taken.update(os.path.splitext(f)[0] for f in os.listdir(p) if f.endswith(".fbx"))
        bad = ["piece id %s already exported by another family" % p for p in self.order if p in taken]
        bad += self.check()
        meta_pieces = []
        for pid, ob in objs.items():
            me = ob.data
            me.calc_loop_triangles()
            tris = len(me.loop_triangles)
            if self.smooth.get(pid) is not None:
                K.export_one(ob, os.path.join(folder, pid + ".fbx"), smooth=True)
            else:
                K.export_one(ob, os.path.join(folder, pid + ".fbx"))
            s = self.size[pid]
            meta_pieces.append(dict(id=pid, slot=self.pdefs[pid][0], tris=tris,
                                    size=dict(x=round(s[0], 4), y=round(s[1], 4), z=round(s[2], 4))))
        tri = {p["id"]: p["tris"] for p in meta_pieces}
        meta_items = []
        for it in self.items:
            lo, hi = self.item_bounds(it)
            parts = []
            for part in it["parts"]:
                pid, at = self.offset(part)
                parts.append(dict(piece=pid, slot=self.pdefs[pid][0],
                                  at=dict(x=round(at[0], 4), y=round(at[1], 4), z=round(at[2], 4))))
            total = sum(tri[p["piece"]] for p in parts)
            if total > ITEM_TRIS:
                bad.append("%s has %d triangles" % (it["id"], total))
            meta_items.append(dict(
                id=it["id"], category=it["category"], dated=it["dated"], mount=it["mount"], kind=it["kind"],
                note=it["note"], tris=total, parts=parts,
                size=dict(x=round(hi[0] - lo[0], 4), y=round(hi[1] - lo[1], 4), z=round(hi[2] - lo[2], 4)),
                bounds=dict(min=[round(v, 4) for v in lo], max=[round(v, 4) for v in hi]),
                looks=[dict(name=n, colors=c) for n, c in it["looks"]]))
        with open(os.path.join(folder, "items.json"), "w") as f:
            json.dump(dict(family=self.name, pieces=meta_pieces, items=meta_items), f, indent=1)
            f.write("\n")
        print("%-28s %6s" % ("piece", "tris"))
        for p in meta_pieces:
            print("%-28s %6d  %s  %.3f x %.3f x %.3f" % (p["id"], p["tris"], p["slot"], p["size"]["x"],
                                                          p["size"]["y"], p["size"]["z"]))
        print("%-28s %6s" % ("item", "tris"))
        for i in meta_items:
            print("%-28s %6d  parts %d  %.3f x %.3f x %.3f" % (i["id"], i["tris"], len(i["parts"]),
                                                                i["size"]["x"], i["size"]["y"], i["size"]["z"]))
        for b in bad:
            print("FAIL", b)
        print(self.name.upper(), "PIECES", "FAILED" if bad else "OK")
        if bad:
            sys.exit(1)

    # preview ----------------------------------------------------------------------------
    def assemble(self, objs, iid, look, x0, z0, yaw=0.0, y0=0.0):
        it = next(i for i in self.items if i["id"] == iid)
        colors = it["looks"][look][1]
        cy, sy_ = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        made = []
        for part in it["parts"]:
            pid, at = self.offset(part)
            slot = self.pdefs[pid][0]
            src = objs[pid]
            ob = src.copy()
            ob.data = src.data.copy()
            bpy.context.scene.collection.objects.link(ob)
            ax, az = at[0], at[2]
            # yaw about the item origin (Roblox x, z)
            rx, rz = ax * cy - az * sy_, ax * sy_ + az * cy
            ob.location = (x0 + rx, z0 + rz, y0 + at[1])
            ob.rotation_euler = (0, 0, math.radians(yaw))
            ob.data.materials.clear()
            ob.data.materials.append(material(colors.get(slot, HEX[slot]), slot))
            made.append(ob)
        return made


def plain(color, name):
    m = bpy.data.materials.new(name)
    m.diffuse_color = color
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = color
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    return m


def slab(cx, cy, cz, sx, sy, sz, mat):
    """Preview prop box (Roblox frame, centre and size)."""
    bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cz, cy))
    o = bpy.context.object
    o.scale = (sx, sz, sy)
    o.data.materials.append(mat)
    return o


def render_scene(out, width, engine, cam_loc, cam_target, lens=38):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.lens = lens
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = cam_loc
    tgt = Vector(cam_target)
    co.rotation_euler = (tgt - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co
    sc.render.resolution_x = width
    sc.render.resolution_y = int(width * 0.75)
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = out
    sc.world = bpy.data.worlds.new("w")
    sc.world.use_nodes = True
    bg = sc.world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.3, 0.3, 0.3, 1)
    bg.inputs["Strength"].default_value = 1.0
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 3.0
    sun.angle = math.radians(8)
    so = bpy.data.objects.new("sun", sun)
    sc.collection.objects.link(so)
    so.rotation_euler = (math.radians(45), 0, math.radians(-35))
    if engine == "cycles":
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 16
        sc.cycles.use_denoising = False
        sc.cycles.max_bounces = 3
    else:
        sc.render.engine = "BLENDER_WORKBENCH"
        sh = sc.display.shading
        sh.light = "STUDIO"
        sh.color_type = "MATERIAL"
        sh.show_cavity = False
        sh.show_shadows = False
    bpy.ops.render.render(write_still=True)


def room(width, depth, wall_h=2.6, back_z=None):
    """Oatmeal carpet floor and one almond back wall for the preview."""
    floor = plain((0.50, 0.42, 0.30, 1), "floor")
    wall = plain((0.66, 0.58, 0.42, 1), "wall")
    slab(0, -0.025, 0, width, 0.05, depth, floor)
    slab(0, wall_h / 2, (back_z if back_z is not None else depth / 2) + 0.03, width, wall_h, 0.06, wall)


def argv():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
