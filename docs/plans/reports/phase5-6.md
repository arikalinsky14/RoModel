# Phase 5 task 6: HouseBuilder

## What changed
- `src/server/plots/HouseBuilder.luau` replaces RoomBuilder (deleted, with its engine spec).
  `build(model, house, edits, surfaces?, origin?)` and `update(model, oldEdits, newEdits, surfaces?)`
  (returns the set of surface ids whose parts were recreated), plus `editsKey`, `partCount`,
  `roofSurfaceY`.
- Floors: one Part per greedy rectangle per floor piece, `Floor_<pieceId>_<i>` under a `Floors`
  folder, top at the origin (0.05 thick), `SurfaceId` = piece id. Doorway thresholds are one Part
  per door (`Threshold_<doorId>`) carrying `RoomGraph.thresholdPiece` as SurfaceId, so they repaint
  with the larger neighbour. Parts are painted at creation from the start look (Look.surface plus
  SurfacePainter, so the strip crack flaw shows); HouseService repaints with reno as before.
- Interior runs: `Wall_<runId>` model per run (Full, Full_n, Stub, Stub_n, Trim, attributes
  NormalX/Z, MidX/Z, Interior = true, RoomId, as Cutaway reads). Each face piece span is its own
  half cell thick slab (so each face has its own colour and `SurfaceId` `wall_<run>_<side>[@room]`),
  split around doorway cells; lintels over doorways (2.0 m to 2.4 m); casing (two jambs and a
  head bar) lives inside the door cells only, in `Trim`. A crossing cell is owned by the first run.
  Each slab carries its own `NormalX/NormalZ` (the face's, world space); HouseService.collectSurfaces
  now prefers the part's own normal.
- Removed load bearing runs: `Beam_<runId>` (oak beam at ceiling height, white end posts, a column
  when longer than 28 cells), parts tagged attribute `Structure`.
- Exterior walls: phase 4 splitting reused (endExtension reworked for segments that abut), reach
  down to the foundation top. Garage: closed shell (side walls, front wall with panel, floor);
  `GarageRoof` is inside the Roof model. Deck boards, rail and posts. Lot: lawn, driveway, path to the
  front door, sidewalk, street, fence (3 sides plus rails). Foundation slab under the house is the
  plot's replication focus.
- Roof: model `Roof` with attribute `Roof = true` and CollectionService tag `Roof`; hip roof from
  10 plates: two slope rectangles, four corner triangles,
  four hip triangles, as thin Parts and WedgeParts. `HouseBuilder.roofSurfaceY` gives the expected
  surface height; the engine spec raycasts it.
- Incremental update: signatures per floor piece, threshold, run and beam. Only changed ones are
  destroyed and rebuilt; untouched models keep identity (the engine spec checks this).
- PlotService builds the whole house and lot per plot (no Ground part; setZone no longer rebuilds
  the shell, it only sets the ZoneId tag and the player attribute; HouseService.beginRound resets the
  edits and the builder restores the start house). HouseService.publish calls `syncShell`, which calls
  `HouseBuilder.update` when `snapshot.walls` changed and keeps surface entries for untouched ids.
- `SLOT_SPACING` 520 (RoundTuning, its spec, and the ZoneContent "fits its slot" spec now measures
  the lot width).
- `tests/engine/HouseBuilder.engine.luau` (replaces RoomBuilder.engine): level floors, no part
  inside any room cell (except floors, foundation, Structure and Flaw marks), a model for every run
  and exterior wall, roof tagged, roof raycast heights, then update with the dining to kitchen run
  removed and a short living room wall with a doorway, beam and posts, strip floor, untouched parts
  keep identity, round trip restores the part count, part budget.

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS PASSED
(stylua, selene, analyze, rojo build, Lune specs, engine place build, engine specs analyze).
Engine specs were NOT run (task 13).

Part count (measured by running HouseBuilder under Lune with stub Roblox globals, empty house and lot):
430 BaseParts (floors 26, walls incl. exterior and trim 366, roof 11, lot 26, foundation 1), under
the 600 target. The same stubbed run found 0 axis aligned parts inside any room cell (279 parts
tested; rotated exterior wall and roof parts not tested there).

## Unverified or open
- WedgePart orientation for the roof triangles is assumed (right angle at the bottom back of the
  profile). The engine spec raycasts seven roof points and compares to the hip math; if task 13
  fails on roof height, flip the triangle helper `roofTri`.
- Part naming deviates from the brief's example: the Cutaway contract needs `Full`/`Stub` inside
  `Wall_<runId>`, so run parts are named Full, Full_n, Stub, Stub_n inside that model. RevealEffect
  only matches the part literally named `Full` for a SurfaceId; a face slab that is not the biggest
  is `Full_n`, so task 8 must relax that lookup (same for selection by name).
- Beams, posts and the column sit in cells that are floor in the cell map; placement does not know
  about them yet (items can be placed through the column). Needs a rule in a later task.
- Cutaway still uses one model per run with the side a normal and the focus room flip; per face
  cutting is task 8.
- After an edit, HouseService repaints every surface it recreated (reno nil), others keep state.
- Ledger row 6 and the "NO Studio runs until task 6" note are not edited here (outside the brief list).

## Round 2

Must-fix: `buildBeam` now takes the cell map and builds the beam only over stretches of cells that
are neither wall nor door (one `Beam`, `Beam_2` ... per stretch). Posts and the column come from the
new `HouseGeo.supports(src, edits, map)` and are skipped on wall or door cells. The beam signature
holds the free-cell mask and the support list, so a wall added or moved over the strip rebuilds the
beam.

Should-fix:
1. Roof `yE` is now `wallHeight - ROOF_RISE * OVERHANG + ROOF_THICK * sqrt(1 + ROOF_RISE^2)`: the
   underside meets the wall top at the outer wall face, no slot round the house. Garage roof starts
   at `wallHeight`.
2. Engine roof samples add, for all 8 roof triangles, points at (1/3, 1/3) and (2/3, 2/3) of the
   legs (centroid, and a point a mirrored wedge would cover); none on a hip line.
3. Engine spec compares `update()` with a fresh `build()` of the same edits (sorted path, CFrame, size,
   SurfaceId, colour, 2 decimals) and has a new case for a wall added over the strip.
4. `HouseBuilder.update(model, oldEdits, newEdits, surfaces, graph?)`; `HouseState.geometry()` exposes the
   state's geo (named `geometry` because `geo` is a field of the state) and `HouseService.syncShell`
   passes `geo.graph`, so the room graph is built once per edit.
5. `HouseGeo.clearances` adds one keep-clear cell per post or column (`support/<run>/<x>,<z>`), so
   server placement refuses them; Lune spec in `tests/shared/HouseGeo.spec.luau` (posts block, mid
   span free, wall over a post frees it, column on a long run).

Nits: `_oldEdits` kept and documented; `editsSig` state field removed; `buildRun` doc and return
type fixed; bordering room ids are in the run signature; `thresholdPiece` stores nil not "";
fence boards start at `LAWN_TOP`; garage east edge (wall and roof) aligns to `w + t` when it meets
the house east face; stale comment in `HouseService.beginRound` fixed; `roofTri` comment says verified.

Also touched outside the first brief: `src/shared/house/HouseGeo.luau`, `HouseState.luau`,
`src/server/house/HouseService.luau`, `tests/shared/HouseGeo.spec.luau`.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS PASSED.
Engine specs still not run (task 13). The driveway still ends at `garage.x + garage.w` (the garage
east edge now sits `t` further out); not changed.
