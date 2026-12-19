# Phase 7 task 2: deck placement rules, patio catalog, deck floor ladder, bots

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes (all checks, unit tests and engine build).

## Placement (server, Grid.check)

- `MountInfo.outdoor` (from `CatalogItem.outdoor` via `Recipe.mountInfo`). `Grid.inBounds(corners, zone, outdoor?)`: default indoor rooms only; `outdoor = true` tests outdoor rooms only.
- Rule in `Grid.check`: a footprint that is not indoors may stand on an outdoor room only when the item has `outdoor` set, is a floor or surface mount and names no wall. Wall and ceiling mounts, rugs and plain indoor items on the deck give `out_of_bounds`. An item with outdoor "only" whose footprint is indoors gives `out_of_bounds`. NaN, inf and non integer args still fail `validArgs` first.
- Inset: the outdoor rect's house-side edge (rect starting at the grid depth, `zone.size.z`) moves in by `zone.wallThickness` (`deckRect`, new optional `read wallThickness` and `read size` on `WallGeo`).
- Sliding door: `Grid.blockingOpenings` also blocks a mirrored region on the outside of every exterior door (door depth 0.8 m plus wall thickness), reported as overlap "opening". Indoor items cannot reach it, so indoor behaviour is unchanged. The client (`PlacementController`) reads the same function.

## Catalog

- `CatalogB4`: `patio_armchair` (frame + cushions, $650, tier $), `fire_pit_table` (body + ring + flame, $1,000, tier $$), `patio_side_table` ($300, tier $). Category `deck`, outdoor "only", four swatches each (Natural, White, Black, Grey) with a paint dot. Offsets and footprints from `art/out/patio/items.json` (present). Swatch slots follow the pieces (flame slot is `glow`, not the `linen` written in items.json).
- Floor plants `plant_fiddle`, `plant_snake` and `plant_stand_tiered` (the floor plant stand) are outdoor "also". Silk plant is dated, pothos and succulent are surface decor: unchanged.
- Fire pit `light = point, range 6, brightness 0.5, #FF9A3C` (the fireplace is range 12). Light setup is data driven (`item.light` read by LightController), so no client change; the 8 light cap needs nothing.
- Catalog count 125 to 128. `CatalogTabs.ORDER` is not changed (client tab is task 3: add `deck` there, gated on an outdoor room in scope).

## Deck floor ladder

- `Palette.deckFinishes` (restain: deck_natural, deck_walnut, deck_grey) and `Palette.surfaceReplace.deck` (deck_cedar $55, deck_redwood $65, deck_composite $70 per m2), all on texture `deck_boards`. Separate lists, so indoor floor specs and options are untouched.
- `Ladder.check` target field `deck`; `Ladder.options(kind, tier, itemId, current, deck)`; `Ladder.isDeck(surfaceId)` (`floor_deck`). A deck target accepts deck options only, an indoor floor never accepts them; hardwood (`found_oak`, indoor floor options) is refused on the deck and `HouseState` skips the hidden hardwood path for it. `Look` and `Budget.surfaceCost` also look in the deck lists.
- `HouseState.planRenovate`, `LadderModel` (cost and works), `BotPlanner` pass the deck flag.

## Bots and voter

- `BotPlanner.buyPatio`: only when the scope holds an outdoor room (so other zones draw the same random numbers as before): 0 (30%), 1 (45%) or 2 (25%) floor items with outdoor set, seeded cells inside the deck, 4 rotations, 20 tries each, the scratch house decides fit and overlap, budget cap respected. `chooseCatalogItem` never picks outdoor "only" items for indoor buys. Indoor buys and ceiling lights still use indoor rooms only.
- `RoomFit.fits(category, room, outdoor?)`: the deck fits category `deck` and items with outdoor set; patio items fit no indoor room. `BotVoter.roomFit` passes `item.outdoor`. Doors do not fit the deck.
- `BotContent.spec` deck exceptions removed.

## Specs

New `tests/shared/DeckPlacement.spec.luau` (13 tests): items on the deck, indoor/wall/ceiling/rug/surface refused, patio items refused indoors, inset edge, rail edge, sliding door clearance, overlap, bad args, move, catalog prices and light, ladder options and checks, server ladder, room fit. Updated: `HouseDeck` (outdoor items list, bots), `FurnitureB4`, `Recipe` (128), `CatalogFields` (deck category), `BotPlanner` (deck items stand free), `Doors`, `ZoneContent` (deck fix uses deck_cedar), `BotContent`.

## For task 3 / concerns

- Client call sites that call `Ladder.options` directly (`ToolBelt`, `OptionPicker`, `InfoCard`, `Main.client`, many-target `LadderModel`) do not pass `deck` yet; the deck floor will show indoor options there until task 3 passes `Ladder.isDeck`. The server refuses them. `OptionPicker` also draws floor swatches from `Palette.floorFinishes` and `surfaceReplace.floor` only.
- `CatalogTabs.ORDER` lacks `deck`, so patio items do not show in the drawer yet.
- Bot spec: free-standing items at cell z >= 57 are allowed as deck items.
- Fire pit light height and the flame on the deck are client (LightController) work.
