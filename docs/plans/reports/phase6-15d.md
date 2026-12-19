# Phase 6 task 15d: last recheck items (14c)

BASE 1d6a79f. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes (all steps, Lune 960+ specs). Nothing was run in Studio (no Studio in this session), so every frame time below is an estimate from reading the code, not a measurement. Items 1 and 4 need a recheck by eye and by frame log.

Commits: item 5 a433d75, item 4 (next commit), items 2 and 3 19f78fb (one commit: both change `TourPath` and could not be split cleanly), item 1 the last commit.

## Item 1: the cut frame

What ran in the cut frame before (15c state) and now. Estimates for a phone, a house of about 2000 parts.

| Step at the cut | Before | Now |
|---|---|---|
| `BeforeView.show`: `container.Parent = workspace` (whole clone enters the world) | 10 to 25 ms | 0. The container is in the world from the start of the build, far below the plot (HIDE_Y -3000), and each wall, floor and item is parented in the same 4 ms slices at lead time |
| `BeforeView.show`: lifting the clone | n/a | one `PivotTo` of the container, 1 to 3 ms (native, one call) |
| `setReal(true)`: LocalTransparencyModifier writes on every real part | 3 to 6 ms | 0 when the plot is unchanged: `BeforeView.preHide` wrote them a few per frame in the lead time (step 7). Changed plot: recollect and write as before |
| `Cutaway.start` first full read of every wall (`readWall`) | 5 to 10 ms | `Cutaway.prepare` reads the clone's walls (step 8) and the real room's walls (step 9) at lead time; `start` adopts them (apply, hook flaws, evaluate remain, 1 to 3 ms) |
| `LightController.setViewed` | 1 to 3 ms (list warmed in 15c) | unchanged, list already warmed (clone and plot) |
| `DoorSwing.apply` | under 1 ms | unchanged (list warmed in 15c; runs at walk start, not at the cut) |
| `TourCamera.start` / `DollhouseCamera.start` (connections, pose) | 1 to 2 ms | unchanged, not worth a change |
| `HouseGeo.build` / `HouseGeo.shared`, `EditsCodec.decode`, `TourPath.build` | at lead time since 15c (steps 2 and 3) | unchanged |
| House 1 of a showcase: everything above in one frame, plus clone build and path builds with no lead (71 to 121 ms at tour start) | one frame | the server now starts the showcase `showcaseLead` seconds (2 s normal, 1 s fast) before the first house. The client runs the same prepare steps for house 1 during that lead and the camera keeps orbiting the own house. |

Expected cut frame after: about 5 to 8 ms of work on top of the normal frame (PivotTo, Cutaway adoption, setViewed, camera start), against 40 to 85 ms before, if the estimates hold. Residual risks: one `PivotTo` of the whole container, `Parent` of single walls in the slices (each is one engine call, a wall with openings can cost 1 ms), and the unsliced `GetDescendants` calls.

Changes:
- `RoundTuning.Lengths.showcaseLead` (new, normal 2, fast 1). `RoundMachine.beginShowcase` starts house 1 at phase start + lead, so every `ShowSlot` time and the phase end shift by the lead. Specs updated (`RoundMachine`, `RoundTuning`). Players see their own dollhouse for 2 s longer before house 1 (no text, nothing new on screen).
- `BeforeView`: built far below, parented early in slices, `PivotTo` up at `show()`. `CanQuery` and `CanTouch` are set before a piece enters the world. Per-clone hidden list (`hiddenParts`, `hideAt`, `hiddenOn`), `BeforeView.preHide(plot, deadline)`, `discard()` restores anything hidden ahead. A half built clone that is dropped is now taken out of the world (`dropJob`), since its container is already in it.
- `Cutaway.prepare(room, origin, deadline)` and `Cutaway.forgetPrepared()`; `readWall` takes the origin as a parameter (no module state, so a read ahead cannot disturb the running cutaway). Only complete walls are read ahead, nothing waits.
- `ShowcaseTour`: `prepareSlot(entry, hideReal)` (the old `prepareNext` body, steps 7 to 9 new), lead handling in `reconcile`, `setOwnSlot` (called from `Main.client.luau`). During the lead the own plot is not hidden ahead (the camera is on it), so a house 1 that is the own house still pays the real part writes at the cut (3 to 6 ms).

Not checked in Studio, please look at: the clone far below must not show (nothing should render at y -3000 from the dollhouse or walk cameras), the lift must land exactly on the plot (a seam against the real house would show in compare), and the first house of a showcase.

## Item 2: bath routes look the same

`TourPath` now plans the view as well as the route (`viewFor`, seeded, pure):
- Start facing: spread over four quadrants by `seed % 4` (a seed is round * 100 + slot, so the slots of one round land in different quadrants) with a seeded nudge of 0 or 20 degrees either way, so slots of one round differ by 50 degrees or more. The view turns into the route heading over the first 1.6 m (`TURN_IN`).
- A mid-route glance (`GLANCE_WIDTH` 1.4 m at 30 to 65 percent of the route): the look direction turns 25 to 50 degrees to a seeded side, and in 40 percent of the walks it also tilts up 32 degrees (`Sample.pitch`, new; `TourCamera` applies and smooths it). The glance never touches the start or the end (pitch 0 there; the focus blend still wins at the end).
- The hall: the bath scope already includes the hall room, so no extra "extend into the hall" step was added. The route drops the hall when it does not fit the slot at 0.7 m/s (item 3), which is why bath walks mostly stay in the bath.
Spec: for 20 rounds, at least 3 of the 4 slots start facing 45 degrees or more apart; some walks look up and some stay level; pitch is zero at start and end.

## Item 3: walk speed

The caller now passes `maxLength = lengthFor(walk)` (0.7 m/s) instead of the 1.2 m/s cap, so a long route drops its last rooms until it fits at 0.7. In a single room the linger laps and the final stance could still overshoot: the linger legs are now refused when they would push the walk (plus the way on to the focus) past the length, up to 3 stand points per room, and as a last step a one room route still over the length keeps only the start, the end and the single middle waypoint that gives the longest walk that fits (else walks straight from start to end; the camera then slows to as low as 0.35 m/s). Speeds over 0.7 now only happen when a route cannot shrink, and none did in the specs: 61 seeds each of kitchen, living and bath with the game's options (focus, 13 s walk) had a top cruise speed of 0.71 m/s (rounding) and no walk above 0.72. The 1.2 m/s cap (`MAX_SPEED`) stays as the hard limit. Spec added. Side effect: some walks are shorter and slow (0.35 to 0.6 m/s) with a look-around at the end, which is the previous 15c behaviour for short routes.

## Item 4: ceiling chips

Knockdown and popcorn are drawn from shapes instead of the texture image, so no image was baked or uploaded: knockdown is five big soft blobs (light, 16 to 28 percent of the chip across), popcorn is 64 dense small dots (3 to 5 percent) in a dark brown on a darker ground, smooth stays a flat chip. The layouts are fixed, pure in `ChipLook.ceilingStyle` (spec: few large blobs against dense fine dots, popcorn darker than knockdown, popcorn dots darker than their ground, knockdown blobs lighter than theirs). `OptionPicker` draws them (64 small frames for a popcorn chip, only while the picker shows). Not looked at on a phone.

## Item 5: debug attributes

`RoundService.start` clears `RoundFast` and `RenovateSeconds` from Workspace on start unless running in Studio with `KeepDebugAttributes = true` set on Workspace (the Studio-only test flag). Pure part: `RoundTuning.staleDebugAttributes(has, isStudio, keep)` with a spec. A Studio session that wants fast rounds now sets `KeepDebugAttributes` as well (or uses the debug menu). Ari's local place file still carries the two saved attributes; the server clears them on the next start, but the file keeps them until saved again.

## Concerns

- Nothing here was run in Studio. The riskiest change is the clone far below with a `PivotTo` lift (item 1); if it misbehaves, the fallback is the 15c behaviour: build at the plot and parent at show.
- The 2 s lead changes the server schedule (all `ShowSlot` times, phase end). Votes and bots read the same list, so they follow.
- Files outside the brief list touched: `src/shared/round/RoundMachine.luau`, `src/shared/round/RoundTuning.luau`, `src/client/camera/Cutaway.luau`, `src/client/round/TourCamera.luau`, `src/client/Main.client.luau`, `tests/shared/RoundMachine.spec.luau`, `tests/shared/RoundTuning.spec.luau`.

## Round 2

Review fixes. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes. Not run in Studio.

Must-fix:
1. `ChipLook`: `Dot`, `Style`, the blob table, `popcornDots` and `ceilingStyle` are at module top level. New spec "ceilingStyle works before any backdrop call" is the first test in the file (Lune caches the module, so it only proves the point while no earlier test calls `backdrop`).
2. `BeforeView.unhide(plot)` (new) restores what `preHide` hid on the staged clone. `ShowcaseTour.reconcile` calls it when a slot is entered with `wantBefore` false. `BeforeView.show` now calls `discard()` when the staged clone belongs to another plot.
3. `prepareSlot` skips the real room read ahead when `Cutaway.isRunningOn(room)` (new) is true, so the own house during the lead is not read while cut.

Should-fix:
4. `TourPath.Options.viewIndex` (new): the start quadrant is `viewIndex % 4` (fallback: the seed hash). `ShowcaseTour` passes the slot's place in the show. New spec with slot sets that are all alike mod 4: 3 of 4 start facings 45 degrees or more apart.
5. Clone parts get `Anchored = true`, `CanCollide = false` (room and furniture).
6. Prepare steps reordered: 7 clone walls, 8 real walls, 9 hide. `preHide` only runs in the last 1 s (`HIDE_AHEAD`) before the slot starts.
7. `docs/debug-menu.md` and `RoundTuning` comment mention `KeepDebugAttributes`.
8. During the lead the slice is `LEAD_SLICE` = 10 ms. `finishJob` warns once, Studio only, when a clone had to be finished in the cut frame.
9. Decision 12 in `docs/plans/phase6.md`: bath hall extension dropped, with the reason.

Nits: a showcase with no houses has no lead (`RoundMachine.beginShowcase`, spec added); `clearTour(keep)` calls `Cutaway.forgetPrepared(keepRooms)`, which drops aheads of rooms not being adopted; the `BeforeView.prepare` record and coroutine are built once; `TourPath` stationary samples use the raw route heading of the previous sample (`heads`), so the glance is not added twice; `popcornDots` cached; `RoundService` calls `IsStudio` once.

Files outside the brief list: `src/client/camera/Cutaway.luau` (`isRunningOn`, `forgetPrepared(keep)`), `src/shared/round/RoundMachine.luau`, `tests/shared/RoundMachine.spec.luau`, `src/server/round/RoundService.luau`.

Unsure: the step reorder means walls are read before the hide window, so with a very short lead (fast rounds, 1 s) the hide step for a non-own house 1 may start at the lead start; fine, but unchecked in Studio.
