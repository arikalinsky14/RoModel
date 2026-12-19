# furniture-b1 task 6: register pieces and items

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh --fix` passes (all 9 checks, 852 unit tests).

## Files
- New: `src/shared/furniture/PiecesB1.luau` (28 pieces), `src/shared/furniture/CatalogB1.luau` (14 items), `tests/shared/FurnitureB1.spec.luau`.
- One line each in `Pieces.luau` and `Catalog.luau` (`table.move` append before `byId`).
- `tests/shared/Recipe.spec.luau`: item count 78 to 92, piece count 167 to 195.
- `art/out/pieces.json` regenerated with `lune run art/tools/dump_pieces` (195 pieces, 92 items). The dump script needed no change.

## Notes
- Platform bed: 616 new triangles plus bedding 1192 plus two pillows 216 = 2024, under 3,000. 5 parts, footprint 1.78 x 2.17.
- Tiers (sum of piece prices): bed 2080, sofa 2200, island 2220, tub 2300, shower 2200; desk 880, credenza 1250, mirror 1000, lantern 850, gallery 950, hood 900; pouf 240, stool 250, nightstand 350. The spec asserts the tier of every item.
- Hood mountHeight is 1.65 and the hood mesh is 0.75 m tall (71b40ff), so its top meets the 2.4 m wall. Earlier drafts said 1.4; that is stale.
- Glass: Finish has no transparency field and Assembler applies only colour and material, so the shower glass (pale `#BFD6DD`, SmoothPlastic) and mirror glass (`#D3DDE0`, Metal, same as the round mirror) read as solid tinted until the Assembler gains transparency. Same limit as the existing dryer window and bath mirrors.
- Mirror parts are shifted -0.2613 in z from items.json so the footprint box is centred on the origin (frame z 0, glass z -0.2633).
- Island and tub footprints are set explicitly (1.3 x 1.072 and 1.874 x 0.8) because the root piece is smaller than the item. Both are centred on the origin, so the tub claims about 0.085 m of empty space on the -x side (filler on +x).
- Island top is kind `top`, so decor sits on it. Island, desk, nightstand and credenza are `hostsDecor`.
- Item names are at most two words (CatalogFields spec).
- Bed uses `bed_bedding_queen` and `bed_pillow` from family bedroom; their asset ids already exist. The 28 new pieces have no entries in `PieceAssets.luau` until task 7 (greybox fallback meanwhile).
- `docs/plans/furniture-b1.ledger.md` had an uncommitted change before this task; left untouched and not committed.

## Round 2

Review fixes applied in CatalogB1.luau: tub parts shifted -0.0868 in x (box now covers the filler); bed parts z minus 0.045 (headboard inside the box); lantern footprint 0.467 x 0.46; tub swatches "Brass trim", "Black trim", "Black brass"; credenza swatches "Walnut brass", "Oak black", "Walnut black"; matte black stool and gallery swatches now SmoothPlastic. Spec now reads art/out/pieces.json and asserts every piece is listed, and skips instead of crashing on a missing id. Not touched: art/, PieceAssets.luau.
