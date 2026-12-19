# Phase 5 task 2: CellMap and RoomGraph

## Files
- src/shared/house/CellMap.luau (new)
- src/shared/house/RoomGraph.luau (new)
- tests/shared/RoomGraph.spec.luau (new, 12 tests, includes 50 seeded random edit sequences)
- docs/plans/reports/phase5-2.md

## API
- `CellMap.build(layout, edits) -> Map`. `layout` is any table with `cells, runs, doors, seeds` (a HouseDef fits). Flat storage, index = z*w+x+1, kinds `CellMap.FLOOR/WALL/DOOR` (1/2/3). `CellMap.kindAt(map,x,z)` returns "floor"/"wall"/"door"/nil (outside grid). `map.runs` are the existing normalised runs (start then added). `CellMap.noEdits()`.
- `RoomGraph.build(layout, edits) -> Graph` with `rooms: {RoomInfo}` (cells are Units.cellKey numbers, sorted row-major; rects greedy), `roomOf[key]`, `patches: {{id, cells, rects}}`, `patchOf[key]`, `faces["wall_<run>_<a|b>"] = {id, run, side, room, rooms, spans}` (spans are `{from,to,room}` offsets along the run from its a end, only where a floor room borders), plus `roomsBorderingRun(graph, runId)` (sorted ids), `roomAt(graph,x,z)`, `patchAt(graph,x,z)`.

## Rules implemented
- Everything starts floor. Cells of existing runs (start not removed, added not removed) are wall. `edits.removed` applies to start and added ids.
- Doors (start doors, then edits.doors) cut their run to `door`, skipped when closed or when the run is gone. A door cell covered by a second run stays wall (the other wall wins).
- Room ids: first seed (data order) whose cell lies in the component, else `room_<min cell key>`. Flood fill is iterative with inline offsets, no per-cell allocation.
- Patches: start components give `floor_<seedId>` (`floor_room_<n>` for a seedless start component), cells of a removed START run (door cells included) give `floor_strip_<runId>` (first removed run in data order wins on shared cells), open door cells give `floor_door_<doorId>` (decision for the clarification: threshold patch per door; if the run is removed the door vanishes and its cells become the strip). Cells of a removed added run fall back to their start patch. Patches cover floor plus door cells; rooms cover floor only.

## Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS PASSED. Specs cover: merge keeps `kitchen`, split gives `room_16`, door cells join nothing, strip patches, exact rect cover per room and patch, closing a door (start and cut), faces and bordering rooms, 50 random edit sequences (every floor cell in one room, exact cover, face rooms match neighbours), and a 150 x 100 grid with 121 rooms.

## Concerns
- Fallback patch id `floor_unknown` exists for a floor cell that was not floor at start and is on no removed start run (should not happen with valid data).
- Wall edits are not validated here (that is task 5's WallEdit); overlapping runs are tolerated.
- Cell keys need x < 4096 (Units.cellKey asserts).

## Round 2
Decision 5a and review fixes.
- `RoomInfo.origins` (sorted seed ids of start rooms; in Types.luau). Origins are per patch: start patch = its start room's first seed (a seedless start room has none), strip and door patches = start rooms on both sides of their run, added-then-removed cells keep their start patch. Room origins are the union over the patches its cells belong to. `PatchInfo.origins` is exposed too.
- `RoomGraph.inScope(room, scopeSeeds)`: false for empty origins, else every origin must be in scope.
- `Graph.floorPieces[roomId]: { Types.FloorPiece }` (`{ patch, id, rects }`); id is the patch id when the patch lies in one room, else `<patchId>@<roomId>`. New type `Types.FloorPiece`.
- FaceInfo: `room` removed, `side` is `"a" | "b"`. Face span comment notes doorway cells are included (task 4 subtracts openings).
- Patch labelling now maps start label, strip run and door id to a patch index once; labels are numbers, strings are built only when a patch is created.
- CellMap.normalise asserts a <= b for start runs.
- Specs: invariants check no `floor_unknown`, seeded room id equals first seed, floor pieces cover room cells exactly; new specs for origins (split, merge, strip room), split patch pieces, door across crossing run, grid-edge runs, T junction, wall over seed cell; big grid now has doors and seeds with a 50 ms bound.
- check.sh (cloud selene config, SKIP_ART=1): ALL CHECKS PASSED.

## Round 3
- Fixed fail-open scope: a start patch's origin is now the start room id (`sIds`: first seed id, or `room_<n>` for a seedless start room), so `inScope` is false for a room containing a seedless area. `sideOrigins` (strip patches) uses the same ids.
- Door patch origins are filled in a second pass from the final origins of the non-door patches on both sides of the run (a door next to a strip gets the strip's origins).
- New specs: seedless start room merged with the kitchen is out of scope; a door in an added wall next to a strip has origins dining and kitchen.
- check.sh (cloud selene config, SKIP_ART=1): ALL CHECKS PASSED.
