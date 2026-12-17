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
