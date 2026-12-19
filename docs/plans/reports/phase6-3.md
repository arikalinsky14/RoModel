# Phase 6 task 3: ceiling items

## Changed
- `Types`: `CatalogItem.fan`, `MountInfo.fan`. `Units.WALL_HEIGHT = 2.4` (a spec keeps it equal to `House1994Shell.wallHeight`).
- `Recipe.mountInfo`: for mount `ceiling`, `mountHeight = WALL_HEIGHT - item height` (the bottom of a hanging item), and `fan` copied from the catalog.
- `Grid`: `CEILING_CLEAR = 0.3`, `FAN_CLEAR = 0.45`, `ceilingClearance(info)`. `elevation` returns `mountHeight` for ceiling mounts (so `World.placementCFrame` hangs them at the right height). `check`: a ceiling item takes no `wall`, `face` or `surface` (`bad_args`); its footprint grown by the clearance on every side must lie inside one room (`out_of_bounds`, merged and L rooms handled by the existing `inBounds`); it overlaps only other ceiling items (the existing same mount rule; floor, rug, surface and doorway items never conflict, wall items by height as before).
- `PlaceMath.ceilingTarget(zone, p, footprint, rot, clearance)`: the nearest cell where the grown footprint fits; nil for NaN, inf, or a room too small.
- Scope: unchanged code. `Scope.itemRoom` already uses the cell for items without a wall, so a ceiling item is in scope when the room under it is. Specs added.
- Place and Move: unchanged code, `HouseState` runs `Grid.check` and the `out_of_scope` mapping; specs cover wrong types, NaN, inf, fractions, range, wall, face and surface args.
- `WallEdit`: `addRun` already refuses `occupied` when an item's footprint overlaps the new wall cells, which now covers ceiling items by their plan footprint; `firstBlocked` skips ceiling mounts, so a wall added inside the 0.3 m clearance without crossing the footprint is allowed and the item stays. Removing a wall never blocks on ceiling items (spec: merge keeps both fixtures valid, undo and redo fine).
- Catalog: `flush_brass` (dated), `fan_oak_brass` (dated, `fan = true`, 1.1 m footprint), `flush_drum`, `pendant_glass`, `can_trim`, `chandelier_brass`, category `light`, `light` rows. Greybox recipes from phase 4 lamp pieces, marked in a comment until art task 11; all at most 3 parts. `light.range` is read as studs (PointLight.Range); the plan did not say, task 5 may rescale.
- Start house: `flush_brass` in hall, main hall, bed_2, bed_3, bed_main; `fan_oak_brass` in living (start items `cl_*`), all pass HouseCheck.
- Specs: `tests/shared/CeilingItems.spec.luau` (15 tests: exact 0.3 and 0.45 thresholds on synthetic items, real items, rotation, overlap, bad mount args, NaN and inf, scope, place and move, start fixtures, ceilingTarget, wall add across, near, horizontal, wall removal). Counts bumped in `HouseState.spec` (81 to 87 start items), `Recipe.spec` (72 to 78 items), `CatalogFields.spec` (mount list).
- Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes.

## Notes
- Dated start items cannot be bought, so wall specs use `chandelier_brass`; the fan thresholds are tested through `Grid.check` directly.
- Bots can now draw ceiling items from the non-dated pool and will fail to place them (the floor path sends a wall); task 10 should route them. The 50 seed specs still pass.
- Client placement (ghost, eye mode, tap floor) is task 7; HouseBuilder building the ceiling item models should just work through the existing assembler (not exercised in engine).
- A ceiling item wider than the room less 2 x clearance cannot be placed; the smallest start room (hall, 1.2 m wide) takes the 0.34 m flush mount.

## Round 2

- Must-fix: `chandelier_brass` is now `dated = true` (a start-house look, not for sale). The wall edit cases in `CeilingItems.spec` use the buyable `pendant_glass` (0.34 m footprint, so the column and row numbers in the comments were redone: column 44 and 45 cross it, column 46 is inside the clearance and allowed).
- Should-fix: `Grid.check` no longer compares ceiling items with wall items by height. A ceiling item now overlaps only other ceiling items (floor, rug, surface, doorway and wall items never conflict). New spec: a wall item at ceiling height and a ceiling item, in both orders.
- `BotPlanner.chooseCatalogItem` skips mount `ceiling` until task 10 routes bots to ceilings.
- Nits: the `Grid.check` "Rules by mount" header now lists the ceiling rule; the `PlaceMath.ceilingTarget` comment says what pickRoom does (under p, else nearest) and when nil comes back; the `Recipe.mountInfo` comment says the lift is the item bottom.
- Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes except the two specs below, which fail only from the asset-builder's uncommitted edits (PieceAssets lists `pendant_rod`, MaterialAssets lists `knockdown_ceiling`, neither is in the catalog or material list yet): `Materials.spec` and `PieceAssets.spec`. They are not touched here.
