# Phase 4 task 21: fixes from task 20

1. Server openings: `HouseState` copyWalls now keeps `openings` (and copyRooms keeps `category`), so Grid.check and
   blockingOpenings run on the server. New spec in `tests/shared/HouseState.spec.luau`: a sofa in front of a door and a
   wall cabinet across a window are refused ("overlap"). Four tests in `HouseStateMounts.spec.luau` placed wall cabinets
   at cells 20 to 28 on K_N, which sit across the kitchen window (now enforced); moved them to cells 24 to 32. Start
   items already clear openings (Openings.spec) and BotPlanner/BotContent specs pass.
2. Greybox: `PieceLoader.start(onDone)` calls back once when all queued assets finish; `HouseService.rebuildGreybox`
   rebuilds only models flagged `grey` (a recipe piece with an asset id not yet in Pieces). Server models only. Client
   ghosts and previews are built fresh on each use (BeforeView builds at round start), so no client cache was changed.
3. `Icons.kitchen` now aliases `Icons.counter` (added to the story list).
4. Countertop row: top dots use list padding -8 (four 44 px hit areas overlap 8 px, row 152 px wide in a ~184 px card);
   cards with a top row use a flatter picture (aspect 2.6 instead of 1.4) so the row sits near the fold. Not verified in
   Studio; the card may still be a little taller than the 193 px list, so check at 667x375.
5. Reupholster chips: `OptionPicker` swatch() shows the swatch fabric colour as a round chip when the option is a swatch index.
6. Kitchen chairs s10, s11 (z 2.85) rot 0, s12, s13 (z 1.35) rot 12 (swapped; rot step 15 deg). Not visually verified.
7. Frosted glass: SmoothPlastic (no refraction), colour 240,245,248, Transparency 0.3. Clear glass unchanged.

Smaller findings: done, CollisionFidelity Box set on loaded meshes. Skipped: tab scroll hint, notice overlap, reupholster
frame colour (maybe by design), brief zone icon (needs art), gap grid limit, counter join heights, visual judgements,
camera yaw carry-over, asset console noise.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh --fix` all pass (551 unit tests).

## Round 2

1. `PieceLoader`: removed `mesh.CollisionFidelity = ...` (scripts cannot set it, see phase1-15 report). Each `loadOne` call in the worker loop is now in a `pcall`, so a failure never kills a worker and `onDone` always fires. Note: CLAUDE.md load speed 3 (box or hull fidelity) is not met for uploaded meshes, because fidelity comes from the upload and scripts cannot change it. It does not matter for physics since `CanCollide` and `CanTouch` are off. Revisit with `AssetService:CreateMeshPartAsync` and its CollisionFidelity option in a later phase.
2. B1: `PlaceMath.rotateOffWall` now passes `Recipe.mountInfo` to `Grid.check` and keeps `surface` on the candidate. Spec added for a sofa on a rug, a rug under a table and a base cabinet under a wall cabinet.
3. `HouseService.rebuildGreybox` overwrites `session.shown` entries in place (no nil then reassign), comments why, and pushes the owner's snapshot afterwards so clients refresh model references.
4. `usesGreybox` uses `Recipe.resolved` when the recipe is the base item, as `Assembler.build` does.
5. `OptionPicker` uses the fabric slot colour only; no chip without it.
6. Deleted `Budget.previewPoints` and its spec.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh --fix` passes.
