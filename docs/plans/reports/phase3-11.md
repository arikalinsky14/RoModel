# Phase 3 task 11: Showcase tour camera and before view

## What changed
- `RoundTuning.SLOT_SPACING = 400`; PlotService uses it, and the client uses it for plot origins.
- `src/shared/round/TourSchedule.luau` (pure) with `tests/shared/TourSchedule.spec.luau`: which house is on show and whether its before view is up at a server time (before the first start: first house, before view; after the last end: last house, after view).
- `src/client/round/TourCamera.luau`: `start(zone, origin)` / `stop()`. Reuses DollhouseCamera at its default pose (pitch 50, zone-fitting distance 13.3 m for the test zone) with control off and the 6 deg/s orbit, so the Scriptable camera and Cutaway keep working unchanged.
- `src/client/round/BeforeView.luau`: `show(plot, origin)` (returns the clone's Room), `hide()`, `destroy()`. Clone of Room repainted from `TestZone.startSurfaces` with an empty Reno, start items via `Assembler.build` at `World.placementCFrame`. Real Room and Furniture parts get LocalTransparencyModifier 1 while shown (wall Stubs go back to 1, not 0, on restore, matching Cutaway.stop). Built once per house, kept unparented on hide, destroyed on house change or tour end.
- `src/client/round/ShowcaseTour.luau` (new, not in the brief's file list): orchestration. `begin(show)`, `finish(): boolean`, `setCompare(held)`, `isActive()`. Polls on Heartbeat by `workspace:GetServerTimeNow()`. The Cutaway runs on the real room, and is swapped to the clone's Room while before view is shown (the cutaway owns LocalTransparencyModifier on the real walls, so the two cannot share a room). Task 12's vote bar should call `ShowcaseTour.setCompare`.
- `InputActions.bindHold(action, keys, fn(held))`; `B` is bound to compare in Main.
- Main: showcase begins the tour; leaving showcase (results or lobby) ends it and restarts DollhouseCamera and Cutaway on the player's own house (orbit on via the existing applyPhase tail).

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass (stylua, selene, luau-lsp, rojo build, Lune tests incl. TourSchedule).

## Studio checks for task 15
1. Fast mode round: in showcase each house is toured in turn; the camera orbits slowly and the whole house is framed on a phone-landscape viewport.
2. At each house start the before view shows (damaged cabinets s1 to s5 with their flaws, grimy walls, dining carpet damaged); it clears at afterAt and the finished house shows.
3. Front walls drop (cutaway) in both before and after views; no flash of full walls when switching.
4. Hold `B` during the after view: before view returns, releases on key up. (Touch compare button comes with task 12 via `ShowcaseTour.setCompare`.)
5. After showcase (results): camera back on own house, orbiting, no leftover `BeforeView` model in Workspace once the tour ends, real walls and furniture visible, wall stubs hidden where cutaway not applied.
6. Own house toured too: no HUD, no placement input.
7. Join mid-showcase: tour starts on the current house.

## Unsure
- Not run in Studio. Cutaway.start on the clone relies on `Wall_*` children being present at clone time (cloned from replicated Room; Persistent streaming).
- Distance and phone framing use the existing default fit; tune in task 15 if a corner clips.
