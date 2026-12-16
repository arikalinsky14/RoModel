# Phase 1 task 3: pieces, catalog and recipe resolver

Status: done.

Files: src/shared/furniture/{Pieces,Catalog,Recipe}.luau, tests/shared/Recipe.spec.luau, art/tools/dump_pieces.luau.

- Pieces: 12 pieces exactly per the plan table (`Pieces.list`, `Pieces.byId`).
- Catalog: 4 items, swatches per plan (oak 2, shaker 3). Hex values are plain (honey #C98E4B, dark #5A3A22, white #F2F2EE, sage #9CAF88, navy #27384F, brass #B5A642, black #1C1C1E, almond #E8DCC8, quartz white #F4F4F2). Part order for the 90 items: 1 frame, 2 left door, 3 right door, 4 knob on 2 (HandleSocketR), 5 knob on 3 (HandleSocketL), 6 top.
- Recipe: `validate(item: any, pieces?)` fails closed (non-table, wrong types, NaN or non-positive sizes, non-finite sockets, `to` not an integer pointing strictly earlier, root with to/socket, missing socket, missing slot in a swatch, bad hex, material outside the allowed list). `resolve(item, pieces?)` errors if validate reports anything. `resolved(id)` is a cached lookup (extra to the plan), `footprintOf`, `get`.
- Optional `pieces` argument on validate/resolve exists so tests can inject broken piece defs.
- Dump tool writes art/out/pieces.json with `pieces` (id, kind, size, sockets, slot) and `catalog` (id, parts with piece, to, socket); creates art/out. The generated file is not committed (art/out is not ignored, I deleted it after the run).
- Check: ALL CHECKS PASSED; Recipe spec 7 tests pass. Height of cab_base90_oak is 0.90 (top).
