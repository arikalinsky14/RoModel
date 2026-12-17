"""Contact sheet of every lights and decor catalog item built by the decor kit.

Run: bash scripts/blender.sh --background --python art/decor/preview.py -- [out.png] [width] [cycles|workbench] [close]
Same assembly and light as the kitchen sheet (it reuses its assemble and material helpers): each item
is assembled from the pieces with the pieces.json sockets and coloured from the catalog swatch.
Back wall: prints, sconces and the light bar at their mount heights; then floor lamps and plants; then
surface decor on a plinth; then the rugs flat on the floor.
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
DP = _load("decor_pieces", os.path.join(HERE, "pieces.py"))
from mathutils import Vector  # noqa: E402

GAP = 0.35
WALL_Z = 3.4
# (item id, swatch 1-based, extra gap after)
WALL = [("print_brass", 1, 0), ("print_black", 1, 0), ("print_black", 2, 0), ("print_black", 3, 0.4),
        ("wall_sconce", 1, 0), ("wall_sconce", 2, 0.4), ("light_bar", 1, 0)]
FLOOR = [("floor_lamp_brass", 1, 0), ("floor_lamp_arc", 1, 0.9), ("floor_lamp_arc", 2, 0.9), ("plant_silk", 1, 0),
         ("plant_fiddle", 1, 0), ("plant_fiddle", 2, 0), ("plant_snake", 1, 0), ("plant_snake", 3, 0)]
TABLE = [("table_lamp", 1, 0), ("table_lamp", 2, 0), ("table_lamp", 3, 0), ("plant_pothos", 1, 0),
         ("plant_pothos", 2, 0), ("plant_succulent", 1, 0), ("plant_succulent", 2, 0), ("books_vase", 1, 0),
         ("books_vase", 2, 0)]
RUGS = [("rug_rect", 1, 0), ("rug_rect", 2, 0), ("rug_rect", 3, 0), ("rug_rect", 4, 0)]
ROUND = [("rug_round", 1, 0), ("rug_round", 2, 0)]
TABLE_H = 0.75
# close-up of the five plants: (item, swatch, extra gap); the two small ones stand on a plinth
CLOSE = [("plant_silk", 1, 0), ("plant_fiddle", 1, 0), ("plant_snake", 1, 0), ("plant_pothos", 1, 0),
         ("plant_succulent", 1, 0)]
SMALL_H = 0.3


def size_of(spec, item):
    by_id = {p["id"]: p for p in spec["pieces"]}
    s = by_id[item["parts"][0]["piece"]]["size"]
    return s["x"], s["z"]


def layout(spec, items, row):
    x, pos = 0.0, []
    for iid, sw, extra in row:
        w, _ = size_of(spec, items[iid])
        x += w / 2
        pos.append(x)
        x += w / 2 + GAP + extra
    return pos, x - GAP


def main(out, width, engine, close=False):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec, objs = DP.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    items = {i["id"]: i for i in spec["catalog"]}

    def put(row, zc, y0=0.0, wall=False):
        pos, total = layout(spec, items, row)
        for (iid, sw, extra), cx in zip(row, pos):
            it = items[iid]
            w, d = size_of(spec, it)
            z = zc - d / 2 if wall else zc
            KV.assemble(spec, objs, it, it["swatches"][sw - 1], cx - total / 2, z,
                        (it.get("mountHeight") or 0.0) if wall else y0)
        return total

    if close:
        pos, total = layout(spec, items, CLOSE)
        for (iid, sw, extra), cx in zip(CLOSE, pos):
            it = items[iid]
            KV.assemble(spec, objs, it, it["swatches"][sw - 1], cx - total / 2, 0.0,
                        SMALL_H if iid in ("plant_pothos", "plant_succulent") else 0.0)
        tw = 0.0
    else:
        put(WALL, WALL_Z, wall=True)
        put(FLOOR, 1.9)
        tw = put(TABLE, 0.2, y0=TABLE_H)
        put(RUGS, -1.9)
        put(ROUND, -4.0)

    wallcol = KV.plain((0.82, 0.77, 0.66, 1), "wall")  # almond beige, like the living zone
    floorcol = KV.plain((0.76, 0.70, 0.60, 1), "floor")  # oatmeal carpet
    plinth = KV.plain((0.62, 0.50, 0.36, 1), "plinth")  # oak plinth for the surface items

    def slab(cx, cy, cz, sx, sy, sz, mat):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cz, cy))
        o = bpy.context.object
        o.scale = (sx, sz, sy)
        o.data.materials.append(mat)

    slab(0, -0.025, -0.5, 18, 0.05, 11, floorcol)
    slab(0, 1.4, WALL_Z + 0.03, 18, 2.8, 0.06, wallcol)
    if close:
        for cx in layout(spec, items, CLOSE)[0][3:]:
            slab(cx - layout(spec, items, CLOSE)[1] / 2, SMALL_H / 2 - 0.01, 0.0, 0.3, SMALL_H - 0.02, 0.3, plinth)
    else:
        slab(0, TABLE_H / 2 - 0.01, 0.2, tw + 0.3, TABLE_H - 0.02, 0.5, plinth)

    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.lens = 36
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = (0.0, -3.6, 1.4) if close else (0.0, -10.0, 8.4)
    tgt = Vector((0.0, 0.0, 0.5)) if close else Vector((0.0, 0.3, 0.7))
    co.rotation_euler = (tgt - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co

    sc.render.resolution_x = width
    sc.render.resolution_y = int(width * (0.625 if close else 0.75))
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
    out = a[0] if a else os.path.join(HERE, "..", "out", "decor", "preview.png")
    main(os.path.abspath(out), int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles",
         len(a) > 3 and a[3] == "close")
