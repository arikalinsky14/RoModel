# Phase 6 task 11b: register ceiling art

Status: done. All checks pass (SELENE_CONFIG=.cache/selene-cloud.toml, no SKIP_ART, triangle counts ran).

## Changed
- Pieces.luau: 14 rows, family "ceiling" (sizes and slots from items.json). art/out/pieces.json regenerated (181 pieces).
- Catalog.luau: the six ceiling fixtures use the real pieces. items.json `at.y` is relative to the ceiling (negative), so
  offsets are stored as height + at.y (item origin at the base, parts end up below the ceiling; Recipe lifts the item to
  WALL_HEIGHT - height). Footprints: flush 0.33, fan 1.32, drum 0.40, pendant 0.26, can 0.18, chandelier 0.7.
  Heights resolve to flush 0.15, fan 0.412, drum 0.14, pendant 0.865, can 0.02, chandelier 0.52.
- New `ceilingLamp` swatch helper: slots metal, wood, linen, paint, glass. The glass slot is SmoothPlastic in the
  light colours from items.json (#F2EAD3 etc.), so it reads frosted. The shared dark window glass is untouched
  (laundry has its own swatch).
- Materials.luau: popcorn_ceiling (4) and knockdown_ceiling (6), SmoothPlastic; normals wired by the existing mat().
  gen_material_variants wrote 25 variants. Palette.ceilingFinishes popcorn and knockdown point at them via materialId.
- Specs: CeilingItems (fan 1.32 now needs cell 38, drum 0.40, pendant 0.26 wall test), Recipe (181 pieces),
  Materials (25; ceiling_stain allowed as a Decal overlay asset).

## Follow-up (task 4)
- ceiling_stain is NOT wired. SurfacePainter.addMark returns early for horizontal (Y thin) parts, so a ceiling
  stain overlay needs a Decal on the ceiling underside with the asset id from MaterialAssets.ceiling_stain.
- Rotated fan test ("clearance counts across rotation") still passes with the new 1.32 footprint.
