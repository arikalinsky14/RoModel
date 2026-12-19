# Phase 5 task 1: Contracts

Changed
- `src/shared/Types.luau`: added Cell, CellKind, RunDef, RoomSeed, ScopeId, ScopeDef, LotDef, HouseDef, WallEdits, CellRect, RoomInfo. Reason gains out_of_scope, occupied, sealed. Placement gains `face: ("a" | "b")?`. Snapshot gains `walls: WallEdits?`.
- `src/shared/Units.luau`: KEY_STRIDE (4096), cellCentre, cellCorner, cellAt, cellKey, keyCell, neighbours.
- `src/shared/Remotes.luau`: EditWall RemoteFunction (type, list, doc comment).
- `src/server/house/HouseService.luau`: EditWall stub returns `{ ok = false, reason = "bad_args" }` for everything.
- `tests/shared/Units.spec.luau`: specs for the cell helpers.

Choices (simplest reading)
- Snapshot.walls is optional so existing snapshot constructors (client, BotVoter) still compile; nil means no edits. Task 4 may make it required.
- LotDef is `{ width, depth, frontYard }` in metres.
- Cell key is `z * 4096 + x`, x in 0..4095, z >= 0 integers; cellKey asserts otherwise.
- cellCentre/cellCorner/cellAt return two numbers (x, z) rather than tables; neighbours returns 4 cells in order -x, +x, -z, +z, not bounds checked.
- Cells are floor-corner indexed: cell (0,0) spans 0..GRID in local metres.

Check: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes.

## Round 2

Changes (Opus review plus plan amendment 1a0625f):
- Types: exported `DoorDef`; `HouseDef.doors: { DoorDef }`; `WallEdits.doors` is `{ DoorDef }`. Comments on `at` (cell offset from the run's `a` end to the door's first cell), `width` (cells, 6 = 0.9 metres for player cuts) and run endpoints (a <= b, server normalises). Same note on the EditWall entry in Remotes.
- `Mount` adds "doorway"; `Category` adds "door".
- Comments: Placement.cellX/cellZ are grid points (Units.cellCorner of the area cell), footprints cover area cells; `Placement.wall` is the DoorDef id for doors; StartSurface id formats `floor_<seedId>` and `floor_strip_<runId>`; RoomInfo.cells holds Units.cellKey values; "metres" used.
- EditWall stub now goes through `handle` (rate limiter first, then bad_args).

Exhaustiveness audit:
- Grid.check: a "doorway" mount is refused with `bad_args` (no door item exists yet). Overlap loop needs no change (doorway meets nothing); blockingOpenings ignores non-floor/wall mounts.
- PlaceMath host search: Luau's refinement of `info.mount` broke with the wider union, so it reads the mount through a local `Types.Mount?`. Behaviour unchanged.
- Category "door": CatalogTabs.ORDER omits it, so no tab appears; RoomFit.fits treats it like a room category (a door item would not fit any room), to be decided when door items arrive. Budget and BotPlanner have no category tables and are unaffected.

Checks: SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh passes.
