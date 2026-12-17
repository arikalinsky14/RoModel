"""Contact sheet of every dining catalog item, plus three table settings with chairs around them.

Run: bash scripts/blender.sh --background --python art/dining/preview.py -- [out.png] [width] [cycles|workbench]
Same assembly and light as the living sheet: each item is assembled from the pieces with the
pieces.json sockets and coloured from the catalog swatch. Back row: three settings (table plus chairs
rotated to face it). Front row: each item alone in its other swatches.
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
LV = _load("living_preview", os.path.join(HERE, "..", "living", "preview.py"))
DP = _load("dining_pieces", os.path.join(HERE, "pieces.py"))
from mathutils import Vector  # noqa: E402

K = DP.K


def place(spec, objs, item, swatch, x0, z0, turn=0.0):
    """Assemble an item with its root centre at Roblox (x0, z0), turned about y by `turn` radians."""
    by_id = {p["id"]: p for p in spec["pieces"]}
    world = []
    c, s_ = math.cos(turn), math.sin(turn)
    for part in item["parts"]:
        ob = objs[part["piece"]].copy()
        ob.data = objs[part["piece"]].data.copy()
        bpy.context.scene.collection.objects.link(ob)
        if "to" in part:
            b = world[part["to"] - 1]
            s = by_id[item["parts"][part["to"] - 1]["piece"]]["sockets"][part["socket"]]
            pos = (b[0] + s["x"], b[1] + s["y"], b[2] + s["z"])
        else:
            pos = (0.0, 0.0, 0.0)
        world.append(pos)
        # Blender x = Roblox x, Blender y = Roblox z; a turn t about up turns the front (-y) toward the compass
        bx = x0 + pos[0] * c - pos[2] * s_
        by = z0 + pos[0] * s_ + pos[2] * c
        ob.location = (bx, by, pos[1])
        ob.rotation_euler = (0, 0, turn)
        fin = swatch["finishes"][by_id[part["piece"]]["slot"]]
        ob.data.materials.clear()
        ob.data.materials.append(KV.material(fin["color"], fin["material"]))


def setting(spec, objs, items, table, tsw, chair, csw, cx, cz, sides):
    """Table at (cx, cz); sides is a list of (side, offset): side in 'n', 's', 'e', 'w'."""
    place(spec, objs, items[table], items[table]["swatches"][tsw], cx, cz)
    fp = by_size(spec, items[table])
    for side, off in sides:
        tuck = 0.17  # chair centre distance from the table edge (tucked in a little)
        if side == "n":  # +z side, chair faces -z (turn 0)
            place(spec, objs, items[chair], items[chair]["swatches"][csw], cx + off, cz + fp[1] / 2 + tuck, 0.0)
        elif side == "s":
            place(spec, objs, items[chair], items[chair]["swatches"][csw], cx + off, cz - fp[1] / 2 - tuck, math.pi)
        elif side == "e":
            place(spec, objs, items[chair], items[chair]["swatches"][csw], cx + fp[0] / 2 + tuck, cz + off, -math.pi / 2)
        else:
            place(spec, objs, items[chair], items[chair]["swatches"][csw], cx - fp[0] / 2 - tuck, cz + off, math.pi / 2)


def by_size(spec, item):
    by_id = {p["id"]: p for p in spec["pieces"]}
    s = by_id[item["parts"][0]["piece"]]["size"]
    return s["x"], s["z"]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec, objs = KV.KP.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    for src in (K.build_all()[1], LV.LP.build_all()[1], DP.build_all()[1]):
        for pid, ob in src.items():
            objs[pid] = ob
            bpy.context.scene.collection.objects.unlink(ob)
    items = {i["id"]: i for i in spec["catalog"]}

    # back row: three settings
    z_back = 2.3
    setting(spec, objs, items, "table_trestle", 0, "chair_spindle", 0, -3.9, z_back,
            [("n", -0.45), ("n", 0.45), ("s", -0.45), ("s", 0.45), ("e", 0.0), ("w", 0.0)])
    setting(spec, objs, items, "table_dining6", 0, "chair_dining", 0, 0.0, z_back,
            [("n", -0.45), ("n", 0.45), ("s", -0.45), ("s", 0.45), ("e", 0.0), ("w", 0.0)])
    # round table: four chairs on the circle
    cx = 3.9
    place(spec, objs, items["table_pedestal"], items["table_pedestal"]["swatches"][0], cx, z_back)
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        d = 0.6 + 0.17
        place(spec, objs, items["chair_dining"], items["chair_dining"]["swatches"][1],
              cx + math.cos(a) * d, z_back + math.sin(a) * d, a - math.pi / 2)

    # front row: items alone in the other swatches
    row = [("table_dining6", 1), ("table_pedestal", 1), ("chair_dining", 0), ("chair_dining", 1),
           ("chair_dining", 2), ("chair_spindle", 0), ("table_trestle", 0)]
    z_front = -0.4
    xs, x = [], 0.0
    for iid, _ in row:
        w = by_size(spec, items[iid])[0]
        x += w / 2
        xs.append(x)
        x += w / 2 + 0.3
    total = x - 0.3
    for (iid, sw), cx_ in zip(row, xs):
        place(spec, objs, items[iid], items[iid]["swatches"][sw], cx_ - total / 2, z_front)

    wallcol = KV.plain((0.82, 0.62, 0.60, 1), "wall")  # dusty rose, like the dining zone walls
    floorcol = KV.plain((0.76, 0.70, 0.60, 1), "floor")  # oatmeal carpet

    def slab(cx, cy, cz, sx, sy, sz, mat):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cz, cy))
        o = bpy.context.object
        o.scale = (sx, sz, sy)
        o.data.materials.append(mat)

    slab(0, -0.025, 0.5, 16, 0.05, 9, floorcol)
    slab(0, 1.4, 4.5, 16, 2.8, 0.06, wallcol)

    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.lens = 40
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = (0.0, -8.4, 6.6)
    tgt = Vector((0.0, 1.0, 0.3))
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
    out = a[0] if a else os.path.join(HERE, "..", "out", "dining", "preview.png")
    main(os.path.abspath(out), int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
