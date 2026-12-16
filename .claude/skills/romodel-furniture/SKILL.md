---
name: romodel-furniture
description: Use when building, fixing or exporting RoModel furniture in Blender. Covers the piece and recipe system, the visual style, the render check loop and export limits.
---

# RoModel furniture pipeline

## The system

Furniture is never modeled as one finished object. Each family (for example base cabinets) is a set of pieces made by script: frames, door styles, handles, countertops, legs. Recipes in `src/shared/recipes/` say which pieces combine, at what sizes and prices. Players only ever buy ready-made catalog items in a few colors; the pieces are how we make variety cheaply and how repaint, refinish and reface work.

## Style

- Bloxburg and Sims level: realistic proportions, simple shapes, bevelled edges, no fine detail.
- Real-world dimensions in meters (base cabinet 0.6 deep, 0.9 tall). Roblox import scale: 1 stud = 0.28 m.
- Flat colors and tileable CC0 materials. No baked lighting, no logos, no copies of recognizable real products.
- Era looks for the alpha house: 1990s oak, brass handles, laminate counters, almond appliances.

## Script layout

```
art/<family>/pieces.py    one function per piece style, parameters for size
art/<family>/preview.py   builds a showcase arrangement and renders it
art/tools/tricount.py     prints triangles per exported mesh (create it on the first art task)
art/out/<family>/         FBX exports, one file per piece
```

## Render check loop (up to 3 rounds)

1. Render `art/out/<family>/preview.png` at 1024 px from a three-quarter view with even studio light, in Standard view transform (not Filmic or AgX), so colors match Roblox.
2. Look at the image. Check for: black or flickering faces (overlapping geometry), missing faces, wood grain running the wrong way, parts floating or sunk, handles off center, scale mismatch between pieces.
3. Fix and re-render. Note each fix in the report.

## Export limits

- Under 3,000 triangles per catalog item, hard cap 20,000 per mesh.
- Apply transforms, origin at the base center, Y up for Roblox, one material slot per paintable surface, named `paint`, `wood`, `metal`, `stone` so code can recolor them.
- Model with the front facing Blender -Y. Export FBX with `axis_up='Y'`, `axis_forward='Z'` (not `-Z`: that puts the front on +Z), `bake_space_transform=True`, `apply_unit_scale=True`, `global_scale=0.01/0.28`, which writes vertex values in studs. Verified on bpy 5.3 by parsing the exported file (phase 1, task 14).
- Sizes and sockets come from `art/out/pieces.json` (`lune run art/tools/dump_pieces`); never hard-code them in the generator.
- Previews in a cloud container: Workbench at 512 px for working rounds, Cycles CPU at 16 to 32 samples for the final 1024 px. EEVEE runs on software GL there and is very slow.
- Report the triangle count for every exported piece.

## Hand-off

Importing meshes into Studio is Ari's step unless the Studio MCP import works on Ari's machine. Mark the task `needs-ari` with the list of files to import.
