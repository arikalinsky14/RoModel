# Phase 5 task 7: rounds and scopes

Commits: 833c35d (part 1: items 1 to 5, 7), then the port commit (item 6, this report).

## What changed
1. Scope draw. The brief's `zone` already is the scope id (task 4a/6 made zones scope views), so the
   draw was in place: `RoundBrief.drawRound` picks a scope with one rng value, then the rest with that
   scope's reference. Added the `RoundBrief.drawScope` alias of `drawZone`. Reset: `HouseService.beginRound`
   builds a fresh `HouseState` (empty `WallEdits`, start items and surfaces, empty undo and redo stacks) and
   `publish` runs `syncShell`, which calls `HouseBuilder.update` from the shell's built edits back to the
   empty edits, so the plot's shell returns to the start house with no swap. This was already wired in task 6;
   task 7 adds the specs. Undo history is cleared because a round always makes a new state (the ledger's
   "clear history when scope changes" holds by construction; no state outlives a round).
2. Surprises: `ZoneSurprises.draw(scope, rng)` is drawn once per round in `RoundService.enterBrief` and the
   same list goes to every house (phase 4 rule kept). Targets already follow the face and patch ids from task 3,
   and `Budget.revealed` matches on base ids (the `@room` part is stripped). Spec added (below).
3. To-do and fixes: the client reads `ZoneClient.get().fixes` and `snapshot.fixes` (scope fixes through the
   `Zones` view), `TodoModel.build(zone, ...)`. Nothing assumed two rooms; no code change. Spec added that
   each scope's snapshot fixes and to-do rows equal its own fixes on the whole-house snapshot. Not run in
   Studio.
4. Roof: `PlotService.setRoofShown(shown)` sets the plot attribute `RoofShown` and, on every part of the
   `Roof` model (hip plates and `GarageRoof`), `Transparency` 0 or 1 and `CanQuery` true or false (a hidden
   roof must not block placement or camera rays). `RoundService.onPhase` calls it with
   `RoundTuning.roofShown(phase)` (new pure helper: hidden in renovate only). New plots follow the current
   state, so a plot built mid renovate starts hidden. Default (lobby) is shown.
5. `HouseService`: Undo and Redo pick the EditWall limiter (2 per second, burst 5) when the step they would
   take holds a walls change (`HouseState.topIsWalls(redo)`, new, on the State type), else the normal limiter.
   `Remotes.luau` notes that clients pass exactly the action's arguments (`select("#")` counts a trailing nil)
   and the Undo/Redo limiter rule.
6. Port: `HouseState.spec` and `HouseStateMounts.spec` now run on the kitchen scope of House1994
   (`Zones.get("kitchen")`, `Zones.house`). Ids: s1..s5 became k1..k5 (same cabinets), `K_N` is the run
   `ex_n_kitchen` at cellZ 55, `wall_K_N` is `wall_ex_n_kitchen`, the stained `wall_K_W` is `wall_w_east_b_a`.
   The surprise spend numbers (302 + 1500, 358, 1880) came out identical on the real house.
   The fixture `tests/fixtures/TestZone` and `ZoneKit` were NOT removed: `Grid.spec`, `PlaceMath.spec`,
   `CameraMath.spec` and `CutawayMath.spec` still use TestZone (ZoneKit is TestZone's builder).
7. New `tests/shared/RoundReset.spec.luau` (7 tests), `RoundBrief.spec` (scope draw spread within 20 percent
   over 600 draws, brief budget bounds), `RoundTuning.spec` (roofShown).

## Changed assertions in the ported specs (nothing weakened; coordinates and ids re-derived)
HouseState.spec:
- Counts: 16 placements became 58, 10 surfaces became 71 (the whole house is in every snapshot); also in the
  lock test (`#snap.placements`).
- Wall placement tests: the starting cell for a north wall mount must lie in the wall's room, so the old
  cellZ 10 and 3 became 40 and 35 (cellZ 10 is outside every room and reads out_of_bounds); the normalized
  cellZ 26 became 55.
- Overlap check in "replace arguments": candidate cell 13 (next to s2 at 12) became 82 (next to k2 at 83;
  the old layout was mirrored).
- Moving k4: target 31 became 63, undo returns 74 (was 21); free floor spots (40,5) and (21..22,5) became
  (70,46) and (80..81,44).
- Bought spots on the north wall: 32 became 63 (west of k5, free), 60 (time_up case) became 63; the 16.5
  bad_args case became 79.5.
HouseStateMounts.spec:
- All cells re-derived: north wall items east of the window at 83, 87, 91 (touch and overlap at 90); table at
  (44,43) in the dining room instead of (20,14), chair at 32, rug at (44,35), console, bookshelf at 34,
  side table at 32.
- Wall end: old (34 ok, 35 bad_args) became 93 ok, 94 out_of_bounds (the room edge at x 14.25 comes before
  the wall end at 14.4), 95 bad_args, plus a west end pair 60 bad_args, 61 ok (the old "cell 1" case).
- Doorway gap: run `w_dining_kitchen` face b, rot 18, cell 38 ok (touching the doorway at z 6.0), 39 bad_args.
- Carry: the table moves by (-4, +4) not (+10, +6) (east of the table the dining doorway keep-clear strip
  is too close), p3 offset assertion is TX - 2.
- `rug_round` out of bounds: cell 300 instead of 60 (far outside the house).

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS PASSED.
No engine tests run (task 13). Roof visibility and the limiter choice are not covered by Lune specs (Roblox
code); `topIsWalls` and `roofShown` are.

## Open and for review
- `PlotService.setZone` and the `enterBrief` pcall fallback are now almost dead (setZone cannot fail), left alone.
- The client (`Main.client`) still waits for the Room `ZoneId` tag and restarts camera and cutaway when the
  scope changes; if the next round draws the same scope, `ZoneClient.apply` returns false and the Cutaway is
  not restarted after the reset (it scans once); task 8 owns the cutaway re-scan.
- The ledger row and follow-ups were not edited (outside the brief's file list).
