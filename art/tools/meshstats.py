"""Per-piece mesh stats for the phone performance audit.

Run: bash scripts/blender.sh --background --python art/tools/meshstats.py -- art/out .cache/meshstats.json
Writes tris, unique vertices (position + normal + uv, rounded), an estimated Roblox mesh size in
bytes and the FBX file size per piece. Roblox mesh v2 stores about 40 bytes per vertex and 12 per
triangle (plus a small header); the estimate is a planning number, not a measured download size.
"""
import bpy
import glob
import json
import os
import sys


def stats(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    tris = 0
    verts = set()
    for ob in bpy.data.objects:
        if ob.type != "MESH":
            continue
        me = ob.data
        me.calc_loop_triangles()
        tris += len(me.loop_triangles)
        uv = me.uv_layers.active
        for tri in me.loop_triangles:
            for li, vi in zip(tri.loops, tri.vertices):
                v = me.vertices[vi].co
                n = me.corner_normals[li].vector
                u = uv.data[li].uv if uv else (0, 0)
                verts.add((round(v.x, 4), round(v.y, 4), round(v.z, 4), round(n[0], 2), round(n[1], 2), round(n[2], 2), round(u[0], 3), round(u[1], 3)))
    return tris, len(verts)


def main(root, out):
    res = {}
    for path in sorted(glob.glob(os.path.join(root, "*", "*.fbx"))):
        name = os.path.splitext(os.path.basename(path))[0]
        t, v = stats(path)
        res[name] = {"tris": t, "verts": v, "est_bytes": v * 40 + t * 12 + 64, "fbx_bytes": os.path.getsize(path), "family": os.path.basename(os.path.dirname(path))}
    with open(out, "w") as f:
        json.dump(res, f, indent=1, sort_keys=True)
    print("pieces", len(res), "tris", sum(r["tris"] for r in res.values()), "verts", sum(r["verts"] for r in res.values()), "est_bytes", sum(r["est_bytes"] for r in res.values()))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:]
    main(argv[0], argv[1])
