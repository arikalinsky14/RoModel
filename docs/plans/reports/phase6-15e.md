# Phase 6 task 15e: deck and bath walks, doors, next house hide

## Cause

Specs fed TourPath different inputs than ShowcaseTour does. The old specs built paths without `maxLength`/`minLength` caps and without the start items as obstacles. Live, ShowcaseTour passes `maxLength = lengthFor(13)` (8.4 m) plus the start item footprints. I factored the input building into a pure `TourPlan.inputs` (src/shared/round/TourPlan.luau), used by ShowcaseTour and by the new spec `tests/shared/TourPlan.spec.luau`, which builds over the real House1994. The repro showed:

1. Deck: the deck was in `walkRooms` and the grid was extended (gate and sliding door were fine), but the 8.4 m cap in `TourPath.build` dropped rooms from the end of the route one at a time, and the deck, visited first, was the room it dropped (kitchen alone fit; deck plus kitchen was 11 to 14 m). Result: rooms = kitchen only, 0 gates, the walk stayed indoors (max z about 8 m, deck starts at 8.55 m).
2. Bath: bath plus hall exceeded 8.4 m, so the hall was dropped, leaving the bath alone. The bath with its start items (tub, toilet, vanity) is tiny: routes of 0.4, 2.7, 2.7 m (matches the Studio 2.3 m and "turns on the spot"). The start yaw spread also collapsed: a route shorter than FACE_BLEND (1.2 m) turns toward the focus from the first sample (live 135, 91, 109, 112), and the up tilt is damped by the same blend and the 1.4 m glance width.

## Changes

- Item 1 (commit "deck required"): `Options.required` (TourPlan passes the outdoor rooms in the walk, so only when the deck changed). The cap drops other rooms first and never a required room. A deck route may then pass 1.2 m/s a little (worst seen 1.29 m/s, 15.4 m); I did not shrink it further.
- Item 2: `Options.hardMax` (= `maxLengthFor(walk)`, 14.3 m). If dropping rooms collapses the route under half of `maxLength`, the full scope is kept when it fits `hardMax` (bath plus hall: 8.2 to 8.8 m, about 0.7 m/s, moves the whole slot). Start yaws are now the quadrant plus nudge again (spec: consecutive houses at least 45 degrees apart in every scope, 12 rounds) and a spec checks at least 20 percent of live walks tilt up 20 degrees or more per scope.
- Item 3: spec "every doorway a live route passes swings its door" runs `TourDoors.plan` over live route samples (bath, living, kitchen, 8 rounds, 4 indices); every crossed doorway opens, and at least one is crossed. DoorSwing needs no change.
- Item 4: `prepareSlot` no longer calls `BeforeView.preHide`; the real parts are hidden in the cut frame by `BeforeView.show` (its existing `setReal`). `hideReal`, `HIDE_AHEAD` and `ownSlot` removed (`setOwnSlot` kept as a no-op for the caller). `BeforeView.preHide` is left in place, unused.

## Checks

`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes. `python3 scripts/engine_test.py`: 141 passed, 0 failed.

## Not verified in Studio

All of it. Specs now use the live inputs, but the live yaw numbers in the 14d report could also include camera effects (walk starting a little late, TourCamera low pass) that I cannot see from here. Cut frame cost of hiding the real parts (estimated 3 to 6 ms) is not measured; recheck cut frame times.

## Round 2: bath walks no longer pace

Studio recheck (phase6-15e-check.md): bath walks met the speed numbers but paced back and forth on a line about 1.4 m long between bath and hall, turning about every 2 s.

Cause: the bath with its start items is tiny, so the base route is 2 to 3 m and `TourPath` lingering added laps (hall, bath, hall...) to reach `minLength` (8.4 m), retracing the same corridor.

Fix in `src/shared/round/TourPath.luau`:
- New `reversals` count (corners turning over 150 degrees, segments under 5 cm ignored).
- A lingering leg is dropped if the route would then have more than one reversal. Up to 6 seeded stand points per room are tried, so a loop through free space is still taken when one exists.
- The walk back to the focus room and the final stance leg are skipped when they would add a second reversal (the view still turns to the focus over the last metre).
- When no further leg fits, the route simply ends early and `TourPath.at` slows to MIN_SPEED (0.35 m/s) and does the existing slow look-around (20 deg/s, seeded direction) for the rest of the slot, with the glance and tilt unchanged.

Specs (`tests/shared/TourPlan.spec.luau`): new "bath walks reverse direction at most once" over 20 rounds x 4 indices. The old "move for most of the slot" bath spec is relaxed to a route of at least 1 m (some are 1.4 m) at no less than MIN_SPEED, since a bath walk is now short by design (about 1.4 to 4 m, then the look-around). Start-yaw spread, tilt, deck and door specs unchanged and green.

Not verified in Studio: how the longer look-around reads by eye (about 3 to 8 s of turning in place per bath walk).
