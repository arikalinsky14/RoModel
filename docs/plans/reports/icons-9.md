# Icons task 9: rasterize and upload pipeline

Done. No real upload was made (dry-run only).

## Changed
- `art/gui-icons/src/{tools,tools/alt,hud,hud/alt}/*.svg`: copied from hybrid/ (hud from dark and alt-dark), `<metadata>` (and the unused c2pa xmlns) stripped.
- `art/gui-icons/choices.json`: 21 keys (7 `tool/*`, 14 `hud/*`) to Main files.
- `scripts/icons/build_icons.js`: Playwright, canvas pixel classification, no extra deps. Tools: tile rect and border ring removed before render, ink alpha = alpha x position on the tile-to-cream colour line, so tile-coloured holes come out clear. HUD: position on the cream-to-orange line splits ink and accent; pixels more than 70 RGB units off that line are transparent. Writes `out/*.png` and `out/preview.png`.
- `art/gui-icons/out/`: 35 masks (7 tool ink + 14 hud ink + 14 hud accent; the plan said 40, that was before decision 11 made tools single-layer) and preview.png.
- `scripts/icons/upload_icons.py`: stdlib only, reuses http/multipart/poll helpers from `scripts/upload_pieces.py` (429 backoff, auth key handling) and `resolve_images` from `scripts/upload_materials.py`. `--dry-run`, `--only <key>`, 1 s between uploads, manifest saved after every upload, `IconAssets.luau` regenerated (sorted, stylua-clean, checked).
- `docs/gui-icons.md`: how to swap a glyph.

## Checks
- Looked at preview.png: holes (keep check, replace plus, clean) are transparent, hud cutouts clear, edges antialiased. Pixel stats on sample masks: corners alpha 0, only about 2 to 4 percent partial alpha pixels.
- `upload_icons.py --dry-run` lists all 35. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`: ALL CHECKS PASSED.

## Notes and concerns
- Decal to image id: the repo already solves this in upload_materials.py (Luau Execution InsertService on the test place), so I reused that instead of trying GET assets/<id> or assetType Image. Untested against the live API. manifest `assetId` is the image id, `decalId` the decal id. If the resolve step fails, assetId stays the decal id and a warning prints.
- Preview layout is a sparse sheet (tool rows left column, hud rows right); readable but not pretty.
- Run `node` build only when SVGs change; out/ is committed.
