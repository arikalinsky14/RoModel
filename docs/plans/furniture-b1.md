# Furniture batch 1: new catalog items from the inspiration list

Source: `ui-research/model-inspiration.md` (50 ideas Ari approved on 2026-12-18, best first 12) and the
gap list (bed set, closet kit, island with stools, walk-in shower, washer and dryer, curtains, media
wall, outdoor set, over-range hood). Ari: build them all over time, in themed batches; each style
family (Japandi, mid-century, farmhouse...) can later become its own house.

Branch `claude/project-thread-60e7dk`, cut from `claude/project-thread-88zi52` (draft PR 13); the PR
targets that branch. Never push to it. Keep shared files additive (new modules, one line each in
`Pieces.luau` and `Catalog.luau`) so merges stay easy.

Out of scope here: ceiling lights and fans (Phase 6 thread), curtains, built-in bookcase,
fireplace (need wall or window mount rules first), outdoor items (no outdoor zone yet). Washer,
dryer, queen bed, twin bed, dresser and nightstand already exist as dated start items; this batch
adds modern ones that are sold.

## Decisions

1. Five new art families, one folder each, built by `asset-builder` (Sonnet) agents running in
   parallel. They only touch `art/<family>/` and `art/out/<family>/`; they do not commit (the
   controller commits each family). Parallel art is safe because nothing is shared until
   registration.
2. Reuse uploaded pieces where they fit: the platform bed uses `bed_bedding_queen` and two
   `bed_pillow` from family `bedroom`, so only the frame and headboard are new.
3. Registration (task 6, `luau-implementer`) puts the new pieces in a new module
   `src/shared/furniture/PiecesB1.luau` and the items in `src/shared/furniture/CatalogB1.luau`;
   `Pieces.luau` and `Catalog.luau` each gain one line that appends them.
4. Categories stay inside the existing `Category` union: the desk goes in `bedroom`, the
   credenza and pouf in `living`, the mirror and gallery frames in `decor`, the lantern in
   `light`, the hood, island and stools in `kitchen`, the tub and shower in `bath`.
5. Style: modern and themed, not 1990s. Swatches name the theme colours (white oak, walnut,
   sage, oatmeal, matte black, brass). Two to four swatches per item.
6. Caps as always: under 3,000 triangles per item, at most 6 parts per item plus the hitbox,
   one material slot per paintable surface, front faces -Z (Blender -Y), origin base centre.

## Tasks

Art tasks 1 to 5 run in parallel. Each: `art/<family>/pieces.py` and `preview.py` like
`art/bedroom/`, FBX per piece in `art/out/<family>/`, `items.json` from the kit, one Workbench
contact sheet `art/out/<family>/preview.png` (800 x 600), report at
`docs/plans/reports/furniture-b1-<n>.md` with triangles per piece and per item.

1. **bedset** (Japandi and mid-century bedroom and study): platform bed queen (low frame, slab
   headboard about 0.9 m tall, frame top at y 0.28 so the existing `bed_bedding_queen` sits on
   it, wood slot; footprint about 1.75 x 2.2), modern nightstand (0.5 wide, 0.4 deep, 0.55 tall,
   one drawer, open shelf below, tapered legs, wood plus a metal pull), writing desk (1.2 x 0.6,
   0.75 tall, slim apron with one drawer, tapered legs, wood plus metal pull).
2. **softseat** (boho and retro living): curved sofa (one rounded piece, no arms, about 2.3 wide,
   1.0 deep, 0.8 tall back, plinth or short legs; body fabric, separate seat cushion piece fabric,
   legs wood), round pouf (0.5 diameter, 0.4 tall drum, fabric, soft bevelled edges).
3. **island** (farmhouse and modern kitchen): kitchen island (1.2 x 0.9 base block, 0.9 tall to
   top, two doors on the -Z face, top piece 1.3 x 1.05 with seating overhang on +Z, base paint,
   top stone, pulls metal), counter stool (seat 0.65 high, round padded seat 0.38 diameter, low
   back, four legs with a foot ring; wood frame, fabric seat), range hood (tapered chimney hood,
   0.76 wide, 0.5 deep canopy, chimney to about 1.0 m total; steel slot; wall mount).
4. **spa** (modern bath): freestanding tub (oval, 1.7 x 0.8, 0.6 tall, on a short plinth,
   porcelain slot), walk-in shower (low tray 1.2 x 0.9 x 0.06 stone slot, one fixed glass panel
   about 2.0 tall on the open side in glass slot, thin frame and a rain head on a wall riser in
   metal slot).
5. **accent** (Japandi, mid-century, art deco decor): paper lantern floor lamp (0.45 sphere on a
   thin 1.2 m stand, shade in linen slot so it can glow, stand metal), arched floor mirror
   (0.7 x 1.8 arch-top frame with a back stand leg, frame metal or wood slot, glass in the mirror
   glass slot used by the round mirror), gallery frame set (wall mount, five frames in a
   cluster about 1.2 x 0.8 as one frame piece plus one prints piece), slatted credenza (1.6 x
   0.45 x 0.7, vertical slats on the doors, tapered legs; wood plus metal legs or wood legs).
6. **Register pieces and items** [reviewer] (luau-implementer, after 1 to 5): `PiecesB1.luau` from
   each family's `items.json` sizes and sockets; `CatalogB1.luau` with the items above, swatches
   per decision 5, `light` on the lantern (warm point light like the table lamp), `mount` and
   `mountHeight` on the hood (above a range, bottom at about 1.65 m) and the gallery set,
   `hostsDecor` on the island, desk, nightstand and credenza; prices from pieces inside the
   tiers of the inspiration list. Specs: every new item resolves, fits the part cap, and its
   pieces exist in `art/out/pieces.json`. Run `lune run art/tools/dump_pieces`.
7. **Upload** (controller, cloud): `scripts/upload_pieces.py` for the new families under the
   Load Bearing Games group, then `PieceAssets.luau` and `uploads.json` updated.
8. **Checks, review and render sheet**: `scripts/check.sh` with art counts on, whole-batch
   review, one combined render sheet to `/mnt/project-files/furniture-b1/` for Ari's taste check.
9. **Studio check** (needs coordinator OK, Sonnet only, one Studio session at a time): place
   every new item once, confirm meshes load with swatches. Optional if engine tests cover it.

## Later batches (best first)

- Batch 2: counter-height bar cart, barrel chair, daybed, tripod floor lamp, mushroom lamp,
  bench (dining and bed end), console table, wardrobe, wall shelf, wall scroll, plant stand.
- Batch 3: corner sectional, china hutch, Y-back chair, pedestal sink, upholstered and canopy
  beds, twin kids bed, office chair, shoe bench, coat hooks, sculptural vases, plate wall,
  throw and pillows, hamper, fish tank, TV media wall.
- Needs rules first: curtains and rod (window mount), built-in bookcase and fireplace (wall
  inset), pendant cluster (Phase 6 ceiling mount), patio chair and fire pit (outdoor zone).
