# Phase 2 task 5: Zone geometry (pure)

Status: done. check.sh: ALL CHECKS PASSED (105+ unit tests).

## Changed
- `src/shared/zones/TestZone.luau` (moved from `rooms/TestRoom.luau`): zone `test2`, kitchen and dining rooms, 8 walls, frozen.
- `src/shared/Types.luau`: removed `RoomDef`; `Wall.room` is required.
- `Grid.luau`: added `roomAt(zone, p)`; `inBounds(corners, zone)` true only when all corners lie in one room (1e-4); `check` takes `ZoneDef`.
- `PlacementState.luau`: takes `ZoneDef`, deep-copies `rooms` on construction.
- `CameraMath.luau`: `ZoneDef`; added `fitRoom(s, rect)` (shares the fit-distance formula with `default`).
- `CutawayMath.luau`: `WallInfo.interior`; `cutSet(walls, eyeX, eyeZ, focusX, focusZ)`. Interior walls cut when sign of (p - mid) dot normal is strictly opposite for eye and focus; non-finite focus cuts no interior wall.
- Specs: `TestZone.spec.luau` (renamed), Grid, PlacementState, CameraMath, CutawayMath updated and extended. The CutawayMath spec keeps a local single-room ZoneDef for the four phase 1 quarter-view cases.

## Caller lines touched (minimum edits)
- `src/client/Main.client.luau:12` require path to `Shared.zones.TestZone`.
- `src/server/plots/PlotService.luau:9` and `src/server/placement/PlacementService.luau:15` require path to `Shared.zones.TestZone` (local still named `TestRoom`).
- Type rename `Types.RoomDef` to `Types.ZoneDef`: `RoomBuilder.luau:29`, `DollhouseCamera.luau:25`, `PlacementController.luau:33`.
- `src/client/camera/Cutaway.luau:114`: `cutSet(infos, eye.X, eye.Z, 0 / 0, 0 / 0)` (NaN focus; no interior walls exist until task 6 wires the real focus).

## Concerns
- Behavior now: the game renders only the kitchen-sized walls of the old room geometry via RoomBuilder against the new zone data (RoomBuilder is not zone-aware until task 6), so the in-Studio view is not meaningful until task 6.
- Interior wall `WallInfo` uses wall midpoint and normal as the line; for KD_2 and KD_1 the line is x = 5.4 for both, as intended.
