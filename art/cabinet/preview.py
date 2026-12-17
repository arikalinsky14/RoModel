"""Showcase render: the 4 catalog items assembled from the pieces using pieces.json sockets.

Run: bash scripts/blender.sh --background --python art/cabinet/preview.py -- [out.png] [size] [workbench|cycles]
"""
import bpy
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import pieces as K  # noqa: E402
from mathutils import Vector  # noqa: E402


def assemble(spec, objs, item, origin):
    """Place an item's parts like the Roblox assembler: bottom centre of each piece at
    parent origin + socket offset. Returns the objects."""
    by_id = {p["id"]: p for p in spec["pieces"]}
    placed = []
    world = []  # (position in roblox frame) per part index starting at 1
    for i, part in enumerate(item["parts"]):
        src = objs[part["piece"]]
        ob = src.copy()
        ob.data = src.data
        bpy.context.scene.collection.objects.link(ob)
        if "to" in part:
            parent = world[part["to"] - 1]
            s = by_id[item["parts"][part["to"] - 1]["piece"]]["sockets"][part["socket"]]
            pos = (parent[0] + s["x"], parent[1] + s["y"], parent[2] + s["z"])
        else:
            pos = (0.0, 0.0, 0.0)
        world.append(pos)
        x, y, z = K.P(*pos)
        ob.location = (origin + x, y, z)
        placed.append(ob)
    return placed


def main(out, size, engine):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    spec, objs = K.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)

    x = -1.8
    for item in spec["catalog"]:
        if any(part["piece"] not in objs for part in item["parts"]):
            continue  # other families have their own preview
        w = [p for p in spec["pieces"] if p["id"] == item["parts"][0]["piece"]][0]["size"]["x"]
        x += w / 2
        assemble(spec, objs, item, x)
        x += w / 2 + 0.25

    # floor and back wall
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0, -0.001))
    fl = bpy.context.object
    fl.scale = (8, 5, 1)
    bpy.ops.mesh.primitive_plane_add(size=1, location=(0, 0.45, 1.5), rotation=(math.radians(90), 0, 0))
    wl = bpy.context.object
    wl.scale = (8, 3, 1)
    for o, c in ((fl, (0.72, 0.66, 0.58, 1)), (wl, (0.86, 0.84, 0.8, 1))):
        m = bpy.data.materials.new("bg")
        m.diffuse_color = c
        o.data.materials.append(m)

    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.lens = 40
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    co.location = (-1.9, -4.7, 2.1)
    tgt = Vector((0.1, 0.0, 0.4))
    co.rotation_euler = (tgt - co.location).to_track_quat("-Z", "Y").to_euler()
    sc.camera = co

    sc.render.resolution_x = size
    sc.render.resolution_y = int(size * 0.62)
    sc.view_settings.view_transform = "Standard"
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = out
    if engine == "cycles":
        sc.render.engine = "CYCLES"
        sc.cycles.device = "CPU"
        sc.cycles.samples = 24
        for name, loc, e in (("a", (-3, -4, 5), 140), ("b", (4, -3, 3), 60)):
            ld = bpy.data.lights.new(name, "AREA")
            ld.energy = e
            ld.size = 4
            lo = bpy.data.objects.new(name, ld)
            sc.collection.objects.link(lo)
            lo.location = loc
            lo.rotation_euler = (Vector((0, 0, 0.5)) - lo.location).to_track_quat("-Z", "Y").to_euler()
        sc.world = bpy.data.worlds.new("w")
        sc.world.color = (0.45, 0.45, 0.45)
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
    out = a[0] if a else os.path.join(K.HERE, "..", "out", "cabinet", "preview.png")
    main(os.path.abspath(out), int(a[1]) if len(a) > 1 else 512, a[2] if len(a) > 2 else "workbench")
