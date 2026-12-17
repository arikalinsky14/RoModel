# Phase 4 task 6: Materials module (code half)

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (all steps, all specs).

## What changed
- `src/shared/reno/Materials.luau` (pure, frozen): the 16 materials, each {id, base Enum.Material name, variant "RM_<id>", studsPerTile, colorMap}. `Materials.variantName(id)` is nil unless a colour map exists, so surfaces fall back to base material plus colour. `Materials.variantModels()` yields the Rojo model tables.
- `src/shared/reno/MaterialAssets.luau`: empty frozen id -> assetId table, to be generated later like PieceAssets.
- Static MaterialVariants: `default.project.json` maps MaterialService to `src/materials/` (holds only `.gitkeep` now). `art/tools/gen_material_variants.luau` (run `lune run art/tools/gen_material_variants`) writes one `RM_<id>.model.json` per material with a map and removes stale ones. `tests/shared/Materials.spec.luau` checks the folder matches the module (so it fails the moment MaterialAssets gains an id without regenerating).
- Palette: `materialId` optional field on SlotFinish, SurfaceFinish, SurfaceOption. Wall finishes: linen -> fabric_weave, new stripe and floral (wallpaper). Floor finishes light_stain, dark_stain -> plank_oak. Floor replace: tile_ceramic, plank_oak, carpet_oatmeal. Counter stone: walnut -> granite, matte_white -> quartz. `Look` carries `materialId` on SurfaceLook and PartLook; `SurfacePainter` and `Assembler.styleParts` set `MaterialVariant` to the variant name or "" (none), so only existing variants apply.
- Porcelain slot: toilet_body_round, toilet_body_elong, tub_alcove now slot "porcelain"; the catalog porcelain swatches carry a `porcelain` finish (materialId "porcelain"). `Ladder.coverKind(def)` maps that slot to cover kind "porcelain": covered by clean and replace only. Budget uses coverKind too.
- Fabric ladder: cushion and arm covered by clean, reface, replace; leg by clean, refinish, replace. Reface on an upholstered item without fronts is reupholster: option is a 1-based swatch index string ("1".."n"); `Ladder.upholstered`, `Ladder.options(kind, tier, itemId)`, `Ladder.check`, `Budget.itemCost` (prices cushion and arm pieces) and `Look.item` (fabric parts take that swatch) handle it; LadderModel and `Main.client.luau` pass the item id. Torn floral sofa cushion is now fixable by reface "2".
- Task 18 review fixes: Assembler applies the top extension only for a BasePart or greybox box template; CounterJoin gets `WIDTH_TOL` (0.01) for the top width test; PlacementController `refreshGhostJoin` returns early when `CounterJoin.itemInfo(itemId).top == nil`.
- Specs: Materials (new), Ladder (porcelain, reupholster, options), Look (material ids, porcelain, reupholster).

## MaterialVariant scriptability (not verified in Studio)
I could not test this from the cloud session. From memory of the Roblox docs: MaterialVariant maps (ColorMap, NormalMap, MetalnessMap, RoughnessMap) are Content properties that scripts can read, but setting them at runtime is unreliable or not permitted for asset ids the script cannot load, and variants must exist before parts reference them. Static Rojo-synced instances avoid the question, hence the choice. Ari or a Studio session should confirm once the first map is uploaded.

## Unsure or remaining
- The reupholster picker in the UI still shows option previews built for fronts (OptionPicker); it needs a swatch preview for items without fronts (UI work, not done).
- `.gitkeep` keeps `src/materials` present for Rojo; if Rojo ever warns about it, drop it once a model exists.
- No baked textures yet, so the new wallpaper finishes look like plain plaster in game until ids exist.
- Files changed outside the brief list: Types.luau (Finish.materialId, slot comment), Budget.luau, LadderModel.luau, Main.client.luau, default.project.json.

## Round 2

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes.

- M1: ToolBelt (two sites, via a new `itemId` looked up from the target), OptionPicker and InfoCard now pass the placement's itemId to `Ladder.options`, so reupholster lists swatch indices from the main UI.
- S1: floor finishes light_stain and dark_stain use `WoodPlanks`. New Materials spec: every palette and catalog finish with a materialId has `Materials.base(materialId) == finish.material`.
- S2: `swatchOption` requires `option == tostring(n)`; spec rejects "01", " 1", "1e0", "0x1".
- S3: `Ladder.check` returns "locked" (no condition icon) for item repaint, refinish and reface when no piece of the item is covered by that tier. LadderModel and ToolBelt already use `check`, so those tiers show the existing locked state (a locked button with no lock glyph card, since there is no condition to show). Specs: toilet repaint and plant refinish locked, cabinet repaint ok.
- S4: BotPlanner passes `placement.itemId` to `Ladder.options` for reface.
- Nits: generator path comments now `art/tools/...`; redundant porcelain check dropped in Look; Pieces toilet comment rewrapped; plain counter in `art/tools/gen_material_variants.luau`; Look recolours fabric swatches only for parts in the `fabric` slot, so wooden arm_slim keeps its wood.

Unsure: Budget still prices `arm` pieces for reface regardless of slot, so a wood-armed lounge chair pays for an arm that does not change. Left as is (task scope); worth a follow-up in coverKind if wanted.
