"""Contact sheet of the smalls family.

Run: bash scripts/blender.sh --background --python art/smalls/preview.py -- out.png [width] [cycles|workbench] [item]
An item id as the 4th argument renders a close-up of that item (all looks).
"""
import bpy
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, ".."))
import importlib.util  # noqa: E402

spec = importlib.util.spec_from_file_location("smalls_pieces", os.path.join(HERE, "pieces.py"))
SP = importlib.util.module_from_spec(spec)
sys.modules["smalls_pieces"] = SP
spec.loader.exec_module(SP)
KIT = SP.KIT
F = SP.F

# (item, look, x, z, yaw, y) back wall at z = 1.0
LAYOUT = [
    ("hooks_wall_coat", 0, -2.2, 0.94, 0, 1.4), ("hooks_wall_coat", 1, -1.2, 0.94, 0, 1.4),
    ("plates_wall", 0, 0.0, 0.99, 0, 1.0), ("plates_wall", 1, 0.9, 0.99, 0, 1.0),
    ("plates_wall", 2, 1.8, 0.99, 0, 1.0),
    ("bench_shoe", 0, -2.0, 0.78, 0, 0), ("bench_shoe", 1, -0.9, 0.78, 0, 0), ("bench_shoe", 2, 0.2, 0.78, 0, 0),
    ("hamper_laundry", 0, 1.3, 0.5, 0, 0), ("hamper_laundry", 1, 2.0, 0.5, 0, 0),
    ("hamper_laundry", 2, 2.7, 0.5, 0, 0),
    ("vase_set", 0, -2.0, -0.3, 0, 0.39), ("vase_set", 1, -1.4, -0.3, 0, 0.39), ("vase_set", 2, -0.8, -0.3, 0, 0.39),
    ("fish_tank", 0, 0.4, -0.3, 0, 0.39), ("fish_tank", 1, 1.1, -0.3, 0, 0.39),
]
CLOSE = {
    "bench_shoe": (0, 0.78, 3, 1.2, 0.3), "hooks_wall_coat": (0, 0.94, 3, 1.5, 1.5),
    "plates_wall": (0, 0.99, 3, 1.5, 1.2), "vase_set": (0, 0, 3, 0.2, 0.15),
    "hamper_laundry": (0, 0.5, 3, 1.0, 0.35), "fish_tank": (0, 0, 3, 0.5, 0.15),
}


def see_through(objs):
    for ob in objs:
        for m in ob.data.materials:
            if m.name.startswith(("water", "glass")):
                b = m.node_tree.nodes["Principled BSDF"]
                b.inputs["Alpha"].default_value = 0.35 if m.name.startswith("water") else 0.2
                m.blend_method = "BLEND" if hasattr(m, "blend_method") else None


def main(out, width, engine, close=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = F.build_all()
    for ob in objs.values():
        bpy.context.scene.collection.objects.unlink(ob)
    if close:
        wall = close in ("hooks_wall_coat", "plates_wall")
        z0 = CLOSE[close][1]
        y0 = 1.0 if wall else 0.0
        n = len(next(i for i in F.items if i["id"] == close)["looks"])
        for k in range(n):
            sp = 0.85 if close in ("plates_wall", "hooks_wall_coat", "bench_shoe") else 0.6
            x = (k - (n - 1) / 2) * sp
            z = (0.98 if wall else 0.3)
            y = 0 if not wall else (1.0 if close == "plates_wall" else 1.2)
            if close in ("vase_set", "fish_tank"):
                y = 0.0
            made = F.assemble(objs, close, k, x, z, 0, y0=y)
            see_through(made)
        KIT.room(8, 3, back_z=1.05)
        tgt_y = {"plates_wall": 1.2, "hooks_wall_coat": 1.3, "bench_shoe": 0.25, "hamper_laundry": 0.35,
                 "vase_set": 0.15, "fish_tank": 0.15}[close]
        dist = {"plates_wall": 2.6, "hooks_wall_coat": 2.4, "bench_shoe": 2.4, "hamper_laundry": 1.8,
                "vase_set": 1.3, "fish_tank": 1.2}[close]
        KIT.render_scene(out, width, engine, (0.0, 0.3 - dist, tgt_y + dist * 0.35), (0.0, 0.3, tgt_y), lens=38)
        return
    for iid, look, x, z, yaw, y in LAYOUT:
        see_through(F.assemble(objs, iid, look, x, z, yaw, y0=y))
    KIT.room(8, 3, back_z=1.05)
    # a table for the vases and tanks
    tab = KIT.plain((0.55, 0.38, 0.22, 1), "table")
    KIT.slab(-1.4, 0.37, -0.3, 1.2, 0.04, 0.6, tab)
    KIT.slab(-1.4, 0.18, -0.3, 1.1, 0.36, 0.5, tab)
    KIT.slab(0.75, 0.37, -0.3, 1.2, 0.04, 0.6, tab)
    KIT.slab(0.75, 0.18, -0.3, 1.1, 0.36, 0.5, tab)
    KIT.render_scene(out, width, engine, (0.3, -4.8, 2.4), (0.3, 0.2, 1.0), lens=30)


if __name__ == "__main__":
    a = KIT.argv()
    main(os.path.abspath(a[0]) if a else os.path.join(HERE, "..", "out", "smalls", "preview.png"),
         int(a[1]) if len(a) > 1 else 800, a[2] if len(a) > 2 else "cycles", a[3] if len(a) > 3 else None)
