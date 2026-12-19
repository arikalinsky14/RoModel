# Phase 7 task 3: client, building and tour on the deck

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes (all checks and unit tests). Nothing was run in Studio or Open Cloud; the visual items below are by code reading only.

## Build and view

- `HouseBuilder` builds `floor_deck` like any floor piece (top at y 0, so items no longer float; the old lot "Deck" box at -0.02 is gone). The outdoor rect starting on the grid line begins past the exterior wall thickness. No ceiling piece is built for outdoor floor pieces. The rail and posts stay as they were, drawn inside the deck rect; posts now start at y 0.
- `Units.DECK_RAIL = 0.08` (rail and post thickness). `Grid.deckRect` became public `Grid.placeRect(rect, zone)`: it insets the three rail sides by DECK_RAIL and the house side by the wall thickness. The house side test is now `math.abs(r.min.z - gridDepth) <= EPS`. Specs: side table at x 84 and fire pit at x 83 are refused, 83 and 82 fit; north and west edges likewise.
- No wall tool reaches the deck: `WallEdit` already ignores outdoor rooms and `WallToolController` rejects cells past the grid. RoomMarks: the scope outline (checked with `CellOutline` on the kitchen scope) is one loop round dining, kitchen and deck. Eye mode works on the deck by data: `CameraMath.eyeBounds` uses the room rect, nothing else, and there is no ceiling to hide.
- Fire pit light: `LightController` keeps the item-top position (the flame is the top piece, so the light sits at flame height) and now sets `Shadows = true` for outdoor items only, so the dining wall stops it. It stays one of the 8 capped lights. Unverified in Studio: needs a look that the light does not show through the dining wall (ShadowMap or Future lighting tech required; if the place uses Compatibility lighting the shadows flag does nothing).

## Tour

- `TourPath`: the grid now covers the outdoor rooms below the cell map. The first deck row (the wall line) is passable only across a doorway, which is built from the exterior doors that open onto an outdoor room (`outdoorDoors`, id `<wallId>#<n>`, e.g. `ex_n_dining#2`). Those doorways are used only when the deck is in the room list. The skip of outdoor rooms is gone. Deterministic; existing specs untouched (their `scopeOf` still drops the deck).
- `TourShot.walkRooms(rooms, scope, obstacles, gridDepth)`: the deck is walked only when an item footprint lies past the grid line (decision 9, "only when the deck was changed"). `ShowcaseTour` uses it. A floor-only change to the deck (restain or new boards, no item) does not add it, because the client has no cheap read of the floor look there; say if you want that too.
- Specs: kitchen walk with the deck over 12 seeds (visits the deck, crosses the wall line only in the door span, every sample in a room or doorway, no skips), determinism, a lone deck route, `walkRooms`.

## Placement UI

- `CatalogTabs.ORDER` has `deck` ("Patio", new `Icons.deck`), shown only when `CatalogTabs.tabs(items, outdoor)` gets true. `CatalogDock` recomputes its tabs at each open from the scope rooms (`Scope.rooms`) and rebuilds the view if they changed.
- `PlaceMath`: `pickRoom(zone, p, outdoor)` skips outdoor rooms unless the item has `outdoor`, and picks only outdoor rooms for "only". `freeCell`, `ceilingTarget` pass the room's outdoor flag to `Grid.inBounds`; `rectCell` clamps to `Grid.placeRect`. `dragTarget`/`dragCore` take `outdoor` and the mount lookup, `rotateFree` takes the mount lookup, all passed to `Grid.check`. `PlacementController` passes them, and a new patio item opens in the middle of the deck. Specs: pick rules, drag clamps to green cells for a fire pit, rotate, indoor drag never reaches the deck.

## Ladder deck flag on the client

- `Ladder.isDeck` now derives from the outdoor seeds of the house shell (`floor_<seedId>` of seeds with `outdoor`), not a literal id.
- `LadderModel`: deck set once where `ladderTarget` is built; `commonKind` returns nil when deck and indoor floors mix; new `isDeckTargets`; `buildMany` passes it. `ToolBelt`, `OptionPicker`, `InfoCard` and `Main.client` pass it to `Ladder.options`; `OptionPicker` swatches fall back to deck stains and deck boards. `Budget` and `Look` gate the deck lookups on `Ladder.isDeck` (`Look.SurfaceInput` has a new optional `id`, passed by HouseBuilder, HouseService and RenovateController).
- Palette: `deck_grey` is now #B8BEC4 (light cool), `deck_composite` #4E5358 (dark charcoal); the start is #8E8A82. A spec requires 60 or more RGB distance from the start and from each other.
- Plant stand with a pot (item 9): no catalog item is both a host with a top and outdoor "also" (the stand has no top), so the case cannot arise today. If one does, `HouseState.move` refuses the whole carry with overlap and the client already shows any non-ok result as a refused (red) ghost. The ghost check itself only tests the host; no special case added.

## Spec follow-ups (tests/shared/DeckPlacement.spec.luau)

Indoor test now asserts `out_of_bounds` for the three patio items on empty cell 66,40 where `plant_fiddle` places ok; chair replaced by a sofa on the deck is refused (a plant is fine); living scope deck place is `out_of_scope`; mixed `renovateMany` of deck and indoor floor is refused; stale comment fixed; the throw_blanket case now gives a surface (and the bare call) and asserts refusal; the roomFit assert is real (chair on the deck gives 1 through `BotVoter.roomFit`). `BotPlanner.spec` uses `House.cells.z` instead of 57.

## Notes

- Patio buys count toward the bots' bought limit (accepted).
- `tests/engine/HouseBuilder.engine.luau`: the lot parts list now checks `DeckRailN` (the lot "Deck" box is gone). Not run (needs Open Cloud).
- Unverified without Studio: the deck floor look (boards texture, worn flaw), rail against the new floor, the fire pit light leak, frame time of the larger tour grid (the grid is 122 x 76 now; clearance is computed lazily as before).
