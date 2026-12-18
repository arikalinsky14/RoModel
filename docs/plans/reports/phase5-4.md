# Phase 5 task 4: HouseState on the house

## 4a: house geometry and scope views

Status: items 1 to 6 done, checks green. Item 5 is a mix: the specs that read house content are
ported; the pure geometry and state machine specs (Grid, PlaceMath, CameraMath, CutawayMath,
HouseState, HouseStateMounts) keep a small hand written two room zone as a fixture
(`tests/fixtures/TestZone.luau`, `ZoneKit.luau`) instead of being re-derived. See "Spec porting".

### What changed

HouseGeo v2 (`src/shared/house/HouseGeo.luau`)
- `HouseGeo.build(house, edits?)` honours WallEdits (removed runs, added runs, cut and closed doors).
- Rooms stay RoomRect lists (greedy rects, several rects with one id for merged or L shaped rooms).
- Virtual wall ids are `<runId>/<face>/<roomId>/<startCell>` (startCell = first cell of the stretch
  along the run), deterministic for (house, edits), never persisted. Virtual walls carry new
  optional `Wall.run` and `Wall.face`; placements keep `wall = <runId>` plus `face`.
- No hardcoded zoneId, stubHeight, wallThickness: from the house. New HouseDef fields
  `wallThickness`, `interiorThickness`, `defaultScope` (the zoneId a geometry only view reports);
  `House1994Shell` supplies them, `stubHeight` was already a HouseDef field.
- Keep-clear: every doorway cell group gets a 0.8 m strip on both sides (`ZoneDef.clearances`,
  ids `clear/<doorId>/<a|b>`), enforced by `Grid.blockingOpenings` for floor items like an exterior
  door. A closed door or removed run drops its strips.

Grid and PlaceMath
- `Grid.inBounds` now accepts a footprint spanning several rects of one room: single rect fast
  path first; otherwise corners must lie in rects of one room and a lattice of interior sample
  points (quarter cell, half step offset, at most 64 per axis) must too, so a U shaped room does
  not accept a footprint across its hole. Its parameter type is now `WallGeo`.
- `Grid.wallFor(zone, p)` and `Grid.localise(zone, p)`: a placement naming `wall = <runId>` plus
  `face` resolves to the virtual wall holding its along cell. `resolveWall`, `Grid.center` and
  `blockingOpenings` use it, so run and face placements work natively in `Grid.check`.
- Wall lookups are indexed per walls array (weak cache) because the house has 68 virtual walls.
- PlaceMath needed no change: it picks the nearest RoomRect and clamps free drags inside that one
  rect (conservative on a merged room, never wrong); wall candidates go through `Grid.wallFace`
  by room id, which already works for several rects of one room.

RoomGraph
- `RoomGraph.facePieces(face)` and `allFacePieces(graph)`: decision 7a pieces, `wall_<run>_<side>`
  for one room, `wall_<run>_<side>@<room>` per room for a split face.
- `RoomGraph.thresholdPiece(graph, doorId)`: the floor piece a doorway threshold copies (larger
  neighbouring room; tie goes to the smaller room id). The helper for builders.

House1994 (decision 7a)
- Split faces (all five of the ledger): `wall_w_wing_b_b` (living, dining), `wall_w_baths_bed3_a`
  (bath, hall), `wall_w_bed2_baths_b` (bath, hall), `wall_w_hall_south_a` (laundry, closet_main,
  ensuite), `wall_w_entry_laundry_b` (laundry, hall_main). Finishes per room: dining
  `#CDBF9A`, bath and ensuite rose, the rest beige; the tub surround wear (`damaged`, `water`,
  mauve) is on `wall_w_baths_bed3_a@bath` only, and the `mildew` fix targets it.
- `floor_door_*` start surfaces dropped (78 surfaces became 78 - 13 thresholds + 6 extra pieces = 71).
- HouseCheck coverage iterates floor pieces and face pieces; unknown or wrong kind surface ids are
  still reported; scope surface checks use the piece's room.
- Start items that hit the new doorway strips were moved (all in House1994 data, none in a
  phase 4 scope fix): `l1` sofa and `l7` print 6.1 to 6.45 (west of the dining doorway, east of the
  hall doorway strip); `l6` plant 11.7 to 10.95; `b4` linen closet from the hall east wall to
  `ex_w_bath` at z 4.85 (the four hall doorways' strips cover every hall wall); `hm_1` side table
  (17.4, 3.9) to (17.85, 3.6). Fix ids and targets are unchanged.

Scope views (`Zones`, new `Scope`)
- `Zones.get/available/isZoneId` serve ZoneDefs built from House1994: `zoneId` = scope id, `id` =
  `house1994_<scope>`, rooms = all 13 rooms, walls = 16 exterior + 68 virtual, startItems and
  startSurfaces = the whole house's (same frozen tables), fixes/reference/icon from the scope,
  size = house bounds. `Zones.house` exposes the HouseDef.
- New ZoneDef optionals: `scopeRooms` (room ids by decision 5a origins; kitchen = dining+kitchen,
  living = entry+living, bath = bath+hall), `surfaceInfo` (`{ room, area }` per start surface, for
  Budget and scope checks), `clearances`.
- `Budget.surfaceArea` reads `surfaceInfo` first. Areas: floor pieces by cells; wall pieces by
  wall cells (doorway cells excluded) times wall height; exterior walls by length times height.
- `src/shared/zones/Scope.luau` (pure): `hasRoom`, `rooms`, `hasSurface`, `itemRoom`, `hasItem`.
  Bots use it: purchases, start item and surface work, the top up pass, and surface decor hosts
  stay inside the scope (no `out_of_scope` refusals yet, as briefed).
- `HouseState.new` stores start wall mounts under their virtual wall id (`face` cleared), because
  until 4b the remotes carry no face and the client only knows virtual ids (what PlaceMath
  returns). `copy` now keeps `face`, `copyWalls` keeps `run` and `face`, and the new ZoneDef
  fields are carried.
- `src/server/Main.server.luau`: the start check is now `HouseCheck.problems(Zones.house)` (it
  called the deleted ZoneCheck). Outside the brief's list, needed.

ZoneSurprises (3b map, with @bath pieces)
- kitchen: `wall_w_east_b_a`, `wall_w_entry_kitchen_b`, `wall_ex_n_kitchen`, `floor_kitchen`.
- living: `floor_living`, `floor_entry`, `wall_ex_s_living`, `wall_w_wing_a_b`.
- bath: `floor_bath`, `wall_w_baths_bed3_a@bath`, `wall_w_bed2_baths_b@bath`.
- Because the rooms and walls are smaller, three good refunds exceeded the cheapest replace of
  their target (the existing spec invariant), so the minimums moved: living hardwood -700 to -650,
  living trim -250 to -200, bath tile -200 to -150. Maximums unchanged.

ArgCheck: `MAX_WALL` 32 to 48 (a virtual id such as `w_closet_ensuite/b/closet_main/106` is 34).

Deleted: `src/shared/zones/{TestZone,LivingZone,BathZone,ZoneKit,ZoneCheck}.luau` and
`tests/shared/TestZone.spec.luau`. TestZone and ZoneKit live on as fixtures (below).

### Spec porting

Ported to the house views (ids `s<n>` to `k<n>`, `wall_K_W` to `wall_w_east_b_a`, `wall_K_N` to
`wall_ex_n_kitchen`, `wall_K_S` to `wall_w_entry_kitchen_b`, `wall_D_S` to `wall_w_ridge_dl_b`):
BotPlanner, BotVoter, Budget, InfoRows, LadderModel, TodoModel, BotContent, ZoneSurprises,
RoundBrief (needed nothing), ZoneContent, Zones, Openings.

Kept on the fixture `tests/fixtures/TestZone.luau` (the old two room zone, content included, plus
`ZoneKit.luau`): Grid, PlaceMath, CameraMath, CutawayMath, HouseState, HouseStateMounts. These pin
plain coordinates of a 5.4 x 4.2 room and exercise the state machine, so re-deriving every number
from the 18 m house would change what they read without testing more. Only the require path
changed. HouseState itself is exercised on a house view in the new HouseView spec. If you want
these ported too, it is the remaining spec work (about 2,000 lines of assertions).

Changed assertions (everything not listed is untouched):
- ArgCheck: wall id limit 32 characters to 48 (test now uses 49).
- Budget: `wall_ex_n_kitchen` paint cost 39 to 40 (the kitchen north wall is 5.55 m, was 5.4).
  `floor_dining` costs (198, 1058) and `wall_w_east_b_a` costs (76, 302) still hold (same area).
- BotVoter: the bought cabinet moved from cell (21, 26) on `K_N` to (63, 55) on `ex_n_kitchen`.
- LadderModel: item prefix check `"s"` to `"k"`; the `surfaces[3]` index (was the K_W wall) is a
  lookup by id.
- BotContent: the "every category of the zone is used" test reads the scope's rooms
  (`Scope.rooms`), not all 13.
- ZoneContent: ZoneCheck to HouseCheck; `zone.budget == reference` dropped (views carry no
  budget, HouseService passes it); wall and floor coverage checks `surfaceInfo` both ways; the
  mount counts use the new wall ids (`ex_n_kitchen`, `w_ridge_dl`, `w_bed2_baths`, `w_bath_hall`);
  new test that each view has every room and the whole house's items and surfaces.
- Openings: opening count per zone 2, 3, 1 to 14 (all exterior openings of the house); the front
  door now `ex_s_entry`, x 10.65 to 11.55; the ZoneCheck rule tests were removed, the same rules
  are covered through HouseCheck in House1994.spec ("exterior openings").
- Zones: identity with TestZone and ids `living1`, `bath1` replaced by the view checks.
- House1994: `wall_w_baths_bed3_a.flaw` to `wall_w_baths_bed3_a@bath`; "no surface for floor
  patch" to "floor piece".
- ZoneSurprises: no assertion changed, the data minimums above did.

New specs: `HouseGeo.spec` (8: house derived fields, virtual ids, edits, keep clear strips,
inBounds on L and U rooms, run+face resolution, face pieces), `HouseView.spec` (6: virtual wall
storage, placing on an interior wall by virtual id with undo, doorway strip refuses a floor item,
budget areas, Scope helpers, bots stay in scope on all three views for 12 seeds), House1994.spec
(+3: split face surfaces and finishes, no `floor_door_*` and `thresholdPiece`, clearance depth).

### Checks

`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS
PASSED (stylua, selene, luau-lsp, rojo, 619 unit tests, engine place build, engine specs analyze).
`tests/engine/RoomBuilder.engine.luau` analyzes (it still loops `Zones.available()`).

### Concerns and what 4b must handle

- RoomBuilder and PlotService still build the old two room shell from `zone.rooms`; with the
  whole house view `RoomBuilder` asserts `#zone.rooms == 2` and will error at runtime in Studio.
  The RoomBuilder engine spec only analyzes in 4a. Task 6 (HouseBuilder) replaces both; until then
  the game does not run on this branch.
- Client geometry readers (DollhouseCamera, Cutaway, RoomMarks, CameraMath) now see all 13 rooms
  and a 18.3 x 8.55 m size. Not changed here; tasks 7 and 8.
- Virtual wall ids are still what the client sends and what HouseState stores for player wall
  mounts and for start items (decision: never sent as a placement's wall). 4b should switch the
  remotes to `wall = <runId>` plus `face` and drop `HouseState.new`'s localisation; Grid already
  resolves both forms. CounterJoin keys on `p.wall`, so after that switch counters on the two
  faces of one run stay separate through the rot in the key.
- `Grid.wallFace`'s `interior` branch is dead for the house (virtual walls are per face); only the
  fixture uses it.
- The sample lattice in `Grid.inBounds` misses overlaps smaller than a quarter cell on rotated
  footprints (not used by the house: start items and the rounds use axis aligned rots).
- `floor_door_*` patches still exist in `RoomGraph.patches` (builders need their cells);
  they are just not player surfaces.
- `Types.ZoneDef.zoneId` stays a closed `ZoneId`; `HouseDef.defaultScope` supplies it for a
  geometry only view.
- The ledger file `docs/plans/phase5.ledger.md` had an uncommitted edit before I started; left
  alone and not committed.
