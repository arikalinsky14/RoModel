# Phase 4 task 8: Kitchen family

Status: done. Branch claude/phase4-plan. Checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes, including triangle counts and the PartCap spec.

Render: `art/out/kitchen/preview.png` (copy at `/mnt/project-files/phase4-renders/kitchen.png`). Cycles CPU, 24 samples, 800 x 600, one sun plus flat 0.3 grey ambient, Standard view transform, swatch colours applied from the catalog. Two render rounds plus a coil poly reduction (see fixes).

## Built

Scripts: `art/kitchen/pieces.py` (builders, FBX export to `art/out/kitchen/`), `art/kitchen/preview.py` (contact sheet). Sizes and sockets come from `Pieces.luau` through `art/out/pieces.json` (`lune run art/tools/dump_pieces`, which now also writes family, mount, mountHeight, dated and swatches). Pieces carry family `kitchen` (cabinet parts) or `appliance`.

| Item | Parts | Tris | Price | Swatches |
|---|---|---|---|---|
| cab_sink90_oak (dated) | 6 | 1812 | 2,100 | honey oak, dark oak |
| cab_sink90_shaker | 6 | 1684 | 2,460 | white, sage, navy |
| cab_wall60_oak (dated, wall, 1.45 m) | 3 | 664 | 1,475 | oak |
| cab_wall60_shaker (wall, 1.45 m) | 3 | 616 | 1,560 | white, sage, navy |
| cab_base60_slab | 4 | 592 | 1,850 | walnut, matte black, warm white |
| cab_pantry60_shaker | 5 | 1100 | 2,020 | white, sage, navy |
| fridge_almond (dated, top freezer) | 5 | 760 | 1,630 | almond |
| fridge_steel (bottom freezer) | 5 | 632 | 1,670 | stainless, matte black, white |
| range_almond (dated, coil) | 4 | 2056 | 1,420 | almond |
| range_glass | 4 | 1028 | 1,660 | stainless, matte black, white |
| dishwasher_almond (dated) | 4 | 588 | 1,170 | almond |
| dishwasher_steel | 4 | 460 | 1,530 | stainless, matte black, white |

Max item: range_almond at 2056 triangles. Max single mesh: cooktop_coil at 1312. All items stay at 6 or fewer MeshParts.

New pieces (24): frame_sink90, frame_wall60, frame_tall60, door_raised_pair_90, door_shaker_pair_90, door_slab_60, door_shaker_tall, pull_slim_30, top_sink_laminate_90, top_sink_quartz_90, sink_undermount_tap, body_fridge, door_fridge_short, door_fridge_long, handle_bar_v32, handle_chunky_v32, body_range, door_range, cooktop_coil, cooktop_glass, handle_bar_h50, handle_chunky_h45, body_dishwasher, door_dishwasher. Triangle counts per piece are in the tricount output (all under 530 except cooktop_coil 1312 and cooktop_glass 348).

Reuse: base cabinets reuse frame_base60, top_quartz_60 and top_laminate_60 (slab base, dishwasher); wall shaker reuses door_shaker_60, wall oak door_raised_60; knob_brass and pull_bar_black are shared; both fridges share body and doors; both ranges share body, door and bar handle pieces; the sold dishwasher and range share handle_bar_h50.

## Decisions I made

- New material slot `steel` (sink, tap) so the shaker sink is not black. `oak()` and `shaker()` swatches gained a `steel` finish. Appliance swatches use `paint` for body and doors, `metal` for handles, `stone` for the cooktop (range) or the counter top (dishwasher).
- Sink base is 6 parts only because the two doors are one mesh (a door pair) and the basin and tap are one steel piece. Consequence: the whole door pair sags together for the "sagging sink-base door" fix (Assembler tilts one piece).
- Wall cabinet handles attach to the frame (socket HandleSocketR at the bottom corner), not the door, so they sit low on a wall cabinet while the shared 60 doors stay the same pieces.
- Dishwasher has its own counter top part so it fits a run (counters do not join until task 18). The almond one uses the laminate top, the sold one quartz.
- Range handle and cooktop: coil range has four coil burners, glass range a flat black glass top. Oven window is a recessed panel only (single colour).
- Dated fridge is top freezer with chunky almond handles, the sold fridge bottom freezer with bar handles, so the era reads from the silhouette.
- Sold appliance prices come from the pieces and sit inside the $900 to $2,400 band; cabinets inside $1,500 to $2,600.

## Change outside the art files (please review)

`Recipe.hasFronts` now returns false when an item has a door that applyFront cannot map (door ids not ending in `_45` or `_60`). Without it the Ladder would offer "reface" on fridges, ranges, dishwashers, the pantry and door-pair sink bases, then reject it. Wall cabinets and the slab base still reface. Spec added in `tests/shared/Recipe.spec.luau`; the two count asserts in that file moved to 36 pieces and 16 items. `Types.PieceDef.family` comment widened.

## Fixes during renders

1. First sheet had rows hiding each other and wall stubs blocking view: re-laid in three rows with wall cabinets over sink bases against one wall, appliances in front, camera higher.
2. Almond fridge hid the oak sink: nudged the back row.
3. cooktop_coil was 2352 triangles and pushed range_almond over 3,000 (3096): lowered torus segments, now 1312 and 2056.

## For Ari's taste review

- Appliance shapes are plain boxes with bevels; the stainless and black fridge read as generic modern. Do you want more era detail on the almond ones (rounded door edges are there, no side trim)?
- Stainless is `Metal` material at #B6BABE; matte black `SmoothPlastic` at #2A2B2E. Roblox Metal may read darker than the Cycles preview.
- Sink basin is deep grey steel, tap is a gooseneck with a side lever. Basin colour is the `steel` slot, not repaintable.
- Slab base uses a slim horizontal edge pull in brass (walnut, black) or black (white). Door has no handle-less option.
- Dishwasher control strip is a slight recess only.
- The preview shows each appliance and base item only in one or two swatches; the sold items have a third (white) appliance colour that the sheet does not show.

Not touched: TestZone start items. The dated pieces are available for task 4 to place (ids: cab_sink90_oak, cab_wall60_oak, fridge_almond, range_almond, dishwasher_almond, plus phase 2's two base cabinets).
