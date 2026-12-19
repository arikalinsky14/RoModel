# furniture-b3 task 5: registration

Done. New `PiecesB3.luau` (45 pieces) and `CatalogB3.luau` (15 items), one append line each in `Pieces.luau` and `Catalog.luau`, `tests/shared/FurnitureB3.spec.luau`, Recipe.spec counts (119 items, 273 pieces), regenerated `art/out/pieces.json`. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh --fix`: all pass.

## Decisions
- Slot mapping: velvet to fabric, water to glass, rock to stone; knob, porcelain, leaf, stone, glass kept.
- Categories per controller: sectional, media wall living; Y-back chair, hutch dining; beds and office chair bedroom; sink, hamper bath; shoe bench, hooks, vases, plates, tank decor.
- Mounts: hooks wall at 1.6, plates wall at 1.3, vases and tank surface. hostsDecor only on the shoe bench (no top-kind piece, so Recipe.mountInfo falls back to the full footprint at 0.45).
- Beds reuse bed_bedding_queen/twin and bed_pillow at the beds2 report offsets (head flush with +Z edge).
- Review lessons: explicit centred footprints from the mesh bounds (spec slack 1e-3), 2 to 4 swatches, names two words max, black/white/sage on wood slots SmoothPlastic, black metal Metal, a `paint` finish equal to the fabric (or porcelain) colour on fabric-led items so the drawer dot shows it.
- Prices land in the brief tiers (spec asserts per item).

## Concerns
- Mapping velvet to fabric means the upholstered bed's bedding (also fabric slot) takes the headboard colour. Mapping to linen would instead tint the pillows. Left per controller.
- Tank glass and water share the glass slot, so one tint for both; no transparency (same limit as earlier glass).
- Beds and office chair swatch colours for bedding and pillows were chosen here (not in items.json).
- Spec file is a copy of FurnitureB2.spec with the b3 lists and a slot-coverage check.
