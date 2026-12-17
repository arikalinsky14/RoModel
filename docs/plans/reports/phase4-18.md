# Phase 4 task 18: counters that join

## What changed
- `src/shared/furniture/CounterJoin.luau` (new, pure): `compute(zone, placements, infoOf?)` returns, per
  joined placement id, `{ left, right, joinedLeft, joinedRight }` in metres (item-local, left is -x).
  Each top stretches half the gap, so tops meet at the gap midpoint. Touching (gap 0) is reported joined
  with 0 extension. Also `itemInfo` (catalog data), `topPartIndex`, `key`.
- Rules: floor item, kitchen or bath category, a top piece (kind "top", cabinet/kitchen/bath family, so
  cooktops never count) as wide as the item, on a base (frame or body piece, or topSwatches). Covers base
  cabinets, sink bases, dishwashers, vanities. Excludes tables (other categories), wall cabinets and the
  wall-hung floating vanity (mount "wall"), ranges. Same wall id and rot, top height within 1 cm, front
  faces within 1 cm, gap 0 to 0.15 m (1e-6 tolerance). Different top colours still extend.
- Floor item in the gap: the join is skipped (the safer option). Wall cabinets and decor do not block.
- Assembler: new option `topExtend`; the top piece's width and centre change, mesh scales via Size.
- HouseService: computes joins per sync and rebuilds a model whose extension key changed (place, move,
  remove, replace, undo all go through sync). RenovateController preview and BeforeView apply it too.
  PlacementController rebuilds the ghost when its join changes (neighbours update on server confirm).
- Never stored.

## Tests
`tests/shared/CounterJoin.spec.luau` (17): gap 0, 0.149, 0.15 joined; 0.151 and 0.30 not; overlap, wall,
rotation, height, depth, no-top; blocker in gap vs wall cabinet; three in a row; order independence;
removal un-joins; catalog items. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes.

## Notes
- Corner (L) joins between walls are out of scope.
- Gaps of 0.149 need footprints off the 0.15 grid, so the spec uses 0.602 and 0.598 wide test items.
- Not verified in Studio (mesh stretch of top pieces is untested visually). The ghost rebuild per join
  change is the least tested path.
