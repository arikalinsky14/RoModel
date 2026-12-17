# Phase 2 task 10: Zone content and budget math

Status: done. All worked numbers reproduced from decision 12 and the catalog prices.

## Changed
- `src/shared/Types.luau`: added `StartSurface`; `ZoneDef` gains optional `budget`, `startItems`,
  `startSurfaces`, `fixes` (optional so geometry-only zones in specs still type-check).
- `src/shared/zones/TestZone.luau`: content per the brief. Start items use `wall = "K_N"`, cellZ 26
  (nearest cell to derived centre z 3.91), rot 0.
- `src/server/zones/TestZoneSurprises.luau`: no requires.
- `src/shared/reno/Budget.luau`: Tuning, PREVIEW_STARS, itemPrice, itemCost, demolition,
  surfaceBasis, surfaceCost, spent, revealed, fixStatus, previewPoints, draftReceipt, band.
- Tests: `tests/shared/Budget.spec.luau` (new), `tests/shared/TestZone.spec.luau` (content, Grid.check
  of start items, cellZ nearest).

## Decisions
- Rounding: one rounding per tier cost (a Reno field), then summed. Per-piece rounding fails clean s1
  (103 vs the brief's 104); per-tier gives all worked numbers.
- Surface replace = round(area * rate); mold is revealed when the surface's `reno.replaced` is set.
- Floors ignore `paint` (no repaint tier). Demolition uses the catalog price of the start item.
- `previewPoints`/`draftReceipt` count only fixes listed with `done = false`, in `TestZone.fixes`
  order; ids absent from the list are treated as done.
- `surfaceBasis` for a floor is area * 45 (includes the rate), for a wall length * height * 30.

## Results
check.sh: ALL CHECKS PASSED. Scenario A 2972, B 4698, previewPoints -62 / -136 as specified.

## Round 1
- Spend-is-a-diff test now chains `Ladder.apply` over five different paints (spent 176), compares
  against `176 + walnut` directly, and adds keep after reface (0) and keep after replacing
  `wall_K_W` (0, no revealed).
- Replacement test no longer removes `s3` first, so the `replaces` branch runs (the replacement is
  added while `s3` is still present, and the fix check reads the `replaces` link).
- `Budget.luau`: `surfaceArea` helper shared by `surfaceBasis` and replace cost.
- Removal of s3 restored as its own case (fresh snap, remove s3, door done).
