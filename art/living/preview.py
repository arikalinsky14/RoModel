"""Contact sheet of every living catalog item built by the living kit.

Run: bash scripts/blender.sh --background --python art/living/preview.py -- [out.png] [width] [cycles|workbench]
Same assembly and light as the kitchen sheet (it reuses its assemble and material helpers): each item
is assembled from the pieces with the pieces.json sockets and coloured from the catalog swatch.
Rows from the back wall forward: case goods and big sofas, loveseats and chairs, tables, consoles.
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
LP = _load("living_pieces", os.path.join(HERE, "pieces.py"))
from mathutils import Vector  # noqa: E402

K = LP.K

# (item id, swatch 1-based) left to right; rows run from the back wall to the front
ROWS = [
    [("armoire_oak", 1), ("sofa_floral", 1), ("sofa_track", 1), ("sofa_track", 4), ("bookshelf_open", 1),
     ("bookshelf_open", 2)],
    [("sofa_floral", 2), ("loveseat_track", 3), ("loveseat_track", 2), ("recliner_oak", 1),
     ("armchair_lounge", 1), ("armchair_lounge", 2), ("armchair_lounge", 3), ("sofa_track", 2)],
    [("coffee_oak", 1), ("coffee_rect", 1), ("coffee_rect", 2), ("coffee_round", 1), ("side_table", 1),
     ("side_table", 2), ("side_table", 3)],
    [("console_media", 1), ("console_media", 2), ("console_media", 3)],
]
ROW_Z = [2.8, 0.9, -0.7, -2.0]
GAP = 0.25


def size_of(spec, item):
    by_id = {p["id"]: p for p in spec["pieces"]}
    s = by_id[item["parts"][0]["piece"]]["size"]
    return s["x"], s["z"]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec, objs = KV.KP.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for src in (K.build_all()[1], LP.build_all()[1]):
        for pid, ob in src.items():
            objs[pid] = ob
            bpy.context.scene.collection.objects.unlink(ob)
    items = {i["id"]: i for i in spec["catalog"]}
    wall_z = ROW_Z[0] + 0.7

    for row, zc in zip(ROWS, ROW_Z):
        x = 0.0
        xs = []
        for iid, sw in row:
            w, _ = size_of(spec, items[iid])
            x += w / 2
            xs.append(x)
            x += w / 2 + GAP
        total = x - GAP
        for (iid, sw), cx in zip(row, xs):
            it = items[iid]
            KV.assemble(spec, objs, it, it["swatches"][sw - 1], cx - total / 2, zc, 0.0)

    wallcol = KV.plain((0.82, 0.77, 0.66, 1), "wall")  # almond beige, like the zone
    floorcol = KV.plain((0.76, 0.70, 0.60, 1), "floor")  # oatmeal carpet

    def slab(cx, cy, cz, sx, sy, sz, mat):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cz, cy))
        o = bpy.context.object
        o.scale = (sx, sz, sy)
        o.data.materials.append(mat)

    slab(0, -0.025, 0, 14, 0.05, 9, floorcol)
    slab(0, 1.4, wall_z + 0.03, 14, 2.8, 0.06, wallcol)

    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.lens = 38
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = (0.0, -9.0, 8.6) if len(ROWS) > 1 else (0.3, -2.2, 2.0)
    tgt = Vector((0.0, 0.2, 0.5)) if len(ROWS) > 1 else Vector((0, 0, 0.7))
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
    out = a[0] if a else os.path.join(HERE, "..", "out", "living", "preview.png")
    main(os.path.abspath(out), int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
