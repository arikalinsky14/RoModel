# Phase 4 task 10: Living family

Status: done. Branch claude/phase4-plan. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes, including triangle counts and the PartCap spec.

Render: `art/out/living/preview.png` (copy at `/mnt/project-files/phase4-renders/living.png`). Cycles CPU, 24 samples, 800 x 600, one sun plus flat 0.3 grey ambient, Standard view transform, catalog swatch colours. Three render rounds (a 1800 px render was cropped for my own close looks only).

## Built

Scripts: `art/living/pieces.py` (builders, FBX export to `art/out/living/`), `art/living/preview.py` (contact sheet, reuses the kitchen helpers). New piece family `living` (33 pieces). Sizes and sockets come from `Pieces.luau` through `art/out/pieces.json`. The script also checks that the socket chain of every item lands on the drawn x and z of the cushions, so a socket typo fails the run.

| Item | Parts | Tris | Price | Swatches |
|---|---|---|---|---|
| sofa_floral (dated) | 4 | 1884 | 1,900 | dusty rose, hunter green |
| recliner_oak (dated) | 4 | 1692 | 910 | dusty rose (oak frame) |
| armoire_oak (dated) | 6 | 1788 | 780 | honey oak |
| sofa_track (3 seat) | 6 | 1732 | 1,720 | oatmeal, charcoal, olive, terracotta |
| loveseat_track | 6 | 1356 | 1,320 | same four |
| armchair_lounge | 5 | 1004 | 770 | oatmeal, rust, slate |
| coffee_oak (dated) | 2 | 760 | 250 | honey oak |
| coffee_rect | 2 | 460 | 430 | walnut, white oak |
| coffee_round | 2 | 1344 | 550 | travertine |
| side_table | 2 | 332 | 200 | walnut, black, white oak |
| console_media | 3 | 768 | 610 | walnut, white, black |
| bookshelf_open | 2 | 504 | 440 | white oak, black |

All category "living". Max item: sofa_floral at 1884 triangles. Max single mesh: cushion_overstuffed and cushion_sofa3 at 1128. No item above 6 parts. Items 12 (catalog now 41), pieces 90.

## Decisions I made

- Upholstery has its own slot `fabric` (frame, cushion and arm of a seat), material Fabric. Swatches also carry `paint` with the fabric colour, only because the Hud swatch disc reads `finishes.paint`. Look.luau recolours only `paint` and `wood` on repaint, so repaint never touches cushions.
- Ladder mapping (not wired, needs the Ladder task): decision 6 says cushions count as doors for reface. Today `Ladder.COVERS` has no entry for `cushion`, `arm` or `leg`, so a torn sofa can only be fixed by replace. Suggested: add `cushion` and `arm` to `reface` (reupholster) and `clean`, `leg` to `refinish`/`clean`, and `frame` stays repaint/refinish (a fabric frame then repaints to no visible effect, so maybe drop `frame` from `repaint` when slot is fabric). `Recipe.hasFronts` only knows door and handle, so reface for sofas also needs `applyFront` to swap fabric swatches; I did not touch Ladder, Recipe or Palette.
- A sofa frame must have its bottom at y 0 (piece rule), so it carries a set-back plinth and the two foot pairs (`leg_pair_track`, one mesh of two feet, used twice) sit under the deck. Arms (`arm_track`) and feet are shared by sofa and loveseat; frames and cushions differ by width only. For the lounge chair, table and console the leg piece is the root (it sets the footprint), the frame or top attaches on it. Overstuffed sofa is skirted, no legs.
- Arm pieces and recliner/armoire/console use `arm`, `cushion`, `leg`, `door`, `top`, `shelf` kinds. Armoire door and drawer pieces have no 45 or 60 suffix so `hasFronts` is false (no reface), like the pair doors.
- Soft shapes are boxes with 2 to 3 bevel segments and a lean on back cushions. A rolled arm is a box plus a cylinder along z.
- Throw cushions, a TV and book decor are left to the decor task.

## Changes outside the art files (please review)

`Pieces.luau` (33 pieces, `living` helper), `Catalog.luau` (12 items, `upholstered` and `casework` swatch helpers), `Types.luau` family comment, `tests/shared/Recipe.spec.luau` counts moved to 90 pieces and 41 items.

## Fixes during renders

1. Round 1: the rolled arm end caps rendered as black half discs (cylinder cap coplanar with the box end): made the box 1 cm shorter than the roll.
2. Black corner dots on console, coffee frame and bookshelf tops: sides ended at the same height as the top board, coplanar top faces. Sides now stop under the top board; frame rails shortened between legs.
3. Recliner: the oak back was a big orange board behind the cushion. Replaced by two uprights, a top rail and a hidden board, with a wide head cushion above the arms. A coplanar black patch on the head cushion top was fixed by lowering the back cushion 2 cm.
4. Coffee table frame and top size reconciled so the rail top and the inlay top are not coplanar.
5. Travertine drum raised to 48 sides after it showed facets.

## For Ari's taste review

- Floral is only a dusty rose or hunter green solid. A texture later would sell "floral" far better; the shape alone reads 90s overstuffed.
- Overstuffed sofa could be softer: more bevel segments would fit the cap (1884 of 3000) if Ari wants plumper cushions.
- Recliner is a closed recliner (folded footrest pad); no open state. Oak frame is a blunt block from the front.
- Round travertine table is one stone colour for drum and top; the waisted drum reads as stone, no veining.
- Armoire has raised-panel doors and drawers, brass knobs on the doors only, no TV inside (doors closed).
- Media console doors have a thin pull strip, no brass or handles; legs splay.
- Preview floor and wall colours (oatmeal, almond) are my guesses from the zone notes.
- Swatches not shown on the sheet: none (all colours appear).
