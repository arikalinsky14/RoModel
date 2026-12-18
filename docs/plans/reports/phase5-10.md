# Phase 5 task 10: bots and voters

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes.

## What changed

- `src/shared/round/BotPlanner.luau`
  - New op `editWall` (args are the `HouseState.editWall` arguments). The scratch house now gets the
    house (`Zones.house`) when the zone is one of its scope views, so wall edits are possible.
  - `wallPhase` runs first in `plan`: about a third of kitchen rounds remove `w_dining_kitchen`
    (the beam is paid by the normal wall cost) and of living rounds `w_living_entry`; separately 30
    percent of rounds try up to 12 random six cell doorways in any run (HouseState refuses most).
    Every action goes through `HouseState.editWall` on the scratch house, so no rule is bypassed.
    Wall edits must fit the budget cap like a purchase.
  - When an item stands on the run (living: armoire `l4`), the bot takes it down first (`remove`)
    and then removes the run, as a person would. The pair is one accepted sequence.
  - After the wall phase everything else (intents, surfaces, buying, top up) reads
    `scratch:zone()`, the post-edit geometry, so placements land in the merged room legally.
  - `BotPlanner.wallActions` exposes the wall phase alone so the spec can count 300 seeds cheaply.
  - `attempt` no longer replays the scratch house after a refused first action (a refusal changes
    nothing). This keeps planning fast now that a replay includes a wall edit (about 17 ms).
- Server: `BotService.applyPlans` already applies the actions in array order and calls
  `HouseService.republish` once, which runs the `HouseBuilder` shell sync once. Wall actions are
  always first in the array, so walls apply before items and surfaces, in one go. No server change
  was needed (`src/server` untouched).
- `src/shared/round/BotVoter.luau`: `BotVoter.openPlan(snapshot)` reads `snapshot.walls.removed`;
  an open plan adds +0.15 to the content term (range now [-0.35, 0.65]). `roomFit` judges items
  against the geometry built from the snapshot's WallEdits (merged room), for scope views of the
  one house.

## Tests

- `tests/shared/BotPlanner.spec.luau`: 50 seeds per scope (kitchen, living, bath) replay with every
  action accepted in order, wall edits before item actions, wall plans stay under the cap; 300
  seeds: 115 of 300 kitchen rounds and 115 of 300 living rounds open the plan (38 percent, bounds
  20 to 45 percent are asserted as 60 to 135); the kitchen opening is on the bill; bath plans only
  ever edit `w_bath_hall`, never remove a run.
- `tests/shared/BotVoter.spec.luau`: open plan gives a content gain of 0.15 and never a lower
  star count, and a higher one for some noise.
- Existing specs that replay bot plans (BotContent, HouseView, ZoneContent, BotPlanner) now build
  their state with `Zones.house`, and look at `state:zone()` for the merged geometry.

## Notes and concerns

- Bath rounds never cut a doorway: the only bath-scope run, `w_bath_hall`, is too short to take a
  second doorway beside `d_bath_hall`. Doorways appear in about 2 of 50 kitchen plans and none in
  living plans in the sample; the doorway path is rarely taken (most random runs are refused).
- Plans now consume more rng draws than before, so every bot plan for a given seed differs from
  earlier phases. Required fixes still ignore the budget cap (pre-existing; kitchen seed 39 ends
  at 1.30 of budget with no wall edit).
- `BotService` and the HouseBuilder path were not run in engine tests (the engine suite is
  unchanged and passes in check.sh).
