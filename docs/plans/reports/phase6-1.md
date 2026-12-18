# Phase 6 task 1: Contracts

Status: done. Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` all pass.

## Changed
- `src/shared/Types.luau`: Mount adds "ceiling"; `LightDef`; `CatalogItem.light`; `StartSurface.kind` and `Surface.kind` add "ceiling"; fix icon comment lists "ceiling".
- `src/shared/zones/CeilingId.luau` (new, next to WallFace): `is`, `format`, `parse`, `floorId`, `fromFloor` for `ceiling_<patchId>[@<roomId>]`.
- `src/shared/reno/Ladder.luau`: tiers("ceiling") = keep, clean, repaint, refinish, replace; options and validation for ceiling (textures smooth/knockdown/popcorn, replace drywall, repaint from paints); ceiling is a valid target kind.
- `src/shared/reno/Palette.luau`: `ceilingFinishes` (rates 18/14/10 per m2, greybox materials, no materialId until art task 12), `ceilingRepaintRate = 8`, `surfaceReplace.ceiling` (drywall, 30). `SurfaceFinish` gains optional `rate`.
- `src/shared/reno/Look.luau`: ceiling picks its finish and replace groups.
- `src/shared/camera/CameraMath.luau`: EYE_ENTER 4, EYE_HEIGHT 1.6, EYE_MIN_PITCH -60, EYE_MAX_PITCH 70.
- `src/client/ui/Icons.luau`: placeholder `Icons.ceiling` and name in the icon list.
- Type-only widening: `LadderModel`, `ToolBelt`, `Main.client`, `OptionPicker` (picker swatch colours for ceiling).
- `src/shared/house/HouseState.luau`: `planRenovate` refuses any `ceiling_*` target with `out_of_scope` (covers Renovate and RenovateMany, nothing recorded). Task 2 must remove this guard when geometry exists.
- Tests: new `tests/shared/CeilingId.spec.luau` (ids, prices, camera constants, server refusal); `Ladder.spec.luau` gains ceiling tiers/options/validation, and its old "ceiling is bad_args" assertion now uses an unknown kind "roof".

## Notes and concerns
- Brief says "SurfaceInfo kinds add ceiling", but `Types.SurfaceInfo` has no kind field (`{ room, area }`); nothing changed there. Task 2 may need nothing.
- Place/Move with mount "ceiling" is not guarded here: no catalog item has that mount yet, and Grid/Recipe handling is task 3.
- `Budget.surfaceCost` and `StartLooks` still only know wall/floor; ceilings cost 0 and have no start look until task 2.
