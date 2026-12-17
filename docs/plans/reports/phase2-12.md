# Phase 2 task 12: Look and assembler

## Changed
- `src/shared/reno/Look.luau` (pure): `Look.item(itemId, swatch, damage, reno)`, `Look.surface(input)`,
  plus helpers `Look.recipe(itemId, reno)` (fronted recipe, resolve it with `Recipe.resolve`),
  `Look.flawVisual(flaw)`, `Look.shade`, `Look.patchColor`. Colours are `#RRGGBB` strings.
- `Look.surface` input: `{ kind, cond, flaw, reno, color, material }`. The snapshot `Surface` has no
  colour or material, so the caller merges the matching `StartSurface` (`color`, `material`) into it.
- Grime and scuff darken 18 percent, water and rot 30 percent toward a grime colour; this is baked into
  the part colour, skipped when painted over. Band, strip, blotch, tilt and drop are returned as a
  `FlawVisual` descriptor that the appliers draw.
- `src/shared/furniture/Assembler.luau`: opts gain `damage` and `reno`. Uses `Look.recipe` plus
  `Recipe.resolve` for fronted items (id cache only when unfronted). Sag tilts a door 4 degrees about its
  outer edge and drops 1 cm; loose tilts a handle 20 degrees; band (water, rot), crack strip and painted
  over patch are plain Parts, capped at 2 per item in that priority order (patch, band, crack). Flaw Parts:
  Anchored, CanTouch/CanCollide/CanQuery/CastShadow off.
- `src/shared/reno/SurfacePainter.luau`: `apply(parts, look, { normal })` sets colour and material and adds
  one thin "Flaw" Part (stain blotch near the floor, or off-shade patch) on the first part of a wall.
  Floors only recolour.
- `tests/shared/Look.spec.luau`: 10 cases covering the brief's list.

## Results
`bash scripts/check.sh --fix`: ALL CHECKS PASSED. Studio check skipped (no Studio MCP), left for task 22.

## Notes
- Painted over keeps `flaw` set (condition is still damaged); only colour darkening is skipped and a patch
  is added. Structural flaws (sag, loose, crack) stay visible when painted over.
- Refinish also covers the top, so it clears a crack on the top (Ladder rules); reface does not.
- Part Assembler pieces are not yet wired to pass damage/reno (task 13).
- Wall mark orientation assumes the thin axis of the wall part is its local X or Z; pass `normal` to
  pick the room side. Unverified in Studio.

## Round 1
- SurfacePainter: a painted-over stain now draws the off-shade patch, not the dark blotch (`wantsStain` requires `paintedOver ~= true`).
