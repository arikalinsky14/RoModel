# Furniture batch 3

Same setup as batches 1 and 2 (`docs/plans/furniture-b1.md` Decisions, `furniture-b2.md` Lessons),
same branch and PR 15. New modules `PiecesB3.luau` and `CatalogB3.luau`, one append line each.

## Extra lessons (Ari's taste notes on batch 1)

- Every curved or round piece uses the kit's `smooth=<deg>` option (about 40 to 50), so curves read
  as one continuous curve. Enough segments that silhouettes don't look polygonal (16+ on round
  things over 0.3 m).
- Fine detail stays subtle (quilting, tufting, grooves a few mm deep), never blocky.
- Swatch counts 2 to 4. Swatch names two words at most.

## Items (15) and families

1. **sofa2**: corner sectional (L-shape, about 2.6 x 1.9, chaise or corner seat on the left,
   fabric body and cushions as separate pieces, wood or metal legs), Y-back dining chair (generic
   curved top rail, Y splat, woven seat in a fabric slot, wood frame).
2. **beds2**: upholstered queen bed (padded tall rounded headboard and padded rails, fabric),
   canopy queen bed (four thin posts and top rails, wood or metal), kids twin bed (low rails,
   rounded headboard). Reuse `bed_bedding_queen`, `bed_bedding_twin` and `bed_pillow` (family
   bedroom) at the same offsets the existing beds use, so only frames are new.
3. **cabinets2**: china hutch (base cabinet with doors plus upper glass-door display, 1.0 x 0.45 x
   2.0, paint body, glass slot, metal pulls), pedestal sink (basin on a column, porcelain, a tap in
   metal), TV media wall (low console 1.8 wide with a flat TV standing on it and a back panel;
   floor item, depth 0.45, top at most 2.2), office chair (padded seat and back on a gas stem and
   five-star base with casters; fabric plus metal).
4. **smalls**: shoe bench (slatted top, shelf under, 0.9 x 0.35 x 0.45), wall coat hooks (wall
   mount, rail with four hooks and a small shelf, 0.8 wide), sculptural vase set (surface mount,
   three rounded ceramic shapes on a shared footprint), plate wall (wall mount, cluster of five
   round plates, plates one paint piece), woven laundry hamper with lid (floor), tabletop fish
   tank (surface mount, glass box with water tint, gravel and a couple of plants; cosmetic only).

Not in this batch: throw blanket and pillows (needs a sofa-top mount), curtains, built-in
bookcase, fireplace, pendant cluster, patio items.

Price tiers: sectional $$$, upholstered bed $$$, canopy bed $$$, hutch $$$, media wall $$,
Y-back chair $$, office chair $, kids bed $$, pedestal sink $, shoe bench $, coat hooks $, vases
$, plate wall $$, hamper $, fish tank $$.

Note: the shoe bench sets `hostsDecor` (beyond the art note), so decor can sit on its slats; the
Studio check should place decor on it. Glass uses `Finish.transparency` (tank glass 0.55, water
0.45, hutch glass 0.5, shower glass 0.6).
