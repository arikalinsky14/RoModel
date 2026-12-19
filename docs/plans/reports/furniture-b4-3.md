# Furniture b4 report 3: patio family

Files: art/patio/pieces.py, art/patio/preview.py, art/out/patio/*.fbx, items.json. Render: art/out/patio/preview.png (Workbench, EGL errors blocked EEVEE; close-up checked, no black faces, nothing floating).

## Pieces (tris, slot)
- pt_chair_frame: 1036 tris, slot wood, size 0.700 x 0.800 x 0.750
- pt_chair_cushions: 216 tris, slot fabric, size 0.560 x 0.470 x 0.700
- pt_pit_body: 560 tris, slot paint, size 0.900 x 0.500 x 0.900
- pt_pit_ring: 320 tris, slot metal, size 0.530 x 0.105 x 0.530
- pt_pit_flame: 186 tris, slot linen, size 0.400 x 0.120 x 0.400
- pt_side_table: 548 tris, slot metal, size 0.450 x 0.500 x 0.450

## Items (tris, parts, recipe offsets = base centre in item frame, x/y/z m)
- patio_armchair: 1252 tris, 2 parts, size 0.700 x 0.800 x 0.750, kind None
  - pt_chair_frame at (0.0000, 0.0000, 0.0000)
  - pt_chair_cushions at (0.0000, 0.2700, 0.0097)
  - looks: Natural, White, Black, Grey; footprint centred on origin, covers mesh (bounds [-0.35, 0.0, -0.375] to [0.35, 0.8, 0.375])
- fire_pit_table: 1066 tris, 3 parts, size 0.900 x 0.500 x 0.900, kind glow
  - pt_pit_body at (0.0000, 0.0000, 0.0000)
  - pt_pit_ring at (0.0000, 0.3800, 0.0000)
  - pt_pit_flame at (0.0000, 0.3800, 0.0000)
  - looks: Natural, White, Black, Grey; footprint centred on origin, covers mesh (bounds [-0.45, 0.0, -0.45] to [0.45, 0.5, 0.45])
- patio_side_table: 548 tris, 1 parts, size 0.450 x 0.500 x 0.450, kind None
  - pt_side_table at (0.0000, 0.0000, 0.0000)
  - looks: Natural, White, Black, Grey; footprint centred on origin, covers mesh (bounds [-0.225, 0.0, -0.225] to [0.225, 0.5, 0.225])

## Notes
- Max 1252 tris per item (armchair), max 3 parts.
- Round parts use smooth=45-60 with 32-40 segments.
- No new slots were added: stone body uses `paint`, woven frame uses `wood`, flame uses `linen` (glow). Armchair cushions in `fabric` (oatmeal / navy).
- Flame sits inside the 0.5 m height; item sizes match the brief exactly.
- Not registered in the catalog (patio rule in furniture-b4.md).
