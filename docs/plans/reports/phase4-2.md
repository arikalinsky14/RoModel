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

## Round 2

Done. All checks pass (`SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh`).

- Types: Mount adds "rug"; PieceKind adds "arm"; CatalogItem adds `dated` and `mountHeight`; RoomRect adds `category`. `topSwatch` and ZoneDef `id` vs `zoneId` are commented.
- Dated: `cab_base60_oak` and `cab_base90_oak` (the only oak items, both used by TestZone start items) are `dated = true`. The shaker pair stays, so the kitchen drawer keeps one item per width.
- Drawer: `src/client/ui/Hud.luau` skips dated items when building cards.
- Server: the buy path is the pure `checkNew` in `src/shared/house/HouseState.luau` (used by place and replace). A dated item returns `unknown_item`. Start items load from the zone snapshot and reno (reface, restyle) does not go through checkNew, so those keep working. New spec "dated items cannot be bought" in HouseState.spec.
- TestZone rooms: kitchen category "kitchen", dining "dining".
- Recipe.applyFront: now `table.clone(item)` then sets `parts`.
- `Zones.ids` is frozen (built from a typed local list, then `table.freeze`, to keep luau-lsp happy).
- CatalogFields spec: unique ids, topSwatches only with a `top` part, mountHeight wall-only and positive, rug mount allowed, plus a check that every category keeps a non-dated item.

Outside the brief list: `src/shared/round/BotPlanner.luau` (bots skip dated items; fallback is the last catalog item, which is not dated), `tests/shared/HouseState.spec.luau` and `tests/shared/BotVoter.spec.luau` (placements switched from oak to shaker ids since oak can no longer be bought).
