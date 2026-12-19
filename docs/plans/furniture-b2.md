# Furniture batch 2

Same setup as `docs/plans/furniture-b1.md` (read its Decisions; they all hold) on the same branch
`claude/project-thread-60e7dk` (PR 15). New modules `PiecesB2.luau` and `CatalogB2.luau`, one
append line each, like batch 1.

## Lessons from batch 1 (apply from the start)

- Walls are 2.4 m: a wall item's mountHeight plus height must be at most 2.4.
- Each item's footprint must cover its whole mesh and be centred on the origin (shift parts, not
  the footprint). Heads of beds and backs of wall-side items sit flush with the footprint edge.
- Swatch names are two words at most. Matte blacks use SmoothPlastic, not Wood.
- The kit has no stone or porcelain slot; add them locally in the family's pieces.py like
  art/spa and art/island do. Do not edit art/common.

## Items (12) and families

1. **lounge** (mid-century, boho): barrel chair (rounded back wrapping the seat, short legs,
   fabric body plus separate seat cushion, wood legs; about 0.75 x 0.75 x 0.75), daybed (twin
   mattress size 1.0 x 2.0 seat, low back along the long +Z side and two arms, wood frame,
   fabric mattress, a couple of bolster pillows in linen).
2. **lamps2** (mid-century, retro, Japandi): tripod floor lamp (three splayed wood legs, drum
   shade in linen slot that glows, about 1.6 tall), mushroom table lamp (surface mount like the
   existing table lamp, domed shade on a thick stem, one-colour body; about 0.3 tall), tall wall
   scroll (wall mount, 0.45 x 1.3 hanging print with a wood rod top and bottom; print in the
   paint slot).
3. **benches** (farmhouse, Japandi, art deco): dining bench (1.4 x 0.35 x 0.45 slab with slim
   legs, wood), bed-end bench (1.3 x 0.4 x 0.48 padded top in fabric on wood legs), entry
   console table (1.1 x 0.35 x 0.8, slim top, lower shelf, tapered legs; hostsDecor), bar cart
   (0.8 x 0.45 x 0.85, two tiers with rails, two wheels, metal frame plus glass or wood trays).
   Note: the bar cart also sets hostsDecor (its glass tier is kind `top`); the Studio check must cover decor on the cart.
4. **storage** (modern, farmhouse, boho): two-door wardrobe (1.0 x 0.6 x 2.0, plinth, two
   doors with pulls), open wall shelf (wall mount, two 0.9 x 0.22 boards on brackets, wood plus
   metal brackets), three-tier plant stand (stepped stand about 0.6 wide, 0.9 tall, with three
   small pots and simple low-poly foliage attached to the soil).

Art tasks 1 to 4 in parallel (reports `docs/plans/reports/furniture-b2-<n>.md`). Task 5
registers (luau-implementer), then Opus review, upload, render sheets to
`/mnt/project-files/furniture-b2/`.

Price tiers ($ under 800, $$ 800 to 2,000, $$$ over 2,000): daybed $$, barrel chair $$,
tripod lamp $$, mushroom lamp $, scroll $, dining bench $, bed bench $, console $$, bar cart $$,
wardrobe $$, wall shelf $, plant stand $.
