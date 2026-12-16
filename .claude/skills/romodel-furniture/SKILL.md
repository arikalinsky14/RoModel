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

1. Render `art/out/<family>/preview.png` with the lean preview setup below, in Standard view transform (not Filmic or AgX), so colors match Roblox.
2. Look at the image. Check for: black or flickering faces (overlapping geometry), missing faces, wood grain running the wrong way, parts floating or sunk, handles off center, scale mismatch between pieces.
3. Fix and re-render. Note each fix in the report.

## Lean preview renders

Previews check shape, scale, color, grain and material. They should look roughly like the item will in Roblox, without spending compute or image tokens on polish. Roblox lights a scene with one sun (with shadows) plus flat ambient light, and shades meshes with simple PBR (color, roughness, metalness). Match that, and nothing more:

- Engine: EEVEE, 16 render samples. Fall back to Workbench (Solid, Material color, Studio lighting) only if EEVEE cannot run on the machine, and say so in the report.
- Light: one Sun lamp at about 45 degrees with soft shadows on, strength about 3, plus a plain gray world color (about 0.3) as ambient. No HDRIs, area lights, three-point rigs, bloom, depth of field, motion blur or screen-space reflections.
- Materials: Principled BSDF with base color, roughness and metallic only, the same values the Roblox export will use. No subsurface, transmission or displacement.
- Color: Standard view transform (not Filmic or AgX), so colors match Roblox.
- Size: 800 x 600. Go to 1280 px only for a final image Ari asked to see.
- One image per round: up to four views (front, three-quarter, side, top) in one contact sheet rather than separate renders.
- Look at the image once per round, and only re-render after a fix.

## Export limits

- Under 3,000 triangles per catalog item, hard cap 20,000 per mesh.
- Apply transforms, origin at the base center, Y up for Roblox, one material slot per paintable surface, named `paint`, `wood`, `metal`, `stone` so code can recolor them.
- Model with the front facing Blender -Y. Export FBX with `axis_up='Y'`, `axis_forward='Z'` (not `-Z`: that puts the front on +Z), `bake_space_transform=True`, `apply_unit_scale=True`, `global_scale=0.01/0.28`, which writes vertex values in studs. Verified on bpy 5.3 by parsing the exported file (phase 1, task 14).
- Sizes and sockets come from `art/out/pieces.json` (`lune run art/tools/dump_pieces`); never hard-code them in the generator.
- Previews in a cloud container: EEVEE runs on software GL there (about 40 s even for a cube), which counts as "cannot run". Use the Workbench fallback at 800 x 600 for working rounds and Cycles CPU at 16 samples for a final image Ari asked to see.
- Report the triangle count for every exported piece.

## Hand-off

Importing meshes into Studio is Ari's step unless the Studio MCP import works on Ari's machine. Mark the task `needs-ari` with the list of files to import.
