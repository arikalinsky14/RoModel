# Furniture b2 group 2: lamps2

Render: art/out/lamps2/preview.png (Workbench fallback, 800x600; EEVEE not run, software GL). Round 1 fixes: mushroom lamps floated above preview table, scrolls cropped (preview only). 2 rounds.

## Pieces (m, slot, tris)
- l2_tripod_legs: 0.5496 x 1.2 x 0.48, wood, 36
- l2_tripod_hub: 0.12 x 0.2 x 0.12, metal, 192
- l2_tripod_shade: 0.5 x 0.42 x 0.5, linen, 192
- l2_mushroom_body: 0.28 x 0.3 x 0.28, paint, 528
- l2_scroll_rods: 0.47 x 1.2984 x 0.032, wood, 72
- l2_scroll_finials: 0.514 x 1.3 x 0.032, metal, 320
- l2_scroll_print: 0.43 x 1.268 x 0.006, paint, 44

## Items (size, tris, recipe offsets x,y,z of base centre)
- lamp_tripod_floor 0.5496 x 1.6 x 0.565, 420 tris, mount floor, bounds [-0.2748, 0.0, -0.25]..[0.2748, 1.6, 0.315]
  - l2_tripod_legs at (0.0, 0.0, 0.075)
  - l2_tripod_hub at (0.0, 1.1, 0.0)
  - l2_tripod_shade at (0.0, 1.18, 0.0)
  - looks: White oak; Walnut; Matte black
- lamp_mushroom_table 0.28 x 0.3 x 0.28, 528 tris, mount floor, bounds [-0.14, 0.0, -0.14]..[0.14, 0.3, 0.14]
  - l2_mushroom_body at (0.0, 0.0, 0.0)
  - looks: Terracotta; Sage; Cream
- scroll_wall_tall 0.514 x 1.3 x 0.032, 436 tris, mount wall, bounds [-0.257, -0.0, -0.016]..[0.257, 1.3, 0.016]
  - l2_scroll_rods at (0.0, 0.0008, 0.0)
  - l2_scroll_finials at (0.0, -0.0, 0.0)
  - l2_scroll_print at (0.0, 0.016, 0.0)
  - looks: Cream; Indigo; Sage

Full data: art/out/lamps2/items.json. Offsets come from the geometry (drawn in item frame, origin at the lamp axis / bottom centre of scroll).

## Concerns
- Tripod footprint: item bbox 0.55 x 0.565, lamp axis ~0.02 off bbox centre in z; use a centred 0.55 x 0.57 footprint (covers all).
- Scroll is 1.3 tall, wall 2.4, so mountHeight must be at most 1.1. Wall at +z, depth 0.032.
- Matte black look uses the wood slot (as accent); register as SmoothPlastic. Tripod shade is linen so it can glow. Mushroom lamp is one paint piece (no separate glowing dome).
- No stone/porcelain slot used.
