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
