# furniture-b2 task 5: registration

Added PiecesB2.luau (33 pieces), CatalogB2.luau (12 items), tests/shared/FurnitureB2.spec.luau, one append line each in Pieces.luau and Catalog.luau (using a local, per the b1 review nit). Recipe.spec counts now 228 pieces and 104 items. Regenerated art/out/pieces.json (`lune run art/tools/dump_pieces`). Checks green.

Decisions and deviations
- Footprints cover the whole mesh and are centred: tripod lamp 0.55 x 0.57 (parts shifted -0.0325 z), bar cart exact bounds 0.745 x 0.448 (parts shifted -0.024 z), plus explicit footprints on barrel chair, daybed, scroll, bed bench, wardrobe, plant stand (the root piece alone is smaller than the mesh). The spec checks every part box lies inside its footprint (+0.02).
- Scroll mountHeight is 1.09, not 1.1: 1.1 + 1.3 = 2.4000000000000004 fails the existing "every wall mount fits" test by float error. Wall shelf 1.4.
- Black, white and sage on wood slots (and the black scroll rod, black wardrobe/stand) use SmoothPlastic. Paint-slot pieces (wardrobe doors, pots, mushroom, print) are SmoothPlastic, except wardrobe doors in oak and walnut use Wood to match the case.
- Plant stand `leaf` slot already exists (phase 4 plants use `leaf` as SmoothPlastic); reused with #3F7A3A. Soil is `knob`, #3A2A1E SmoothPlastic. Bar cart wheels use `knob` #1F1F20.
- Bar cart hostsDecor: the glass tray piece is kind `top`, so mountInfo gives a 0.68 x 0.36 rect at y 0.72 (below the rails) rather than the full-height root footprint. Family `benches` is not in CounterJoin TOP_FAMILIES. Console hostsDecor uses the root-footprint fallback. Wall shelf hostsDecor left off (wall items do not host decor). Dining bench off.
- Tripod lamp has `light` identical to the b1 lantern. Mushroom lamp mount = surface.
- Piece kinds: wardrobe doors are `fixture` (not `door`) to avoid fronts logic. Prices set per piece to land tiers: barrel chair 850, daybed 1350, tripod 900, mushroom 350, scroll 420, dining bench 400, bed bench 530, console 1000, bar cart 930, wardrobe 1150, shelf 350, stand 500.
- Swatches: 3 per item (4 chair/daybed, 5 wardrobe/shelf/stand), names at most two words (spec asserts). Chair has no linen slot entry; daybed does.
- Glass swatch on the bar cart is a SmoothPlastic #8FA3AD solid (no transparency field, same as b1).
