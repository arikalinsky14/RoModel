# Phase 6 task 15: fixes from the task 14 in-game pass

All checks pass (`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`). Nothing here was run in Studio: the camera, door swing, lights, decal and timing changes need a Studio pass (see the end).

## What changed

1. **Door leaves on the walk.** New `src/shared/round/TourDoors.luau` (pure: which doors a route reaches within 1 m, and the swing side away from the approach) and `src/client/round/DoorSwing.luau` (client only: swings every doorway item of the toured Furniture folder, or of the before clone, 90 degrees about its hinge by `PivotTo`, remembers the pivots, `restore()` on every clearTour and on each before/after switch). `ShowcaseTour` applies it when the walk starts and when the path switches. The walk now starts at least 1 m inside the first scope room past the entry doorway (`TourPath` `entryStart`; a narrow hall falls back to the nearest floor 1 m or more from the door).
2. **Overhead shot.** `CeilingGuard.hideAllBut(keep)` now owns the guard for the tour: every plot not listed is hidden (including the own plot's eye-mode state, the likely leak in the report screenshot 28), and with nothing listed every tagged ceiling is re-applied to hidden. The walk shows the toured plot's (or the clone's) ceilings only.
3. **Popcorn.** Two causes. (a) Start surfaces had no `materialId`: `Types.StartSurface.materialId` added (one optional field), House1994 popcorn ceilings carry `popcorn_ceiling`, and it flows through `Look.surface`, HouseBuilder, HouseService, the preview, the wall-edit start looks and the builder signature. (b) A MaterialVariant only applies when the part's Material equals its BaseMaterial (SmoothPlastic), but the greybox fallbacks Pebble and Concrete were being set on the part, so refinishes never showed the variant either. `Materials.partMaterial(material, materialId)` returns the variant base when the texture exists; `SurfacePainter` and the preview use it. Refinish to the current finish: `Ladder.ceilingFinish`, `Ladder.options(..., current)` leaves it out (OptionPicker, ToolBelt, InfoCard, Main use `LadderModel.currentCeilingFinish`), `Ladder.check` returns `locked` for it, and `HouseState.renovate` refuses it. A batch (`renovateMany`) skips a member that already has the finish (no charge) so a mixed selection still works. Bots no longer pick smooth for a smooth start ceiling.
4. **Lights.** Ceiling fixtures and lamps tuned down (Catalog: brightness 0.4 to 0.8, range 9 to 14). Eye multiplier 1.5 to 1.2. The ceiling light now sits 0.6 stud below the fixture instead of inside its glass (`LightController`), which is what blew the globe out. Glass slots were already SmoothPlastic, not Neon, so nothing to change there. Pendant rod piece shortened from 0.62 to 0.15 m (mesh scales to the piece size): the pendant is 0.4 m tall and its bottom is 2.0 m above the floor (spec added).
5. **Walk speed and variety.** `TourPath`: cruise 0.7 m/s, at most 1.2 m/s. `maxLength` rebuilds with fewer rooms (never the focus room); `minLength` adds seeded laps through the visited rooms so a short route is not crawled; a route still shorter than the slot at 0.7 m/s finishes early and holds on the focus (`TourPath.at` uses `walkTime`). Variety: the entry doorway is seeded as before, plus the room order (same-hop rooms ordered by seed), seeded stand points up to 0.7 m off the room middle, and the lap lines. `ShowcaseTour` passes both lengths from the walk duration. Specs: TourPath (entry start, variation, maxLength, minLength, cruise), TourShot, TourDoors.
6. **Frame spikes.** During the last 4 s of a slot `ShowcaseTour.prepareNext` builds the next slot's after path, before path and the before clone (`BeforeView.prepare`, staged unparented), one piece per frame. Paths are cached per slot and survive the slot change; the staged clone is promoted by `BeforeView.show`. The switch still does LightController.setViewed (one descendant walk), Cutaway start, clone parenting and `setReal`; these were not measured (no Studio). CeilingGuard work at the switch is now one tagged scan per change instead of one per plot.

Minor: refinish option chips show the material's colour map tiled when it has one (popcorn, knockdown, wallpapers, planks), smooth stays plain. Ceiling stain: 1.2 m patch (clamped to the slab), the patch takes the slab's colour, material and variant so no square edge, `Decal.Transparency 0`, and the Decal now uses the Decal asset id (`decalId` 133442516258973 from `art/out/uploads.json`; the Image id in `MaterialAssets` fails as a Decal texture, which matches the ContentId noise for 132494525401268). Ceiling selection is cleared when eye mode ends.

## Notes

- Fan, chandelier and brass flush mount are dated start fixtures by design (not buyable, `unknown_item` on Place). Only drum, pendant and can are in the drawer.
- Files outside the likely list: `Types.luau` (one optional field), `Pieces.luau` (pendant rod size), `Catalog.luau` (light values only), `HouseState.luau`, `Ladder.luau`, `Materials.luau`, `BotPlanner.luau`, `BeforeView.luau`, `CeilingGuard.luau`. No change to Grid.luau or Recipe.luau.

## Needs a Studio check

- Door swing hinge side and angle (pivot assumed at the footprint centre, hinge at -half width plus 0.02 m).
- Whether the real cause of the shown ceilings in the overhead shot was the own plot's eye state (the fix covers it and any stray state).
- The pendant look with a 0.15 m squashed rod, the light brightness by eye, the stain patch and the popcorn variant under lights.
- Frame time at house changes (target under 33 ms), and that walks read as about 0.7 m/s.

## Round 2

Must-fix: `Ladder.ceilingFinish` now treats a replaced ceiling (reno.replaced set, no finish) as "smooth", after the refinish check. Spec in `tests/shared/CeilingPieces.spec.luau`: after a drywall replace, refinish to smooth is locked and uncharged, refinish to popcorn is ok and charged.

Should-fix:
- `LadderModel.optionCostMany` skips ceiling members already at the refinish option (no charge), matching the server batch. The belt (`LadderModel.build`) passes the ceiling's current finish to `Ladder.options` for refinish, so the cheapest option no longer counts the current finish. Both use a new local `ceilingCurrent(zone, surface)`.
- Mixed `renovateMany` spec (kitchen smooth + dining popcorn, refinish smooth): charge equals dining alone, kitchen untouched, one undo returns spent to 0.
- `HouseState.planRenovate` comment now states the batch skip versus the single-call refusal.
- `DoorSwing` requires `doorKind == "hinged"` and swings about the hinge piece's x and z from the catalog recipe (fallback: leaf edge, z 0).
- `ShowcaseTour.pathOf` comment rewritten to match the code.
- `BotPlanner` uses `Ladder.ceilingFinish` (new local `startLookOf`) for the scrape and the refinish choices.
- `SurfacePainter` stain decal id now comes from the generated `src/shared/reno/MaterialDecalAssets.luau` (decalId per material from `art/out/uploads.json`), written by `scripts/upload_materials.py` `write_luau`. The other two generated files are unchanged.

Pendant rod: Pieces.luau scale hack reverted to the real size (0.11 x 0.13 x 0.11). `PEN_ROD` in `art/ceiling/pieces.py` is 0.06, so the pendant is 0.375 m tall and its bottom sits at 2.025 m with an unsquashed canopy and collar. Only `pendant_rod.fbx` was copied into `art/out/ceiling/` (plus `items.json` for the new sizes). `upload_pieces.py --dry-run` listed only pendant_rod; the real run re-uploaded it in place, asset id still 119021471331096 (sha updated in `uploads.json`). `art/out/pieces.json` regenerated by `dump_pieces`. The pendant spec (bottom >= 2.0 m) passes. The globe mesh was not re-uploaded.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh --fix` all pass.
