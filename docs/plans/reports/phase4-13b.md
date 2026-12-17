# Phase 4 task 13 part B: Baked material textures

Status: done (offline half). `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes. Real uploads are for a fresh session.

## What was built
- `art/materials/bake.py` (numpy only, no PIL, no Blender API needed; run through `scripts/blender.sh` as asked). Writes to `art/out/materials/`: 16 colour maps `<id>.png` (512x512), 6 normal maps `<id>_n.png` (tile_ceramic, tile_mosaic, plank_oak, plank_grey, carpet_oatmeal, carpet_berber), and `preview.png`.
- Tinted materials are greyscale and light (means 0.72 to 0.97), since Roblox multiplies part Color with ColorMap. Fixed colour: granite (speckled grey-brown) and butcher_block (honey strips). Floral wallpaper is a small abstract five-petal repeat with dots.
- Seamless by construction (periodic noise, cell sizes dividing 512). Checked by eye on the 2x2 tiled contact sheet, no visible seams. The numeric seam ratio the script prints is only meaningful for the unstructured maps (about 1.0); planks and stripes show high values because their joint lines are structural, not seams.
- Contact sheet: `art/out/materials/preview.png`, copy at `/mnt/project-files/phase4-renders/materials.png`. Each swatch is 2x2 tiles with the id drawn in a built-in bitmap font (dev sheet only).
- `scripts/upload_materials.py`: loads `upload_pieces.py` by path (works under `python3 -I`) and reuses its multipart, call, polling and atomic write helpers. Creates `assetType: "Decal"` assets with `image/png`, records under the `"materials"` key of `art/out/uploads.json` (keys `<id>` and `<id>_n`, each `{assetId, sha256}`, resumable via pendingOperation), then regenerates `src/shared/reno/MaterialAssets.luau` (colour) and a new `src/shared/reno/MaterialNormalAssets.luau` (normal). Dry run lists 16 colour and 6 normal maps (22 uploads). The existing piece uploader ignores the extra `materials` key.
- `Materials.luau` gained `normalMap`; `variantModels()` adds `NormalMap` when present. Spec checks normal ids belong to known materials that also have a colour map. I temporarily filled tile_ceramic in both tables to confirm the generator writes ColorMap and NormalMap and the spec passes (519 passed), then reverted: tables are empty and `src/materials` holds only `.gitkeep`.

## Render rounds
- Round 1: floral wallpaper read as dashes and asterisks, granite too brown and blotchy, laminate looked like two huge squares. Round 2: bigger petals with dot fillers, granite with stronger speckle and less blotch, laminate in four narrower rows. Fine after round 2.

## Notes for the upload session
- Decal or Image id: I cannot tell offline. The Assets API returns the id of the created Decal asset. In Studio a Decal id is not the same as the underlying Image id, and `rbxassetid://` of a Decal id in a Content or Texture property usually resolves to the image on the client, but this is not guaranteed for MaterialVariant maps. First real run: upload one map, put the returned id into a MaterialVariant in Studio and check it renders. If it does not, convert (Studio, or the asset delivery endpoint for the Decal id returns the Image id) and add a resolve step in `create_decal`.
- Normal map convention: written OpenGL style (green up). If Roblox shows inverted bump, flip the green channel in `normal_from_height`.
- Re-uploading a changed PNG creates a new asset (no in-place Decal update).
- `bake.py` ignores randomness changes only if its code is unchanged: seeds are fixed, so reruns give identical hashes and no re-upload.

## Files
art/materials/bake.py, art/out/materials/*.png, scripts/upload_materials.py, src/shared/reno/Materials.luau, src/shared/reno/MaterialNormalAssets.luau, tests/shared/Materials.spec.luau, docs/plans/reports/phase4-13b.md.

## Upload session result (2026-12-17)
- The Assets API returns a Decal id only (GET with readMask shows assetType Decal). The Image id is readable in the engine: `InsertService:LoadAsset(decalId)` then `Decal.Texture`. Done from the cloud through Open Cloud Luau Execution on the engine test place (same key, no Studio). The asset delivery hosts are blocked or unauthorized from cloud sessions.
- `scripts/upload_materials.py` now resolves this itself (`resolve_images`, needs `scripts/engine_test.py`): `assetId` in uploads.json is the Image id, `decalId` keeps the Decal id. All 22 maps (16 colour, 6 normal) uploaded and resolved; `src/materials/` has 16 variant models.
- Not yet checked: that the maps render in Studio, and the normal map green channel direction.
