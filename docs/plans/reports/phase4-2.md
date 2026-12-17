# Phase 4 task 2: Contracts

Done. All checks pass (`SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh`).

## Changed
- `src/shared/Types.luau`: ZoneId, Category, Mount; PieceKind gains seat, cushion, leg, shelf, body, fixture, lamp, decor; CatalogItem gains required category and name plus optional mount and topSwatches; ZoneDef gains required zoneId, reference, icon; Brief.zone required; Placement.surface and topSwatch optional.
- `src/shared/zones/Zones.luau` (new): `ids`, `get`, `isZoneId`, `available`. Only kitchen is registered (TestZone). `get` errors for living and bath ("not registered yet") and for unknown ids.
- `src/shared/zones/TestZone.luau`: zoneId = "kitchen", reference = 9000 (the doc value; TestZone.budget is also 9000), icon = "" (no asset exists).
- `src/shared/round/RoundBrief.luau`: draw sets zone = "kitchen" (task 3 draws from Zones.available()).
- `src/shared/furniture/Catalog.luau`: category "kitchen" and names (Oak base, Oak wide, Shaker base, Shaker wide) on the four items; mount omitted.
- Specs: `tests/shared/Zones.spec.luau`, `tests/shared/CatalogFields.spec.luau`.

## Outside the brief list (needed to type-check)
- `src/shared/furniture/Recipe.luau`: the front-swapped recipe copy now carries category, name, mount, topSwatches.
- `src/shared/house/HouseState.luau`: the room ZoneDef copy now carries zoneId, reference, icon.

## Notes
- isZoneId rejects non-strings, so NaN and inf are rejected by type.
