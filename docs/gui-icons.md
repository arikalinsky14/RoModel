# GUI icons

Glyph sources are SVGs in `art/gui-icons/src/` (`tools/` for the belt tiles, `hud/` for the duotone HUD icons;
`alt/` folders hold alternatives). `art/gui-icons/choices.json` maps each key (`tool/<tier>`, `hud/<name>`) to the
SVG used. The build turns each into white alpha masks in `art/gui-icons/out/`: one `_ink.png` per tool, `_ink.png`
and `_accent.png` per HUD icon (35 files), plus `preview.png` (tinted as the game draws them, at 44 and 28 px).
The game tints the masks with `ImageColor3` (see `src/client/ui/Icons.luau`, `src/shared/ui/IconAssets.luau`).

## Swap a glyph

1. Edit `art/gui-icons/choices.json` to point the key at another SVG (for example `"tool/clean": "tools/alt/clean_a.svg"`),
   or drop a new SVG into `art/gui-icons/src/` and point the key at it.
   Rules: 64 x 64 viewBox. Tools: tier-colour tile rect (width 64) plus cream `#F2E8D8` glyph, holes painted in the
   tier colour; the tile and its border are dropped. HUD: only ink `#F2E8D8` and accent `#E8833A`, no background.
   Strip any `<metadata>` block.
2. `node scripts/icons/build_icons.js` and read `art/gui-icons/out/preview.png`: holes must be clear and edges clean.
3. `python3 -I scripts/icons/upload_icons.py --dry-run` to see what changed, then without `--dry-run` to upload
   (`--only hud/star` for one key). Only PNGs whose sha256 differs from `art/gui-icons/manifest.json` upload.
   Locally set `ROBLOX_API_KEY` (asset read and write); in the cloud the proxy adds it. Group id: `scripts/upload_config.json`.
4. Commit `art/gui-icons/out/`, `art/gui-icons/manifest.json` and `src/shared/ui/IconAssets.luau`.

Uploads are Decals. A Decal id is not the image id, so the script resolves image ids with one Luau Execution task
(needs the test place ids, see `docs/engine-tests.md`). If that step fails the script warns and `IconAssets.luau`
holds decal ids, which an ImageLabel will not draw: rerun after fixing the setup.
