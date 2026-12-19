# Furniture batch 2, task 4: storage

Status: done. Render: art/out/storage/preview.png (Workbench fallback, 800 x 600, 2 working rounds plus one close-up check at /tmp/close.png; EEVEE not used in the cloud container). Scripts: art/storage/pieces.py, art/storage/preview.py. FBX and items.json in art/out/storage/.

Run: bash scripts/blender.sh --background --python art/storage/pieces.py -- art/out

## Pieces (size x y z m, slot, triangles)

- sto_wardrobe_case: 1.000 x 2.000 x 0.580, wood, 196 tris
- sto_wardrobe_doors: 0.994 x 1.865 x 0.022, paint, 616 tris
- sto_wardrobe_pulls: 0.114 x 0.260 x 0.020, metal, 264 tris
- sto_shelf_boards: 0.900 x 0.400 x 0.220, wood, 216 tris
- sto_shelf_brackets: 0.620 x 0.550 x 0.180, metal, 384 tris
- sto_stand_wood: 0.600 x 0.620 x 0.530, wood, 228 tris
- sto_stand_pots: 0.142 x 0.510 x 0.502, paint, 504 tris
- sto_stand_soil: 0.114 x 0.422 x 0.474, knob, 216 tris
- sto_stand_leaves: 0.360 x 0.618 x 0.620, leaf, 484 tris

## Items (size, parts, triangles) and recipe offsets (item frame, base centre of each part)

- wardrobe_two_door (bedroom, mount floor): 1.000 x 2.000 x 0.600, 3 parts, 1076 tris. Bounds min [-0.5, 0.0, -0.3] max [0.5, 2.0, 0.3].
  - sto_wardrobe_case (wood) at (0.0000, 0.0000, 0.0100)
  - sto_wardrobe_doors (paint) at (0.0000, 0.0900, -0.2687)
  - sto_wardrobe_pulls (metal) at (0.0000, 0.9000, -0.2900)
- shelf_wall_open (decor, mount wall): 0.900 x 0.580 x 0.220, 2 parts, 600 tris. Bounds min [-0.45, 0.0, -0.11] max [0.45, 0.58, 0.11].
  - sto_shelf_boards (wood) at (0.0000, 0.1800, 0.0000)
  - sto_shelf_brackets (metal) at (0.0000, 0.0000, 0.0200)
- plant_stand_tiered (decor, mount floor): 0.600 x 0.938 x 0.620, 4 parts, 1432 tris. Bounds min [-0.3, 0.0, -0.3098] max [0.3, 0.9375, 0.3099].
  - sto_stand_wood (wood) at (0.0000, 0.0000, -0.0260)
  - sto_stand_pots (paint) at (0.0000, 0.2200, -0.0260)
  - sto_stand_soil (knob) at (0.0000, 0.3040, -0.0260)
  - sto_stand_leaves (leaf) at (0.0000, 0.3200, 0.0001)

Footprints are centred on the origin (wardrobe 1.0 x 0.6, shelf 0.9 x 0.22 with wall at +z, plant stand 0.6 x 0.62; the stand parts are shifted -0.026 in z to centre the leaf sprawl). Heights: wardrobe 2.0, shelf 0.58 (mountHeight must be <= 1.82), plant stand 0.9375.

## Looks (all items): White, White oak, Matte black, Sage, Walnut
See items.json looks. Wardrobe case is wood and doors are paint so two-tone looks work; the pots are paint, soil uses the knob slot and foliage a new local slot leaf (added in art/storage/pieces.py, not in the kit).

## Fixes
- Wardrobe depth was 0.606 because pulls stood out too far; pulled in to 0.600.
- Plant stand footprint was off-centre in z by 0.026; part offsets shifted.
- Preview recomposed (stands in front of wardrobes) so the sheet reads at 800 px.

## Concerns
- Matte black, white and sage looks on wood slots should be registered as SmoothPlastic, not Wood.
- Slot leaf is not in the kit defaults; the Luau task needs a color and material for it (foliage green #3F7A3A).
- Wardrobe pulls and shelf brackets are 7 to 14 mm thick; they will be tiny in studs but readable.
- Pots hold soil in a separate part, so the plant stand uses 4 parts (limit 6).
