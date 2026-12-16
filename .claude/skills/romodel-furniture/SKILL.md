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

Previews are only for checking shape, scale, color and grain. Keep them as cheap as possible in compute and in image tokens:

- Engine: Workbench (Solid shading, Material color, Studio lighting). No Cycles or EEVEE, no lights or world setup, no shadows, ambient occlusion, bloom, depth of field or HDRIs. Turn on cavity or outline only if edges are hard to read.
- Size: 640 x 480, no anti-aliasing beyond the Workbench default. Go to 1024 px only for a final image Ari asked to see.
- One image per round: put up to four views (front, three-quarter, side, top) in one contact sheet rather than separate renders.
- Look at the image once per round, and only re-render after a fix.

## Export limits

- Under 3,000 triangles per catalog item, hard cap 20,000 per mesh.
- Apply transforms, origin at the base center, Y up for Roblox, one material slot per paintable surface, named `paint`, `wood`, `metal`, `stone` so code can recolor them.
- Report the triangle count for every exported piece.

## Hand-off

Importing meshes into Studio is Ari's step unless the Studio MCP import works on Ari's machine. Mark the task `needs-ari` with the list of files to import.
