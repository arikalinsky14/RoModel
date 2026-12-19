# GUI icons: hybrid style (tile belt, duotone HUD) and the image pipeline

Branch: `claude/project-thread-khqeb7` (rides on PR 14). Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.
Source: Ari 2026-12-18 23:56 UTC chose the hybrid from https://claude.ai/artifact/AZDGhhJbVRReNevRz7THUh: style 3
coloured tiles on the tool belt, style 2 duotone flat for the rest of the HUD. Glyph SVGs:
`/mnt/project-files/ui-research/gui-icons/style-2/*.svg` (64 viewBox, ink = `currentColor`, accent = `#E8833A`).
The research thread is still redesigning the glyph shapes, so this plan builds the pipeline, colours and structure
now; final art is uploaded when the new glyphs land.

## Decisions (amend by number)

1. Every glyph becomes two white masks on transparency, `<name>_ink.png` and `<name>_accent.png`, 128 x 128.
   In game each icon is a Frame holding two ImageLabels tinted with ImageColor3, so both themes work and the tile
   belt can draw the whole glyph in one colour.
2. HUD (not the belt): ink layer = theme `ink` (or the colour the call site passes today), accent layer = theme
   `accent`. That is style 2.
3. Belt tier buttons are style 3 tiles: the button background is the tier colour, both glyph layers are
   `tileInk` (cream). Tier colours, new theme tokens (same in both themes so colour means the same thing):
   `tierCare` (Keep, Clean) `#2F5A8C` blue; `tierRefresh` (Repaint, Refinish, Reface) `#3C4D5E` slate;
   `tierCostly` (Replace, Remove) `#B0443A` brick, never orange, so it never reads as the orange
   "tap this next" pulse; `tileInk` `#F2E8D8`; locked tiles use `tierLocked` `#4A5560` with the glyph at 38%
   opacity. Tiles get a 1.5 px cream inner stroke at 0.78 transparency (separates slate from the dark panel).
   (Amended 2026-12-19 to the research thread's contrast-checked values, hybrid/notes.md.)
4. The armed tier keeps its tier colour and gets a 3 px accent ring plus 1.08 scale (it used to turn accent;
   decision F8 amended). Locked tiles: see decision 3 (`tierLocked`, glyph 38%).
5. Move and Rotate on the belt are not tiers: they stay panel buttons with duotone glyphs.
6. Until an image exists for a name, `Icons.<fn>` keeps drawing the Frame icon it draws today (fallback), so
   nothing breaks before the upload. The asset table `src/shared/ui/IconAssets.luau` starts empty.
7. Name map, research name to Icons function: keep=revert, clean=sponge, repaint=roller, refinish=sander,
   reface=cabinetDoor, replace=crate, remove=sledgehammer, catalog=catalog, rotate=rotate, undo=undo, redo=redo,
   confirm=check, cancel=cross, more=more, compare=compare, star=star, worn=worn, damaged=damaged, broken=broken,
   view=view (new; no drawn fallback, unused until a call site wants it).
8. Uploads: Open Cloud Assets API (`POST https://apis.roblox.com/assets/v1/assets`, assetType Decal, creator the
   Load Bearing Games group, group id from `scripts/engine/config.json` or a flag), poll the operation, then read
   the image id. The script keeps `art/gui-icons/manifest.json` (file hash to asset id) so only changed PNGs
   upload, and regenerates `IconAssets.luau`. `--dry-run` builds and prints without network. The cloud proxy adds
   the API key header for apis.roblox.com; locally it reads `ROBLOX_API_KEY`.

11. Final glyphs (2026-12-19): `/mnt/project-files/ui-research/gui-icons/hybrid/`. `tools/<tier>.svg` are tiles
    (tier-colour rect, cream glyph, holes painted in the tier colour): the game image is the cream part only, one
    mask, key `tool/<tier>`. `hud/dark/<name>.svg` and `hud/light/<name>.svg` are duotone (ink `#F2E8D8` or
    `#3C4D5E`, accent `#E8833A`): two masks from the dark file, keys `hud/<name>` with `ink` and `accent`.
    Masks come from colour classification of the rendered SVG, so holes and the tile come out transparent.
    Alternatives live in `alt*` folders; the build reads a small `art/gui-icons/choices.json` (name to file) so
    Ari's alt picks are a one-line change.

## Tasks

### 7. Tier colours and tile belt
- Owner: luau-implementer. Review: sonnet-review.
- Files: `src/shared/ui/ThemeTokens.luau` (+ its spec if one exists), `src/client/ui/Theme.luau` (Tokens type and
  build), new pure `src/shared/ui/TierStyle.luau` (`colorKey(tier): "tierCare" | "tierRefresh" | "tierCostly"`)
  with `tests/shared/TierStyle.spec.luau`, `src/client/ui/react/ToolBelt.luau` (tier buttons only),
  `src/client/ui/react/ToolButton.luau` if it needs a ring or scale prop.
- Per decisions 3 to 5. Remove keeps its place apart from the ladder. Cost labels unchanged.
- Report: `docs/plans/reports/icons-7.md`.

### 8. Image icons with fallback
- Owner: luau-implementer. Review: sonnet-review.
- Files: new `src/shared/ui/IconAssets.luau` (`{ [string]: { ink: string, accent: string? } }`, empty) and
  `src/shared/ui/IconNames.luau` (decision 7 map, pure, with spec), `src/client/ui/Icons.luau`.
- `Icons.image(name, ink: Color3, accent: Color3?): Frame?` builds the two-layer Frame (decision 1; accent defaults
  to ink when nil, which is how the belt draws one colour). Each mapped `Icons.<fn>(color, accent?)` returns
  the image when IconAssets has it, else today's drawing (decision 6). Existing calls keep working unchanged.
  The belt passes `tileInk` for both layers.
- Report: `docs/plans/reports/icons-8.md`.

### 9. Rasterize and upload pipeline
- Owner: luau-implementer (Node and Python here). Review: controller reads it.
- Files: `art/gui-icons/src/*.svg` (copy of style-2 for now), `scripts/icons/build_icons.js` (Playwright, already
  installed: split each SVG into ink and accent masks by fill/stroke colour, render 128 px white masks into
  `art/gui-icons/out/`), `scripts/icons/upload_icons.py` (decision 8), `docs/gui-icons.md` (how to swap glyphs:
  drop SVGs in src, build, upload, commit the regenerated IconAssets and manifest).
- Done when: build produces 40 PNGs; `upload_icons.py --dry-run` lists them; checks pass. No real upload in this
  task (the glyphs are about to change).
- Report: `docs/plans/reports/icons-9.md`.

### 10. Upload and Studio check (after the new glyphs land)
- Controller runs the upload; a Sonnet Studio pass checks both themes, belt tiles, armed and locked states.
