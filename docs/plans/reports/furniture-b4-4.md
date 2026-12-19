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
- `Grid.windowAt(wall, centre)`: the window of an exterior wall whose centre is within `Grid.WINDOW_TOL` (0.01 m) of the centre. `Grid.check` refuses a window item (reason `bad_args`) off a window or when `fp.x < window.width + Grid.WINDOW_MARGIN (0.2)`.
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
- Grid points: a wall item's centre stands on grid points (k x 0.15 m), not cell centres. Windows centred on grid points work: House1994Shell windows at integer cell centres. Windows centred on half cells (14.5 in ex_s_bed_2 and ex_n_bed_3, 46.5 in ex_w_bed_3, 0.075 m off) can never be centred within 0.01 m, so they cannot take curtains. Widening WINDOW_TOL to 0.075 or moving those windows to whole cells would fix it; I followed the plan's 1 cm.
- Throw blanket report asked for a decision on the earlier hanging shape; round 2 made it flat, so no y shift is needed.
- art/out/uploads.json is not updated: the 20 new pieces still need uploading.
- PlaceMath.wallTarget gained an optional 5th param (shared file, small); Types.luau gained decorTop, window and a multi-line MountInfo.
