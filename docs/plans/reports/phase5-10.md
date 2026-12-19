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

## Round 2

Review found bots far slower after task 10 (kitchen plan 37 ms before, 166 ms mean and 1344 ms
worst after; 11 voters x 12 living houses 10.8 ms before, 3380 ms after). Fixed:

- Cause of the planner cost: every rollback replayed the wall edit, and each replay ran
  `WallEdit.firstBlocked` (a `Grid.check` of every placement against old and new geometry, 6 to 8
  ms) plus a new `HouseGeo.build`. `HouseGeo.shared(src, edits)` (new, in `HouseGeo.luau`) returns
  the same read only Geo for equal edits (24 in total per server, LRU), used by `HouseState`,
  `WallEdit.apply` and `BotVoter`. `firstBlocked` memoizes by (old geo, new geo, placements).
  Replayed wall edits now cost about 1 ms.
- `attempt` returns the refusal reason and id; `probe` is gone, `openRun` reads the reason from
  the attempt (no second probe, no rebuild on a refusal).
- `BotVoter.liveZone` reads the shared geometry, so a ballot builds each house's live zone once
  per distinct edits (a cache lookup after that). `content` computes it once for open plan and
  room fit.
- `BotService.beginRenovate` plans one bot per frame in a `task.spawn` thread with its own
  `Random` seeded from the round rng. A `planRun` counter drops stale work when renovate ends or
  the round resets. A bot whose plan is late does nothing.
- Open plan (voter): `BotVoter.openPlan(snapshot, zone)` reads the live geometry (kitchen and
  dining seed cells, or living and entry, in one room), not the removed flag.
- Doorways: `doorSpots` lists (run, start) where the run's faces are in scope, six cells are
  plain wall and no doorway touches either end; `cutDoor` picks among those. Kitchen 48 and
  living 47 doorways over 300 seeds (about 16 percent against the 30 percent drawn, the rest are
  refused by crossing runs, items or the cap); bath still 0.
- `Zones.isScopeView(zone)` replaces the duplicated scope-view identity check (planner, voter).
  `wallActions` comment corrected.

Timings (Lune, this container):

| | before task 10 | task 10 | round 2 |
|---|---|---|---|
| 50 kitchen plans, mean per bot | 39 ms (worst 130) | 86 to 166 ms (worst 580 to 1344) | 36 ms (worst 159) |
| 11 voters x 12 living houses | 4.9 ms | seconds (reviewer: 3380 ms) | 4.3 ms |

Tests: timing spec (50 kitchen plans under 6 s, about 3x the old 2 s total; runs in about 1.7 s),
doorway rate over 300 seeds (doors > 0 and 40 to 120 for kitchen and living), a test that a bought
item stands on the dining side of the merged kitchen (27 items over 38 open kitchens), and the
misleading bath test renamed.

## Round 3

- `WallEdit.firstBlocked`: returns nil at once when oldGeo == newGeo (a weak-keyed row that holds
  its own key never frees it, since Luau weak keys are not ephemerons, so moving a run onto its own
  cells pinned a 1.8 MB Geo). Each inner memo row is now weak keyed too.
- `HouseGeo.shared`: the cache is per server (one shared house source), not per house; cap 24 in
  total with LRU eviction instead of clear-all (report wording above corrected). Cached Geos are
  frozen (geo, zone, zone walls and rooms, segs, exterior); the whole suite passes, so nothing writes
  into them.
- `editsKey` only counts removed and closed ids whose value is truthy.
- Test: moving `w_add_1` onto its own cells returns the same frozen Geo and `firstBlocked` is nil.
  Lune's `collectgarbage` rejects "collect", so no collectability spec; the early return is the
  covered behavior.
