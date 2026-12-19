# Round autotest task 2: RoundProbe

## What changed
- New pure `src/shared/round/RoundProbe.luau`: `plan(zoneId, budget, seed): { Step }`, `missing(zoneId)`,
  `check(snapshot, steps): { string }`, `KINDS` (every kind, in plan order). `zoneId` is a `Types.ZoneId`
  ("kitchen" | "living" | "bath"), the same value the brief carries. Own Park-Miller Rng from the seed.
- `BotPlanner.luau`: added `BotPlanner.kit(zone, rng, budget)` (narrow door into the planner's candidate
  searches on one scratch house: `apply`, `ceilingLight`, `placeFloor`, `doorSpots`, `scratch`), exported the
  `Raw` type, and added `"redo"` to the `Op` type. No behavior change: `plan` and its specs are untouched and green.
- Spec `tests/shared/RoundProbe.spec.luau` (9 tests): every step ok in order for all zones x 3 seeds; kinds plus
  missing equal the full list; kitchen and living produce every kind; check clean after the run; check names each
  kind whose step was left out; undo/redo orphans named; same seed same plan; undo immediately followed by redo
  (and the pair changes nothing); door first, removal last.

## Kinds per zone (same for every seed)
- kitchen: all 11 (door, ceilingLight, wallRemove, paint, refinishFloor, ceiling, itemTier, place, undo, redo, remove).
- living: all 11.
- bath: ceilingLight, paint, refinishFloor, ceiling, itemTier, place, undo, redo, remove. `missing` = door, wallRemove
  (the bath scope has no run a doorway fits in, and its one run is occupied).

Plan order: door, ceilingLight, wallRemove, paint, refinishFloor, ceiling, itemTier, place, undo, redo, remove.
Option choices are cheap (smallest surfaces, item `clean`, cheapest floor items); nothing fails on budget.
`args` may have nil holes: unpack with `table.unpack(args, 1, 10)` (HouseState ops take up to ten).
The undo/redo pair follows the `place` step. `ceiling` is a repaint, `itemTier` a clean on a start item,
`refinishFloor` a refinish of the smallest floor surface.

## Things the engine and AutoPlay tasks must know
1. Door and wall removal cannot both be visible in the final snapshot. In kitchen and living the scope has exactly one
   run where a doorway fits (w_dining_kitchen, w_living_entry), and it is also the run the removal opens; removing
   a run drops its doorways. So the plan cuts the door first, then removes that run, and `check` excuses the door
   when a later wallRemove step names the same run. To see the doorway in the model, assert it between the door step
   and the wallRemove step (steps are in order; the door is steps[1] in kitchen and living).
2. The ceiling light is bought before the removal, not after: a merged room holds two start fixtures and the
   planner's one-fixture-per-room swap rule then refuses every light (0 of 40 draws after the removal in living).
   Not changed in BotPlanner, as it is behavior.
3. `check` cannot see undo and redo (no mark of their own). It checks they come as a pair, in order.
4. A `wallRemove` on the held house with the item removal can also drop door items standing in that doorway; the
   `remove` step picks a start item that is not the item tier target or the swapped ceiling fixture.

## Results
`lune run tests/run` and `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.
