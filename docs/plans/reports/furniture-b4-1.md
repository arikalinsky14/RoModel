# Furniture b4, family textiles

Status: done. Render: art/out/textiles/preview.png (Workbench fallback, EGL fails here; 3 working rounds, each
looked at: camera framing fixed and pillow spacing tightened). Close-ups (throw and pillows on seat blocks, 2.4 m
curtains) were rendered and checked during the rounds, then removed to keep one sheet.

Run: bash scripts/blender.sh --background --python art/textiles/pieces.py -- art/out
Preview: ... art/textiles/preview.py -- out.png 800 workbench [close|c240]

## Pieces (smooth on all, angle 50 to 60)
throw_fold 1928 (fabric), throw_pillow_flat 768, throw_pillow_lean 768 (fabric), curtain_rod_160 / _240 548 each
(metal, rod plus two finials), curtain_panels_160 1840 / _240 2288 (fabric, two gathered panels each).

## Items, triangles, recipe offsets (centred footprints, item frame, y = part base)
- throw_blanket 1928 tris, 1 part: throw_fold at (0, 0.0057, 0). Size 0.50 x 0.247 x 0.381, footprint 0.5 x 0.38 centred.
- throw_pillow_pair 1536, 2 parts: flat (-0.0383, 0, -0.105), lean (0.0417, 0, 0.175). Size 0.55 x 0.431 x 0.684.
- curtains_160 2388, 2 parts: rod (0, 2.242, 0), panels (0.0027, 0, 0). Size 1.60 x 2.30 x 0.078, rod across the full width.
- curtains_240 2836, 2 parts: rod (0, 2.242, 0), panels (0.0038, 0, 0). Size 2.40 x 2.30 x 0.078.
Max 2836 (curtains_240), under 3000. Wall items: wall at +z, origin bottom centre, mountHeight 0.02 allowed.
Offsets are in art/out/textiles/items.json (generated, do not hand-type).

## Concerns
- Throw: built as the brief says (top face at y 0.25, fold hanging over the front edge to y 0). A surface item
  placed on a seat top would float 0.25 above it; the recipe or decorTop needs a -0.25 y shift (hang over the
  seat edge) or the throw sits on a seat edge only. Decide at registration.
- Throw footprint 0.5 x 0.38 (ripples add 3 cm over 0.35).
- Pillow pair footprint is 0.55 x 0.68 because the leaning pillow stands behind the flat one.
- Curtains are 7.8 cm deep (folds), not "a few cm"; if the wall item footprint needs a thinner depth, drop fold amplitude.
- 2.4 m curtain panels cover only 0.6 m at each end; the gap in the middle is the window.
- Metal looks per swatch: brass or black.

## Round 2
Throw blanket rebuilt as a folded throw lying flat (surface item, sits entirely on the host top). throw_fold: stadium
cross-section, 0.5 x 0.35 x 0.05, rounded edges and ends, slight sag, one fold groove a third from the front, smooth
shading. Origin base centre, base y 0, footprint 0.5 x 0.35 centred, recipe offset (0, 0, 0). 1284 tris (was 1928).
Same piece id and slot. Other textiles FBX restored via git checkout (unchanged). Preview and its decor y0 updated.
Concern: fold groove is subtle (1.1 cm deep) and barely shows in the flat-lit Workbench render.

## Round 3 (review M1, S3: fit sofa seat decor rects)
- throw_fold: 0.45 x 0.25 x 0.05 (was 0.5 x 0.35), same id, slot, base y 0, centred. 1284 tris. Item footprint 0.448 x 0.250.
- throw_pillow_pair: two pillows side by side, both leaning back (70 degrees from flat, thickness 0.10, yaw +-3), same
  piece ids (throw_pillow_flat is now the left leaning pillow, throw_pillow_lean the right) and slots, recipe offsets 0.
  Footprint 0.883 x 0.230 (x by z), height 0.421, centred, back toward +z. 768 tris each, 1536 per item.
- Curtain FBX restored via git checkout (geometry unchanged). items.json regenerated. preview.png re-rendered (800, Workbench;
  EEVEE unavailable in the container). Close-up checked: throw sits flat on the seat block, pillows read as leaning.
- Concern: pillow height 0.42 vs the 0.45 target (depth cap 0.25 limits tilt). Catalog item sizes in CatalogB4.luau and the
  decorTop rects need updating to the new footprints (not touched here).
