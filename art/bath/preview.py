"""Contact sheet of every bath catalog item built by the bath kit.

Run: bash scripts/blender.sh --background --python art/bath/preview.py -- [out.png] [width] [cycles|workbench]
Same assembly and light as the kitchen sheet (it reuses its assemble and material helpers): each item
is assembled from the pieces with the pieces.json sockets and coloured from the catalog swatch.
Back row against the wall: vanities and linen cabinets with wall items hung above; toilets in the middle;
tubs in front.
"""
import bpy
import importlib.util
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name, path):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    sys.modules[name] = mod
    spec.loader.exec_module(mod)
    return mod


KV = _load("kitchen_preview", os.path.join(HERE, "..", "kitchen", "preview.py"))
BP = _load("bath_pieces", os.path.join(HERE, "pieces.py"))
from mathutils import Vector  # noqa: E402

K = BP.K

# (item id, swatch 1-based)
BACK = [("vanity90_oak", 1), ("vanity90_shaker", 3), ("vanity60_float", 1), ("vanity60_float", 2),
        ("linen60_oak", 1), ("linen60_shaker", 1)]
# wall items hung above back row entry (index) or on free wall (index None) -> (item, swatch, back row idx)
WALL = [("mirror_plate", 1, 0), ("mirror_round", 2, 1), ("mirror_round", 1, 2),
        ("towel_bar_brass", 1, 3), ("towel_bar_slim", 1, None), ("towel_bar_slim", 2, None)]
FRONT = [("toilet_almond", 1), ("toilet_white", 1), ("toilet_white", 3), ("tub_almond", 1), ("tub_white", 1),
         ("tub_white", 3)]
Z_BACK, Z_FRONT = 1.9, -1.4
GAP = 0.2


def size_of(spec, item):
    by_id = {p["id"]: p for p in spec["pieces"]}
    s = by_id[item["parts"][0]["piece"]]["size"]
    return s["x"], s["z"]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec, objs = KV.KP.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for src in (K.build_all()[1], BP.build_all()[1]):
        for pid, ob in src.items():
            objs[pid] = ob
            bpy.context.scene.collection.objects.unlink(ob)
    items = {i["id"]: i for i in spec["catalog"]}
    wall_z = Z_BACK + 0.3

    def row_positions(row):
        x, pos = 0.0, []
        for iid, sw in row:
            w, _ = size_of(spec, items[iid])
            x += w / 2
            pos.append(x)
            x += w / 2 + GAP
        return pos, x - GAP

    # back row, then the free-wall items continue to the right
    pos, total = row_positions(BACK)
    free = [w for w in WALL if w[2] is None]
    xr = total + 0.5
    free_x = []
    for iid, sw, _ in free:
        w, _ = size_of(spec, items[iid])
        free_x.append(xr + w / 2)
        xr += w + 0.3
    shift = xr / 2 - 0.3

    for (iid, sw), cx in zip(BACK, pos):
        it = items[iid]
        w, d = size_of(spec, it)
        KV.assemble(spec, objs, it, it["swatches"][sw - 1], cx - shift, wall_z - d / 2, it.get("mountHeight") or 0.0)
    fi = 0
    for iid, sw, anchor in WALL:
        it = items[iid]
        w, d = size_of(spec, it)
        if anchor is None:
            cx = free_x[fi]
            fi += 1
        else:
            cx = pos[anchor]
        KV.assemble(spec, objs, it, it["swatches"][sw - 1], cx - shift, wall_z - d / 2, it["mountHeight"])
    wall_f = Z_FRONT + 0.4
    p, t = row_positions(FRONT)
    for (iid, sw), cx in zip(FRONT, p):
        it = items[iid]
        w, d = size_of(spec, it)
        KV.assemble(spec, objs, it, it["swatches"][sw - 1], cx - t / 2, wall_f - d / 2, 0.0)

    wallcol = KV.plain((0.72, 0.60, 0.60, 1), "wall")  # dusty rose
    floorcol = KV.plain((0.62, 0.52, 0.56, 1), "floor")  # mauve tile

    def slab(cx, cy, cz, sx, sy, sz, mat):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cz, cy))
        o = bpy.context.object
        o.scale = (sx, sz, sy)
        o.data.materials.append(mat)

    slab(0, -0.025, 0, 14, 0.05, 9, floorcol)
    slab(0, 1.4, wall_z + 0.03, 12, 2.8, 0.06, wallcol)
    slab(0, 0.8, wall_f + 0.03, t + 0.6, 1.6, 0.06, wallcol)

    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.lens = 45
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = (0.0, -8.4, 6.2)
    tgt = Vector((0.0, 0.3, 0.6))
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
        sc.cycles.samples = 24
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


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = a[0] if a else os.path.join(HERE, "..", "out", "bath", "preview.png")
    main(os.path.abspath(out), int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
