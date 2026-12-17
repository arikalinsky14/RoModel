# Phase 4 task 4: Living and bath zones

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (all specs, 50-seed bot runs on every zone).

## What changed

Zones (shared)
- `src/shared/zones/ZoneKit.luau`: builders for damage rows, start surfaces, wall-flush start items (`onWall`, cell derived from metres via Grid.center) and free items.
- `LivingZone.luau` (living 5.7 x 4.5 + entry 2.4 x 4.5, 1.2 m cased opening as two interior wall segments, reference and budget 8000) and `BathZone.luau` (bath 3.0 x 2.4 + hall 1.2 x 2.4, 0.75 m gap, 6500). Rooms carry categories (living, decor for entry, bath, bath). Era colours from the doc. Registered in `Zones`.
- Living fixes: sofa cushion (s1 part 2, broken; replace only), cracked wall L_S, stained carpet, cracked entry floor. Bath fixes: tap (vanity part 6, broken; replace only), mildew on B_N, cracked bath tile.
- `ZoneCheck.luau`: pure validator (two rooms side by side along x, shared depth, walls axis aligned and ending at the edge or the interior wall, start items pass Grid.check, fixes target real things). `Main.server` runs it for every registered zone at start and errors if any fails.
- Surprises in `ZoneSurprises.luau`: living `hardwood` target `floor_living` cost -600 (a saving, a negative cost; Budget just sums it, RevealEffect plays only on walls named `Full`; floor surprises play nothing, see Round 2), bath `subfloor` target `floor_bath` cost 900.
- Report labels added for the new fix ids (sofa, crack, carpet, entry, tap, mildew, tile).

Kitchen (TestZone)
- s1 to s5 and the four fixes untouched (about 80 spec references to s3). Added s6 sink base oak (K_S, door damaged sag, reface-able), s7 almond range and s8 almond fridge on K_W, s9 trestle table, s10 to s13 spindle chairs (s11 leg loose), s14 brass floor lamp on D_N.
- Sink base fix path: `Recipe.hasFronts` and `applyFront` now map the 90 door pair (`door_*_pair_90`) through a new `pair90` field on each `Palette` front. This was the smaller change (about 12 lines, one field) and makes every sink base and vanity refaceable. `Recipe.spec` updated (sink bases now take fronts).

Task 3 review fixes
- RoundService: `pcall(PlotService.setZone)`; on failure it warns, keeps the previous zone and redraws the brief for it so budget and zone agree.
- PlotService.setZone builds all fresh rooms first (pcall, destroys the fresh ones on failure), then swaps, sets `currentZone` last.
- BotService.beginRenovate takes the round budget; `BotPlanner.plan` takes an optional `roundBudget` (falls back to zone budget).
- Main.client registers `ZoneClient.onChanged` before `RoundClient.start`; the 5 s timeout in renovate skips the DollhouseCamera pose reset.
- HouseService.beginRound checks the zone is available.

SLOT_SPACING: 400 studs (112 m). Widest zone is the kitchen, 9.75 m + 2 x 4.5 m ground margins = 63 studs wide. Spec added for every zone.

## Specs
`tests/shared/ZoneContent.spec.luau` (per zone: ZoneCheck, catalog ids, floor items, overlap and bounds, surfaces cover every wall and floor, fixes name damaged parts or surfaces and all become done, bots 50 seeds, fits the slot), surprise reveals, sink reface. Updated: TestZone, Zones, RoundBrief (real draw reaches all three), Recipe, HouseState counts.

## Left out and why (needs your call or task 5)
- Windows and the front door slab: RoomBuilder supports openings only as split wall segments (the doorways); no window openings exist. Needs a RoomBuilder feature.
- Wall mounts (kitchen wall cabinets, print, light bar, mirror, towel bar): Grid treats wall items as floor items until task 5. The bath's towel bar fix is replaced by the cracked tile as the third required fix; swap in when mounts land.
- Dishwasher: no free run on the kitchen walls once the north run is full; not a start item.
- Entry bench and hall rug: no catalog item for them.
- Sink base fix: the doc moves the "sagging door" fix to the sink base. Not done, to avoid rewriting about 80 spec references; the sink door has a non-required sag and reface now works on it.
- Flaw "torn" and "mildew" do not exist; used crack and water.
- Dining/kitchen sink on K_S, not K_N as the doc says (north run is full and specs place on it).
- Untested in Studio (no Studio here): the new zones' look, wall flush of the range and fridge, plot rebuild between all three zones.

## Round 2
- PlotService.setZone: `floorOf` now runs for each fresh model inside the build pcall and the floor part is carried into the swap, so nothing in the swap can throw partway.
- Report correction: RevealEffect only plays on walls named `Full`, so the floor surprises (living hardwood, bath subfloor) play no effect. No floor effect built now; a later task.
- ZoneContent spec: the bot test now asserts every run spends more than 0 and every run completes at least one fix (true for all 50 seeds per zone). The living surprise test asserts the exact `Budget.surfaceCost(living, floor) - 600`.
- Grid exports `WallGeo` (rooms, walls, interiorThickness); `Grid.center`, `wallFace`, `roomAt` and the internal wall helpers take it, so ZoneKit.onWall drops the `:: any` cast. Touched Grid.luau outside the listed files.
- ZoneCheck compares wall ends to the zone edges with EPS.
- Checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes.
