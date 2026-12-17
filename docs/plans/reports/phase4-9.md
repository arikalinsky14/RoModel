# Phase 4 task 9: Dining family

Status: done. Branch claude/phase4-plan. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (all steps, including triangle counts and the PartCap spec), re-run after the last edit.

Render: `art/out/dining/preview.png` (copy at `/mnt/project-files/phase4-renders/dining.png`). Cycles CPU, 24 samples, 800 x 600, one sun plus flat 0.3 grey ambient, Standard view transform, catalog swatch colours. Back row: three settings (trestle with 6 spindle chairs, rectangular table with 6 upholstered chairs, round table with 4 sage chairs). Front row: each item alone in its other swatches. Three render rounds (a 1800 px render was cropped for my own close look only).

## Built

Scripts: `art/dining/pieces.py` (builders, FBX export to `art/out/dining/`), `art/dining/preview.py` (contact sheet and settings, reuses kitchen and living helpers). New piece family `dining` (11 pieces, pieces total 101, items 46). Sizes and sockets come from `Pieces.luau` through `art/out/pieces.json`; the script checks the socket chain (x, y and z) of every chair piece against the drawn position.

| Item | Parts | Tris | Price | Swatches |
|---|---|---|---|---|
| table_trestle, Oak table (dated) | 2 | 952 | 540 | honey oak |
| chair_spindle, Oak chair (dated) | 3 | 1608 | 220 | honey oak |
| table_dining6, Dining table (180 x 90, 6 seats) | 2 | 332 | 900 | light oak, walnut |
| table_pedestal, Round table (120) | 2 | 1440 | 720 | white, walnut |
| chair_dining, Dining chair (upholstered) | 4 | 616 | 270 | oatmeal, sage, charcoal (walnut legs) |

All category "dining". Max item: chair_spindle at 1608 triangles. Max single mesh: base_pedestal and leg_spindle at 1120. No item above 4 parts.

## Reuse from living

- `top_side` (0.46 x 0.46 x 0.03) is the seat board of the spindle chair.
- `base_side` (tapered legs with four rails) is the legs of the upholstered chair. Added three sockets to it (`PadSocket`, `PostSocket`, `BackPadSocket`); the side table still uses only `TopSocket`.
- The `fabric` slot, the `upholstered` and `casework` swatch helpers are living's. Nothing else fit dimensionally (living legs are sofa, console or lounge sized).

## Decisions I made

- Root piece is always the base or the legs, at y 0, and its size is the full footprint (tables: aprons run to the top's edge, pedestal skirt radius equals the top). Footprint is root size in `Recipe.resolve`.
- Table height 0.75 (underside 0.72, top 0.03), 0.76 for the trestle (0.04 top). Seats about 0.47.
- Upholstered seat is a drop-in pad between the rails (top at the leg tops), the back is a fabric panel between two wood posts with rails. Fabric and wood are separate slots, so recolouring wood never touches the upholstery.
- Round table: base slot `paint`, top slot `wood`. White swatch is `SmoothPlastic` for both, walnut `Wood`.
- Spindle chair legs are turned (12-sided lathe), 5 spindles in the back.
- Dated items have a single oak swatch and `dated = true` (never in the drawer).
- Tests: `Recipe.spec` counts moved to 101 pieces and 46 items.

## Changes outside the art files (please review)

`Pieces.luau` (11 pieces plus three base_side sockets, `dining` helper), `Catalog.luau` (5 items, `diningWood` and chair swatches), `tests/shared/Recipe.spec.luau` counts, `docs/plans/phase4.ledger.md` row 9, `art/out/pieces.json` regenerated.

## Fixes during renders

1. Round 1: round-table chairs faced away from the table (preview turn angle off by pi). Fixed in the preview only.
2. Rounds 1 and 2: camera framing (items too small, then cropped).
3. Before rendering I avoided the coplanar pitfall from the living report: rails and crest tops end 1 cm under the post tops, rail thickness is under the post thickness, spindle caps sit inside the rails. The 1800 px close look showed no black or flickering faces.

## For Ari's taste review

- Light oak reads pale and flat; there is no grain (texture later).
- Trestle table is a plain slab with two blocky ends; with the side rails it reads more like a farmhouse table than a 90s trestle.
- Pedestal table pedestal is a simple lathe flare, no feet; the top and skirt have the same colour.
- Chairs have no arms; no carver chair for the table ends.
- Upholstered seat and back are flat panels, not plump; fits the 3,000 cap easily if you want softer.
- Preview wall (dusty rose) and floor (oatmeal) are guesses from the zone notes.

## Memory notes

None.
