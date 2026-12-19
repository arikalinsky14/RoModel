# Phase 7 deck task 3, round 2 (review fixes)

## Must-fix
1. WallEdits: `HouseService.attach` now sets the Room attribute `WallEdits` to `EditsCodec.encode(CellMap.noEdits())` (and `DeckRenovated` false) when the session is created. `ShowcaseTour.pathOf` therefore sees the attribute for unedited houses and builds their path ahead.
2. Deck after floor-only renovation: `HouseService.syncSurfaces` sets Room attribute `DeckRenovated` when `floor_deck` has any reno (cleaned, paint, finish or replaced). `ShowcaseTour` reads it and passes it as a new fifth argument to `TourShot.walkRooms` (`deckRenovated`). The before walk passes false. Specs added in TourShot.spec.
3. Sliding door: chose the client-side hide (simplest and robust: the server build and the saved house stay unchanged). `TourPath.Path` has a new `gates` list (the outdoor doorways the walk passes). `DoorSwing.apply` takes the opaque `Trim_*_Door` slab at each gate out of the Room (parent nil, this client only) and `DoorSwing.restore` puts it back. Spec: gates listed for a deck walk, none without.
4. Engine tests: `tests/engine/HouseBuilder.engine.luau` tests outdoor rooms on a rect inset 0.4 m and allows exterior wall parts (`Wall_ex_*`), `Roof` parts and `Deck*` lot parts there. Indoor rooms stay strict. Result: `ENGINE TESTS: 140 passed, 0 failed (place version 34)`.

## Should-fix
5. `TourPath.makeGrid` extends the grid height over deck rows only when `gates` is non-empty.
6. Rail now has 3 columns (`StoreModel.RAIL_COLUMNS`), so 9 tabs take 3 rows and fit the dock (desktop 116 of 158 px). GridView uses the constant, the comment is fixed, StoreModel spec updated. Phones get a rail 32 px wider.
7. `LightController`: flame and ring parts of an outdoor light item have `CastShadow` false.
8. `ResultsModel.missedLabel` gives "Missed: Hardwood" (spec added); ResultsScreen uses it.
9. Remotes doc lists `clear`; TourPath spec test renamed to "a lone deck is a route of its own".

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes.
