# Phase 6 task 17: lobby and brief walk-throughs

Status: done in code and Lune specs. Not watched in Studio.

## What changed
- `src/shared/round/LobbyWalk.luau` (new, pure): variants per loop (each scope, then the rooms no scope
  covers, then the whole house), shifted by round number; seed per loop; builds the route through
  TourPlan and TourPath (deck never a required stop, route length capped); `durationFor` fits the walk
  clock to the route so the camera moves at 0.6 m/s (0.5 to 0.7).
- `src/client/round/LobbyTour.luau` (new): runs while the phase is lobby or brief, using TourCamera,
  DoorSwing (doors swing open and fade near the camera), CeilingGuard (own ceilings shown), LightController
  (lights on), RoofGuard.setToured (roof hidden). The next walk is built while the current one plays.
  Any other phase stops it at once and restores the dollhouse camera, cutaway, roof, ceilings, lights,
  doors and floor marks. Own plot only, no server change. Written fresh; ideas from the discarded
  branch's LobbyTour, nothing merged.
- `src/client/Main.client.luau`: `LobbyTour.setHouse`, `setPhase` first in applyPhase, `zoneChanged`
  after a zone rebuild, and the zoom ceiling fade skips while the walk runs.
- `LobbyScreen.luau`: full screen dim lightened (0.35 to 0.78 transparency), countdown gets a text
  stroke. The brief card keeps its own panel.
- `docs/plans/phase6.md`: four lobby walk rows in the mode table.
- `tests/shared/LobbyWalk.spec.luau`: variants cycle, seeds differ per loop, speed 0.5 to 0.7 for every
  scope and loop over 6 rounds, loops differ, all indoor rooms walked across loops.

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`: all pass.
`python3 scripts/engine_test.py`: 148 passed, 0 failed.

## Unsure
- Not seen in Studio: the hard cut between loops, the lightened scrim, and whether the brief card
  covers too much. Whole house walks are about 35 m and take up to about a minute.
- Short routes (living, bath) take 8 to 15 s per loop.
- Bedroom walks are only in the "back" and "house" loops, so they come up every few loops.
