# Phase 4 task 17: Countertop colour

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (478 unit tests).

## Changes
- Catalog: `topSwatches` (White quartz, Grey quartz, Black granite, Butcher block; colours and
  materials match the palette stone finishes) on cab_base60_shaker, cab_base90_shaker,
  cab_base60_slab, cab_sink90_shaker, dishwasher_steel, vanity90_shaker, vanity60_float.
  Dated start items, ranges, tables and chairs get none.
- Server: `ArgCheck.topSwatch` (nil or integer 1..1000, rejects NaN, inf, wrong types);
  `ArgCheck.place` and `replace` take a trailing `topSwatch`. `HouseState.place` and `replace`
  take a trailing `topSwatch`; it must be nil or an integer in 1..#item.topSwatches, and only for
  an item that has topSwatches (else `bad_args`). Stored as `Placement.topSwatch` as given (omitted
  stays nil, so saved data stays compact). `HouseService` passes it through and rebuilds a model
  when it changes. Move keeps the placement's value. Remotes doc comment updated.
- Rendering: `Look.topSwatch(itemId, index)` (nil index or out of range means the first) and an
  optional 5th arg on `Look.item` that colours only `top` pieces in the stone slot.
  `Assembler.Options.topSwatch` feeds it. Server models, renovate view and ghost pass it.
- Client: catalog card has a second row of smaller discs (42 percent of a 44 px hit area) under the
  swatch row, no text; the chosen index travels `onCatalogPick` -> `PlacementController.begin`,
  `beginReplace`, Place and Replace. Moving keeps the item's own top. Thumbnails update on tap.
- Bots: draw a random top index (only for items with topSwatches, so other RNG draws are
  unchanged) for buys and replaces; `MAX_ARGS` 8 -> 9.
- Spec: `tests/shared/TopSwatch.spec.luau`.

## Decisions and deviations
- Price: the top finish does not change price (simplest). Say if you want a premium for stone.
- Refinish on a top: the ladder's refinish already applies a palette item finish whose stone slot
  recolours the top (the palette stone colours are the same four finishes). I did not add a second
  index-based refinish option: that needs a new Reno field, Ladder option kind, picker row and
  budget rules. Today refinish overrides the placement's topSwatch (the later, deliberate change),
  covered by a spec. The brief's "picks among the item's topSwatches, server checks the index" is
  therefore NOT implemented as a separate picker; flag if you want it as its own task.
- Server default: an omitted index is stored as nil and rendered as 1 (keeps old saves and specs
  valid); the client always sends the chosen index, so new purchases store it.
- BeforeView (start items) not changed: start items have no topSwatches.
- Not run in Studio; client UI untested visually.
