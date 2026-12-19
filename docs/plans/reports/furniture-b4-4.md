# Furniture b4 task 4: placement rules 1 and 2, registration

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (all checks).

## Rule 1, decorTop
- `CatalogItem.decorTop: TopRect?` (Types). `Recipe.mountInfo` uses it before the "top" piece rule (y = mountHeight + decorTop.y) and it implies a top without `hostsDecor`. `Recipe.validate` checks it (finite, sx, sz, y positive).
- Set on: sofa_floral (dated), sofa_track, loveseat_track, sectional_corner, sofa_curved, daybed, bed_queen_oak, bed_twin_oak (dated), bed_platform_queen, bed_upholstered_queen, bed_canopy_queen, bed_kids_twin. Beds use the mattress top (y 0.668) from the foot to 0.02 m short of the pillows; sofas use the seat cushion top clear of the back cushion (derived from the art scripts, not only the bounding boxes).
- Sofas and the curved sofa and loveseat seats are only 0.45 to 0.5 m deep, so they hold the throw blanket but not the pillow pair (0.55 x 0.69). The sectional (chaise cushion), daybed and all beds hold both. Not set: armchair_lounge, pouf_round (a chair or pouf seat is too small).
- The curved sofa rect is a conservative central box (0.9 x 0.47) because the seat is an arc.
- Specs: tests/shared/DecorTop.spec.luau.

## Rule 2, curtains
- `CatalogItem.window: boolean?` and `MountInfo.window`. `Recipe.validate`: only `true` on a `wall` mount.
- `Grid.windowAt(wall, centre)`: the window of an exterior wall whose centre is within `Grid.WINDOW_TOL` (0.08 m, half a grid step) of the centre. `Grid.check` refuses a window item (reason `bad_args`) off a window or when `fp.x < window.width + Grid.WINDOW_MARGIN (0.2)`.
- `Grid.blockingOpenings` gained a trailing `window: boolean?`; the wall branch skips only the window the item is centred on (next to the existing opening loop). Other openings and other windows still block ("overlap", "opening"). The ceiling branches, the doorway code and the floor branch are untouched.
- Client snap: `PlaceMath.wallTarget(zone, p, fp, currentWall, window)` snaps the along cell to the nearest wide-enough window on the chosen exterior wall, staying in the same room (so it stays in the same scope room as the unsnapped target). Both call sites in PlacementController pass `info.window` (drag/hover in moveToPoint and the armed start). `blockingWalls` passes it to `Grid.blockingOpenings` so the trim pulse matches.
- Specs: tests/shared/Curtains.spec.luau (off-window, too narrow, centred ok, other openings block, only own window exempt, snap).

## Registration
- src/shared/furniture/PiecesB4.luau (20 pieces: textiles 7, builtins 7, patio 6) and CatalogB4.luau, one append line each in Pieces.luau and Catalog.luau. `lune run art/tools/dump_pieces` rewrote art/out/pieces.json (293 pieces, 125 items). Recipe.spec counts updated (119 to 125 items, 273 to 293 pieces).
- Items: throw_blanket, throw_pillow_pair (surface, decor, $), curtains_160, curtains_240 (wall, window, mountHeight 0.02, decor, $$), bookcase_wall (living, $$$ 2250), fireplace_mantel (living, $$$ 2150). Patio pieces registered, no patio item (spec asserts both).
- Swatches: 4 each, paint dot = main colour, two-word names, matte black rod and brick red pulls SmoothPlastic, walnut Wood.
- Fireplace flame: Neon is NOT in ALLOWED_MATERIALS, so the flame keeps its art slot as its own `glow` finish slot (SmoothPlastic warm orange, #FFB347, #FF9A2E on Stone grey) and the item carries `light = { point, #FFB066 }` like the lamps. The flame piece kind is `lamp`. Nothing in the client reads `light` yet, so no actual glow shows until a light renderer exists.
- Spec: tests/shared/FurnitureB4.spec.luau.

## Concerns
- Windows centred on half cells (0.075 m off a grid point) take curtains since WINDOW_TOL is 0.08 (1f338e4).
- Throw blanket report asked for a decision on the earlier hanging shape; round 2 made it flat, so no y shift is needed.
- art/out/uploads.json is not updated: the 20 new pieces still need uploading.
- PlaceMath.wallTarget gained an optional 5th param (shared file, small); Types.luau gained decorTop, window and a multi-line MountInfo.

## Round 2
- M1: CatalogB4 throw footprint 0.448 x 0.25, pillow pair 0.883 x 0.23 (parts at x -0.225 / 0.225, z 0); PiecesB4 piece sizes match the art. Host seat rects were not changed: the smallest (sofa_track and loveseat_track 0.45 deep, sofa_curved 0.9 x 0.47) now leave over 0.15 m of slack for the throw. The pillow pair is held by sofas, loveseat, sectional, daybed and all beds; the curved sofa is not claimed (0.017 m of slack in x), nor the armchair and pouf.
- M1b: DecorTop.spec now places for real: for each host at rot 0, 6, 12, 18 free and backed to a wall, at least one cell and decor turn passes Grid.check for the throw (all 12 hosts) and the pillow pair (11 hosts, including the daybed). The daybed claim holds in the upright orientation now.
- S1: curtains (window items) no longer conflict with floor items or surface decor, either order. Grid.check overlap loop: one `curtain` flag, skips when exactly one side is a wall item. Wall vs wall (other curtains, pictures) is unchanged. Spec in Curtains.spec (sofa_track under the window plus curtains).
- S2: Curtains.spec loops every House1994 exterior window through PlaceMath.wallTarget plus Grid.check (11 windows, all four wall directions, half-cell ones), and checks an interior wall refuses.
- S4: stale lines above fixed (tolerance 0.08, half-cell concern dropped).
- N1: Grid.alongOf and Grid.EPS exported; snapToWindow uses them and breaks on the wall match. N3: the always-true validate check is now t.eq(..., {}). N6: pt_pit_flame slot is `glow` in PiecesB4 (the art script still names the slot `linen`; the mesh is unchanged, so no re-export).
- Edits to Phase 5/6 files, kept minimal: src/shared/placement/Grid.luau (curtain skip in the overlap loop, alongOf now `Grid.alongOf`, `Grid.EPS`), src/shared/placement/PlaceMath.luau (snapToWindow only). art/out/pieces.json re-dumped.
- Checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` ALL CHECKS PASSED.
- Not done: N2 (alongOf refactor stays), N4, N5, N7, S3 (the pair is now small enough, so a pair fits most hosts). The 20 pieces still need re-upload of throw_fold, throw_pillow_flat, throw_pillow_lean (new FBX) and a uploads.json update.
