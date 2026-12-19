# Phase 5 task 5: wall edits on the server

Status: all five items done, `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes (667 unit tests, 31 new in `tests/shared/WallEdit.spec.luau`, all on House1994).

## What changed

- `src/shared/house/WallEdit.luau` (new, pure). `WallEdit.apply(ctx, action)` returns `{ ok, reason, id, blocking, edits, geo, cost }`. Rules per decision 9: remove, add, door, close, move (remove + add on the intermediate geometry, one outcome). Added runs normalised a <= b, ids `w_add_<n>` / `d_cut_<n>` server made (smallest free). `WallEdit.firstBlocked(placements, oldGeo, newGeo)` re-checks placed items (Grid.check legal before, illegal now), used by add, door, move and `HouseState.setEdits`.
  - Reasons: bad_args (not integers, not axis aligned, length outside 2..60, door not 1 cell from ends or other doorways, unknown action), not_found (no such run or doorway, already closed), out_of_scope (exterior id, or a face with no room or any room out of scope, per face; added cells and both sides checked the same way), out_of_bounds (off grid), overlap (wall or doorway cell, floor not on both sides of a doorway, 0.8 m keep-clear strip of an existing doorway, crossing run), occupied (item footprint on added cells, wall mount or door mount on a removed run or closed doorway, item newly illegal after the edit; `blocking` / result `id` names the item for the client pulse), sealed (a room with no way in that had one before; door cells or exterior door cells count).
- `Budget` (decision 10): `Budget.wallCost(runs, edits)` is derived from the edits, so undo refunds exactly and order never matters (demolition $120/m, beam $1,800 per load bearing run, new wall $220/m, cut $450, close $380). `Budget.spent` takes an optional wall cost; HouseState passes it. Strip patches (`floor_strip_*`) cost a flat $40 per metre for any fix, free when every other floor piece of their room is replaced (`surfaceCost` gets an optional all-surfaces list). `fixStatus` for a surface target now counts `<target>@<room>` pieces (all good) and treats a target whose wall was removed as done.
- `HouseState`: `editWall(action, p1..p5)`, `zone()` (live ZoneDef), `setEdits` now returns a Result, re-checks items (`occupied`, state untouched) and rebuilds surfaces. History entries gain a `walls` change holding whole before/after states (edits, surfaces, start looks, geometry), on the same undo/redo stack as items. Surfaces are rebuilt per piece: a floor piece takes the finish of the old piece of the same patch (same room first, else the biggest), a face piece that of the same run, side and room (else biggest span overlap); strips and new wall faces are new (strip: damaged, crack, bare subfloor look; new face: good, beige). `room.startSurfaces` is rebuilt too so the painter finds looks for new ids.
- `HouseGeo.build`: exterior walls now take the room beside their midpoint (a merged or split room otherwise leaves `wall.room` pointing at a dead id, which made Grid reject mounts on exterior walls and Scope mark them out of scope).
- `ArgCheck.editWall(action, p1..p5, extra)` and the `EditWall` remote in HouseService (rate limited `handle`, ArgCheck, locked/phase through `handle`, then `state:editWall`). `publish` refreshes `session.zone` from `state:zone()` so poseOf and CounterJoin use the edited geometry.
- Phase gate: the existing `handle` locks a house outside renovate (the state is locked until `unlock`), so no extra phase check was added.

## Files touched

New: `src/shared/house/WallEdit.luau`, `tests/shared/WallEdit.spec.luau`, this report.
Changed: `src/shared/house/{HouseState,ArgCheck,HouseGeo}.luau`, `src/shared/reno/Budget.luau`, `src/server/house/HouseService.luau`, `docs/plans/phase5.ledger.md` (row 5).
Outside the brief's list: HouseGeo (exterior wall room, needed for item re-checks) and Budget.fixStatus.

## Decisions I made (flag if wrong)

- Exterior id on any action is `out_of_scope`, an unknown id `not_found`. Geometry nonsense for a doorway (too near an end or doorway) is `bad_args`; overlapping a wall, doorway cell or keep-clear strip is `overlap`; items are `occupied`.
- Removing a run you added this round just drops it from `added` (costs nothing); its doorways and their `closed` flags go with it. Same for doorways on a removed start run. Closing a doorway you cut this round keeps both (450 + 380).
- Close and remove check wall/door mounts on the run only, not every item (merges cannot make items illegal); add, door and move re-check all items.
- The fix `wall_..` pieces rename on a split; fixes follow via `@` matching.

## Concerns

- Surprises target piece ids: a surprise on a face or floor piece that a split renames (`@room`) or a removal deletes stops revealing. Task 7 (rounds and scopes) should decide whether surprises follow patch and face.
- Doorway items (`mount: "doorway"`) still do not place (Grid refuses), so the door item guard is only unit tested with a fake placement through `WallEdit.apply`.
- Splitting a room is hard in practice because every part needs a way in: a new wall needs a doorway cut before it can close a region (the spec does this with a gap, a doorway, then a fill). The client (task 9) will need to show `sealed` clearly.
- A wall mount on an exterior wall that ends up in a different room than the wall's midpoint room (a new wall touching the exterior wall) is refused as `occupied` rather than re-homed. Conservative.
- Item footprints on door cells and rugs under a new wall also read `occupied` (rugs included, by design: all footprints).
- Build cost per edit is 2 to 3 HouseGeo builds (about 10 ms each at 150 x 100); no per-placement rebuilds. Not measured on a phone.
- Client still builds geometry from the static scope view (task 8 and 9 must rebuild from `snapshot.walls`); `HouseService` surfaces for new piece ids have no parts until task 6.

## Round 2

Opus review fixes, all in one commit. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes.

Must-fix
- M1 `Budget`: fixes and surprises match on the base id (text before `@`, all pieces of that base). A surface fix is done when every piece of the base is good, or, with no pieces left, only when its run (`wall_<run>_<side>`) is in `edits.removed` (new optional third argument of `Budget.fixStatus`, passed by `HouseState.snapshot`; `SnapshotLike` is unchanged because widening it broke the client call sites under luau-lsp). A surprise reveals when any piece of its base is replaced. Specs: bath repro (remove b7, remove w_bath_hall: mildew stays open until the renamed piece is replaced), fixStatus with and without the run removed, surprise through a renamed piece.
- M2 `HouseState`: `WallState` no longer has `geo`; undo and redo rebuild it with `HouseGeo.build(house, edits)`. Spec checks the undo stack holds no geo and that undo and redo still restore rooms.
- M3 `HouseGeo`: `surfaceInfo` takes the exterior wall's room from `geo.exterior` (the re-homed wall). Specs: kitchen scope after removing w_dining_kitchen and living scope after removing w_living_entry (l4 removed first) can clean `wall_ex_n_dining` and `wall_ex_s_entry`; undo restores the dining room.
- M4 `tests/scratch.luau` deleted.

Should-fix
- S1 `HouseService`: EditWall has its own limiter (burst 5, 2 per second) via an optional bucket argument of `handle`; forgotten on PlayerRemoving.
- S2 `WallEdit.sealedRooms` now floods from rooms holding an exterior door through doorway cells; a room not reached is sealed. Compared with the old geometry as before, so a house that starts with an unreachable room is not a new refusal. Spec builds a nook cut in two, joined only to each other, and refuses closing either link (`sealed`).
- S3 Removing a run or closing a doorway no longer refuses for door items: any placement whose `wall` is one of the doorway ids is removed in the same undo step (with items hosted on it), refunded as a normal remove. `Outcome.removeItems` lists them. Specs: fake placement through `WallEdit.apply`, and a state test that injects a fake door item and undoes it back.
- S4 Merged face pieces take the worst effective condition among the old pieces they overlap (ties: same room, then largest overlap). Spec splits the kitchen side of w_dining_kitchen with a new wall, replaces one half, removes the wall again and expects the worn state.
- S5 Closing a doorway cut this round drops the cut from `edits.doors` (no closed flag, no $830). Test updated.
- S6 Exterior walls keep `w.room` while that room still has a cell beside the wall, else the midpoint room. Spec: every exterior wall has a live room after a split.
- Nits: `select("#", ...)` for extra remote args, `WALL_PREFIX_LEN` constant in HouseState, `firstBlocked` now runs for every action (remove and close too).

Notes
- The earlier "closing a doorway you cut this round keeps both" decision in this report is reversed by S5.
- ext.luau passed `("keep", "clean")` to renovate, which is bad_args for any wall; the spec uses `renovate(id, "clean")`.
