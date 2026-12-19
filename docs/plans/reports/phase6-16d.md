# Phase 6 task 16d: roof in the lead, zoom feel, eye hint, bath walks

Nothing was played in Studio; all checks are unit and engine specs.

1. Roof in the showcase lead. `ShowcaseTour.setOwnSlot` now stores the slot. `begin` and every lead frame (while no house is toured yet) call `RoofGuard.setToured` on the own plot, so the roof is off from the first showcase frame. `LobbyTour.setPhase("showcase")` sets a hand-off flag so the lobby walk's `stop` does not clear the toured plot (it used to run after `begin` and bring the roof back for the lead). `clearTour` still resets it when a house is toured or the tour ends.
2. Zoom out of eye mode did nothing for the first notches: eye zoom could sit between MIN_DISTANCE (3) and EYE_ENTER (4), where the pose is the pure eye pose and nothing moves. New `CameraMath.EYE_MIN_ZOOM` (= EYE_ENTER) is the floor of `eyeZoom` and of the zoom `enterEye` starts with. The half step near the blend (`stepFactor`) is removed: with the glide below it is not needed, and the blend now takes about 5 notches out.
3. Eye hint: the camera nudge is gone. The first approach to eye mode only fires the hint listeners (Main pulses the zoom control), so the camera never moves on its own.
4. Zoom glide: `CameraMath.smoothAlpha(dt, tau)` (exponential smoothing, frame rate independent). `ease` and `easeEye` take an optional separate alpha for the distance. Zoom uses ZOOM_TAU 0.17 s; pan, orbit and look keep 0.04 s.
5. Bath walks: with items left in the bath, the stand point by clearance alone could sit at the door (reproduced: round 12, walk 3, 2.3 m long, 1.2 m from the centre). `TourPath` now sends the walk to the nearest free cell to the middle of a small room (under 9 square metres, so the bath, hall, laundry) when its stand point is over 0.6 m from it.

Specs: CameraMath (every notch out of eye mode moves the pose, eye zoom floor, smoothAlpha frame rate independence, glide has no big first step and no stall) and TourPlan (every bath walk, rounds 1 to 12, walks 0 to 3, with 0 to 3 random extra items, gets within 0.6 m of the room centre or the nearest free spot to it; fails before the TourPath change).

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes; `python3 scripts/engine_test.py` 148 passed.

Concerns: small rooms other than the bath (hall, laundry, closet) now also walk to their middle, so their routes change slightly. The roof fix and glide feel need a Studio look. The lead roof fix assumes the own plot is the one the camera orbits.
