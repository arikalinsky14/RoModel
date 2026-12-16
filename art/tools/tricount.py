"""Triangle counts per exported mesh and per catalog item.

Run: blender --background --python art/tools/tricount.py -- art/out
Exits 1 if any mesh is above 20,000 triangles. Warns above 3,000 per catalog item.
"""
import bpy
import glob
import json
import os
import sys

MESH_CAP = 20000
ITEM_WARN = 3000


def count_fbx(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    tris = 0
    for ob in bpy.data.objects:
        if ob.type == "MESH":
            me = ob.data
            me.calc_loop_triangles()
            tris += len(me.loop_triangles)
    return tris


def main(root):
    counts = {}
    for path in sorted(glob.glob(os.path.join(root, "*", "*.fbx"))):
        counts[os.path.splitext(os.path.basename(path))[0]] = count_fbx(path)
    print("%-24s %8s" % ("mesh", "tris"))
    worst = 0
    for k, v in counts.items():
        print("%-24s %8d" % (k, v))
        worst = max(worst, v)
    code = 1 if worst > MESH_CAP else 0
    if worst > MESH_CAP:
        print("FAIL: mesh above %d triangles" % MESH_CAP)
    pj = os.path.join(root, "pieces.json")
    if os.path.exists(pj):
        with open(pj) as f:
            catalog = json.load(f).get("catalog", [])
        print("\n%-24s %8s" % ("catalog item", "tris"))
        for item in catalog:
            missing = [p["piece"] for p in item["parts"] if p["piece"] not in counts]
            total = sum(counts.get(p["piece"], 0) for p in item["parts"])
            note = " (missing %s)" % ",".join(missing) if missing else ""
            print("%-24s %8d%s" % (item["id"], total, note))
            if total > ITEM_WARN:
                print("WARN: %s above %d triangles" % (item["id"], ITEM_WARN))
    sys.exit(code)


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    main(argv[0] if argv else "art/out")
