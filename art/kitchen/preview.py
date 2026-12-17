"""Contact sheet of every kitchen catalog item built by the kitchen kit.

Run: bash scripts/blender.sh --background --python art/kitchen/preview.py -- [out.png] [width] [cycles|workbench]
Each item is assembled from the pieces with the pieces.json sockets (like the Roblox assembler) and
coloured from the catalog swatch, so it shows what the player sees. Roblox-like light: one sun plus
flat grey ambient, Standard view transform.
"""
import bpy
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pieces as KP  # noqa: E402  (art/kitchen/pieces.py)
from mathutils import Vector  # noqa: E402

K = KP.K

# (item id, swatch index 1-based) left to right per row. Rows: back (against the wall), middle, front.
LAYOUT = [
    [("cab_sink90_oak", 1), ("cab_wall60_oak", 1), ("cab_sink90_shaker", 1), ("cab_wall60_shaker", 3),
     ("cab_base60_slab", 1), ("cab_pantry60_shaker", 2), ("cab_pantry60_shaker", 3)],
    [("fridge_almond", 1), ("range_almond", 1), ("dishwasher_almond", 1), ("cab_base60_slab", 2),
     ("cab_base60_slab", 3)],
    [("fridge_steel", 1), ("range_glass", 1), ("dishwasher_steel", 1), ("fridge_steel", 2)],
]
ROW_Z = [1.7, 0.0, -1.7]  # Roblox z of each row's centre line (back is +z)
ROW_GAP = [0.15, 0.2, 0.9]
ROW_SHIFT = [0.7, 0.0, 0.0]  # nudge the back row so the front fridge does not hide the oak sink
# a wall cabinet is drawn over the base item to its left in the same row (same x), not beside it
OVER = {"cab_wall60_oak", "cab_wall60_shaker"}

ROUGH = {"Metal": (0.5, 0.35), "Wood": (0.0, 0.7), "Marble": (0.0, 0.25), "SmoothPlastic": (0.0, 0.45)}
_mats = {}


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def material(color_hex, mat_name):
    key = (color_hex, mat_name)
    if key in _mats:
        return _mats[key]
    r, g, b = (int(color_hex[i:i + 2], 16) / 255.0 for i in (1, 3, 5))
    lin = (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), 1)
    m = bpy.data.materials.new("%s_%s" % (color_hex, mat_name))
    m.diffuse_color = lin
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    metal, rough = ROUGH.get(mat_name, (0.0, 0.6))
    bsdf.inputs["Base Color"].default_value = lin
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    m.metallic = metal
    m.roughness = rough
    _mats[key] = m
    return m


def plain(color, name):
    m = bpy.data.materials.new(name)
    m.diffuse_color = color
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = color
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
    return m


def assemble(spec, objs, item, swatch, x0, z0, y0=0.0):
    """Place one item with its base centre at Roblox (x0, y0, z0). Returns (w, d, height)."""
    by_id = {p["id"]: p for p in spec["pieces"]}
    world = []
    for part in item["parts"]:
        src = objs[part["piece"]]
        ob = src.copy()
        ob.data = src.data.copy()
        bpy.context.scene.collection.objects.link(ob)
        if "to" in part:
            parent = world[part["to"] - 1]
            s = by_id[item["parts"][part["to"] - 1]["piece"]]["sockets"][part["socket"]]
            pos = (parent[0] + s["x"], parent[1] + s["y"], parent[2] + s["z"])
        else:
            pos = (0.0, 0.0, 0.0)
        world.append(pos)
        ob.location = (x0 + pos[0], z0 + pos[2], y0 + pos[1])
        slot = by_id[part["piece"]]["slot"]
        fin = swatch["finishes"][slot]
        ob.data.materials.clear()
        ob.data.materials.append(material(fin["color"], fin["material"]))
    root = by_id[item["parts"][0]["piece"]]["size"]
    return root["x"], root["z"]


def main(out, width, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec, objs = KP.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    # the cabinet kit pieces the items reuse
    for pid, ob in K.build_all()[1].items():
        objs[pid] = ob
        bpy.context.scene.collection.objects.unlink(ob)
    items = {i["id"]: i for i in spec["catalog"]}

    for row, zc, gap, rshift in zip(LAYOUT, ROW_Z, ROW_GAP, ROW_SHIFT):
        entries = []  # (item id, swatch, x centre)
        x = 0.0
        for iid, sw in row:
            w = spec_w(spec, items[iid])
            if iid in OVER:
                entries.append((iid, sw, entries[-1][2]))
                continue
            x += w / 2
            entries.append((iid, sw, x))
            x += w / 2 + gap
        shift = (x - gap) / 2
        for iid, sw, cx in entries:
            it = items[iid]
            y0 = it.get("mountHeight") or 0.0
            if iid in OVER:
                zz = zc + (0.58 - 0.34) / 2
            else:
                zz = zc
            assemble(spec, objs, it, it["swatches"][sw - 1], cx - shift + rshift, zz, y0)

    # floor, back wall behind the back row, and short wall stubs behind wall cabinets
    wallcol = plain((0.80, 0.77, 0.68, 1), "wall")
    floorcol = plain((0.50, 0.44, 0.36, 1), "floor")

    def slab(cx, cy, cz, sx, sy, sz, mat):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(cx, cz, cy))
        o = bpy.context.object
        o.scale = (sx, sz, sy)
        o.data.materials.append(mat)

    slab(0, -0.025, 0, 12, 0.05, 9, floorcol)
    slab(0, 1.2, ROW_Z[0] + 0.32, 7.5, 2.4, 0.06, wallcol)

    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.lens = 40
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = (0.0, -8.2, 6.0)
    tgt = Vector((0.0, 0.2, 0.55))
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


def spec_w(spec, item):
    by_id = {p["id"]: p for p in spec["pieces"]}
    return by_id[item["parts"][0]["piece"]]["size"]["x"]


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    out = a[0] if a else os.path.join(HERE, "..", "out", "kitchen", "preview.png")
    main(os.path.abspath(out), int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles")
