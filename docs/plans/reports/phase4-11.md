# Phase 4 task 11: Bath family

Status: done. Branch claude/phase4-plan. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes, including triangle counts and the PartCap spec.

Render: `art/out/bath/preview.png` (copy at `/mnt/project-files/phase4-renders/bath.png`). Cycles CPU, 24 samples, 800 x 600, one sun plus flat 0.3 grey ambient, Standard view transform, catalog swatch colours. Two render rounds (a 1800 px render was cropped for my own close look only).

## Built

Scripts: `art/bath/pieces.py` (builders, FBX export to `art/out/bath/`), `art/bath/preview.py` (contact sheet, reuses the kitchen sheet helpers). New piece family `bath` (21 pieces). Sizes and sockets come from `Pieces.luau` through `art/out/pieces.json`.

| Item | Cat | Parts | Tris | Price | Swatches |
|---|---|---|---|---|---|
| vanity90_oak (dated) | bath | 6 | 1856 | 1,670 | honey oak, dark oak |
| vanity90_shaker | bath | 6 | 1568 | 2,140 | white, sage, navy |
| vanity60_float (wall, 0.45 m) | bath | 6 | 1212 | 1,710 | walnut, warm white |
| toilet_almond (dated) | bath | 3 | 816 | 530 | almond |
| toilet_white | bath | 3 | 816 | 650 | white, bone, pale grey |
| tub_almond (dated) | bath | 2 | 412 | 1,220 | almond |
| tub_white | bath | 2 | 412 | 1,220 | white, bone, pale grey |
| linen60_oak (dated) | bath | 5 | 1284 | 1,450 | honey oak, dark oak |
| linen60_shaker | bath | 5 | 1188 | 1,620 | white, sage |
| mirror_plate (dated, wall, 1.05 m) | decor | 1 | 56 | 110 | plate |
| mirror_round (wall, 1.15 m) | decor | 2 | 500 | 200 | black, brass, nickel |
| towel_bar_brass (dated, wall, 1.1 m) | decor | 1 | 252 | 70 | brass |
| towel_bar_slim (wall, 1.1 m) | decor | 1 | 220 | 90 | black, nickel, bronze |

Max item: vanity90_oak at 1856 triangles. Max single mesh: toilet body at 560. Every item is at most 6 MeshParts.

New pieces: frame_vanity90, top_vanity_marble_90, top_vanity_quartz_90, tap_vanity_twin, tap_vanity_lever, frame_float60, drawers_float, top_vanity_slab_60, toilet_body_round, toilet_body_elong, toilet_seat_round, toilet_seat_elong, toilet_lever, tub_alcove, tub_tap, frame_linen60, mirror_plate, mirror_ring_round, mirror_glass_round, towel_bar_round, towel_bar_slim.

Reuse: both 90 vanities reuse the kitchen door pairs (door_raised_pair_90, door_shaker_pair_90); the float vanity reuses pull_slim_30; the linen cabinets reuse door_raised_60 and door_shaker_60 (so they can be refaced); knob_brass and pull_bar_black are shared. Carcass geometry reuses the kitchen `carcass` helper but the vanity and linen frames are new sizes (vanity 0.78 high, 0.52 deep, 0.06 toe; linen 1.80 x 0.60 x 0.40).

## Decisions I made

- Counter tops carry the basin: one mesh with the bowl moulded in (marble with a 7 cm backsplash and rounded edge, quartz crisp). Origin is the basin bottom, like the kitchen sink. This keeps vanities at 6 parts.
- New slot `glass` for mirror glass (Metal #D3DDE0 in the swatch); everything else uses existing slots. Porcelain (toilet, tub) is the `paint` slot, the seat is `wood` (same colour), fittings are `metal`. Consequence: the ladder's repaint and refinish act on toilets and tubs through paint and wood. If Ari does not want that, give porcelain its own slot.
- Mirrors and towel bars use PieceKind `decor` (the union has no wallmount kind), family `bath`. Their swatches carry a filler for the unused slots.
- The dated toilet has a round bowl and the sold one an elongated bowl, so the era reads from the shape. Tubs share one mesh and tap, so almond vs white is colour only.
- Door pair, drawer pair and the tub are not 45 or 60 doors, so `hasFronts` is false for vanity90 and vanity60 (no reface); linen cabinets can reface.
- Tub tap sits on the back long wall at the drain end, 10 cm above the rim. No shower riser (kept the tub at 0.42 m tall).
- Sold item prices come from the pieces: vanities 1,670 to 2,140, toilet 650, tub 1,220, mirror 200, bars 70 and 90.

## Change outside the art files (please review)

`Pieces.luau` (21 pieces, `bath` helper), `Catalog.luau` (13 items, `porcelain` and `mirror` swatch helpers), `Types.luau` family comment, `tests/shared/Recipe.spec.luau` counts moved to 57 pieces and 29 items.

## Fixes during renders

1. First sheet was too small and the tubs' taps floated with no wall behind: merged toilets and tubs into one front row, added a wall stub behind it, moved the camera closer.
2. Toilet bowls were visibly faceted at 16 sides: raised to 24 (toilet body 560 triangles).

## For Ari's taste review

- Toilets are simple (bowl, tank, seat, one side lever); the sold one is only slightly different in silhouette. More era detail on the dated one (tank lid shape)?
- Almond renders slightly yellow (#E6DCC6). The preview floor and wall colours are my guesses (mauve, dusty rose), not from the zone.
- The linen cabinet has an open cubby between two doors; no towel decor sits in it.
- Mirrors are flat grey metal here; Roblox has no real mirror material, so it will read as a pale grey panel.
- Wall items assume the placement code puts the piece back against the wall (origin is the box centre).
- Swatches not shown on the sheet: dark oak (vanity, linen), sage linen, sage and white vanity, bone tub, bronze bar.
