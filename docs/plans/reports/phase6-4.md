# Phase 6 task 4: HouseBuilder ceilings

## Changed
- `src/server/plots/HouseBuilder.luau`: `Ceilings/` folder, one `Ceiling_<pieceId>_<i>` slab per greedy rectangle of each
  floor piece (id via `CeilingId.fromFloor`), underside at wallHeight, 5 cm thick, SurfaceId = ceiling id, tag `Ceiling`,
  CanQuery on, CastShadow off. Own signature per piece (rects + surface look), so `update` rebuilds only changed ceilings,
  drops those of removed pieces, and returns the ceiling ids in `touched` (HouseService then repaints them). Painted
  through `paint` -> `Look.surface` -> `SurfacePainter` (popcorn/knockdown materialIds work through the existing variant path).
- `src/shared/reno/SurfacePainter.luau`: stain on a ceiling slab (part tagged `Ceiling`, flaw `stain`, not painted over)
  is a `Decal` named `Flaw` on the Bottom face using `MaterialAssets.ceiling_stain`; cleared by repaint like other flaws.
- `src/client/camera/CeilingGuard.luau` (new): `start()`, `stop()`, `setShown(plot, bool)`, `isShown(plot)`. All tagged
  ceilings get LocalTransparencyModifier 1 unless an ancestor was shown; also hooks `GetInstanceAddedSignal`. Started in
  `Main.client.luau` after RoofGuard.
- `src/client/selection/SelectionController.luau` (outside the brief's file list, needed): `pick` skips ceiling parts that are
  hidden (LocalTransparencyModifier >= 1), otherwise a hidden slab (still CanQuery) would catch dollhouse taps.
- `tests/engine/HouseBuilder.engine.luau`: `checkCeilings` (tagged, CanQuery, underside at wall height, covers every floor
  cell exactly once, no cell without floor) run from `checkInvariants` for start, edited (removal + addition) and restored.
  The existing fresh-build comparison already covers Ceilings parts after removal plus addition.

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass. Engine spec not run here.

## Part count
Empty house gets 13 ceiling slabs (13 floor rectangles, counted in Lune), so 552 -> about 565, under PART_BUDGET 600.
The stain Decal is not a part.

## Notes
- Ceiling items hang from wallHeight (Recipe lift), the slab starts there, so they meet the underside.
- A stain Decal stretches over the first slab of the piece (the bath ceiling is one rectangle, fine; a large first rect
  would stretch it).
- Ceiling pieces with no start look (strips) keep the default off-white smooth slab unless the zone supplies a look.
