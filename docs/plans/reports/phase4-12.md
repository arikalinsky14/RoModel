# Phase 4 task 12: Lights and decor family

Status: done. Branch claude/phase4-plan. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (all steps, including triangle counts and the PartCap spec), re-run after the last edit.

Render: `art/out/decor/preview.png` (copy at `/mnt/project-files/phase4-renders/decor.png`). Cycles CPU, 24 samples, 1000 x 750, one sun plus flat 0.3 grey ambient, Standard view transform, catalog swatch colours. Four render rounds (a 2000 px render cropped for my own close looks only).

## Built

Scripts: `art/decor/pieces.py` (builders and FBX export to `art/out/decor/`), `art/decor/preview.py` (contact sheet: wall items at mount height, floor row, surface decor on a plinth, rugs flat). New piece family `decor` (35 pieces, kinds `lamp` and `decor`). Catalog 61 items, pieces 136 (specs in `tests/shared/Recipe.spec.luau` moved from 46 and 101).

Sockets are not typed by hand: `python3 art/decor/pieces.py -- emit` prints the Pieces.luau lines with sizes and sockets computed from the geometry, and the run fails if `pieces.json` disagrees with a drawn position (3 mm tolerance).

| Item | Category, mount | Parts | Tris | Price | Swatches |
|---|---|---|---|---|---|
| floor_lamp_brass (dated) | light | 2 | 576 | 110 | brass |
| floor_lamp_arc | light | 3 | 696 | 220 | black, brass |
| table_lamp | light, surface | 2 | 432 | 110 | white, sage, terracotta |
| wall_sconce | light, wall 1.7 | 2 | 236 | 110 | black, brass |
| light_bar (Hollywood, dated) | light, wall 1.84 | 2 | 912 | 150 | brass |
| plant_silk (dated) | decor | 3 | 2304 | 100 | wicker |
| plant_fiddle | decor | 3 | 948 | 180 | white, terracotta, charcoal pot |
| plant_snake | decor | 2 | 528 | 120 | same three pots |
| plant_pothos | decor, surface | 2 | 796 | 50 | white, terracotta pot |
| plant_succulent | decor, surface | 2 | 392 | 45 | white, terracotta pot |
| rug_rect | decor, rug | 2 | 140 | 300 | oatmeal, rust, sage, navy |
| rug_round | decor, rug | 2 | 1280 | 250 | oatmeal, charcoal |
| print_brass (dated) | decor, wall 1.25 | 5 | 860 | 165 | brass frame, mauve and teal blocks |
| print_black | decor, wall 1.25 | 5 | 428 | 125 | three prints (sunset, mustard, mono) |
| books_vase | decor, surface | 4 | 576 | 75 | stone, clay |

Max item: plant_silk at 2304 triangles. Max part count: 5 (the prints). All under the 6 part and 3,000 triangle caps. Dated items: floor_lamp_brass, light_bar, plant_silk, print_brass (mirror and towel bar were done in the bath family).

## Decisions I made

- Lamp shades are a light warm fabric colour (`#F2E4BE`, slot `shade`, material Fabric); no light objects. Hollywood bulbs have their own slot `bulb`.
- New slots, all on swatches: `shade`, `bulb`, `leaf` (foliage), `trim` (rug border), `fabric` (rug field), `ink1`, `ink2`, `ink3` (print colour blocks), `accent` and `pages` (book covers and page edges), `vase`. Every swatch also carries `paint` with the item's main colour so the swatch disc reads it (as in living).
- Prints: frame (metal), cream mat (paint) and three flat colour-block layers (circle, arch, three bars) raised 3.5 mm on the mat. Both frames share the mat and the ink layers. The three black-frame prints differ by swatch colours, and "Mono" sets one block to the mat colour so it vanishes, giving a different composition. No text, no artwork.
- Plants: pot, trunk (wood, with a dark soil disc) and foliage are separate pieces; fiddle and snake share one floor pot, pothos and succulent share one small pot. Leaves are 8 to 24 triangle closed lens shapes with a fixed random seed, so the build is repeatable.
- Wall pieces have their back at +z and a root piece that spans the full item depth, because the footprint comes from the root piece (the sconce cup and the light bar end caps do that job).
- Surface items stand with their root bottom at y 0; the placement code adds the surface height.
- Rug border ring is the root (it spans the footprint), the field a child. Field is 4 mm smaller than the ring so no outer faces are coplanar.
- Pothos has a leaf mound plus three short vines that hug the pot wall, kept above the surface so nothing sinks into the table.

## Changes outside the art files (please review)

`Pieces.luau` (35 pieces, `decor` helper), `Catalog.luau` (15 items and swatch helpers), `tests/shared/Recipe.spec.luau` counts, `art/out/pieces.json` regenerated. The item name "Book decor" is two words because `CatalogFields.spec` limits names.

## Fixes during renders

1. Pothos round 1: vine leaves splayed over the table like legs and the pot read empty. Vines now hug the wall, leaves point down, and the top mound is more upright and larger.
2. Silk plant read sparse: 72 leaves became 120, wider with two rings.
3. Pothos leaf bottom dipped 5 mm below the item floor: vine drop shortened.
4. Coplanar pitfalls avoided up front (checked in the render, none showed): book spine versus cover boards (boards start behind the spine), rug ring bars butt without overlap, print ink layers overlap the mat by 0.5 mm, brass frame bars abut instead of overlapping at the same height.
5. Catalog name "Books and vase" failed the two-word spec: renamed.

## For Ari's taste review

- Prints are colour blocks only; each print has the same three shapes. More compositions would need more ink meshes.
- Arc lamp reaches about 0.95 m sideways from its base; the item footprint is the 0.34 x 0.30 base only, so the server's overlap check will not see the arm (fine for a lamp over a sofa, say if it should).
- Lamp shades are solid closed frustums, so there is no lit-from-inside look, just a pale warm fabric.
- Plant foliage is low-poly and faceted (fiddle 24 leaves, silk 120 small leaves); the silk plant is the heaviest item at 2304 triangles.
- Pot soil is a dark brown disc on the big plants only; the small pots show their own colour inside.
- Swatches not shown on the sheet: none except the second pot colours of the small plants are shown, charcoal snake pot is shown, the third (charcoal) fiddle pot is not.
- Mount heights: sconce 1.7, light bar 1.84 (sits above the bath mirror at 1.05 + 0.75), prints 1.25. Say if the prints should hang higher over a sofa.

## Taste fix 1: plant leaves

Ari's note: leaves looked weird, add slight curvature. All five plant foliage pieces now use one new generator helper, `cleaf` in `art/decor/pieces.py`, replacing the flat closed lens `leaf` for plants.

- Each leaf is a strip of 3 to 4 rows along its length, three vertices per row (left edge, centre, right edge), ending in a tip point. The midrib arcs (`base + d*L*t + bend*L*t^2`), so leaves arch out and droop at the tip.
- The centre vertex row is lowered by 10 to 20 percent of the width, a shallow cup across the width. Rows taper to a point.
- Each leaf gets random pitch (as before) plus a random twist about its length, so silhouettes differ.
- A thin back face (3 to 8 mm behind the front, reversed winding) makes every leaf read lit from both sides. Flat shading is unchanged.
- Fiddle: 22 broad leaves, strong droop, cup 13 percent. Silk: 96 leaves (was 120), 3 rows each, curved and twisted. Snake: 15 blades with a lean outward of 4 to 12 percent of the length, a sideways wobble, a 14 percent cup and a twist. Pothos: top leaves and vine leaves are hearts (base notch, widest near a quarter of the length, tapering tip), trailing along the three vines. Succulent: 18 thick rosette leaves (8 mm shell), cupped 20 percent, tips curling up, plus a centre bud.
- Pieces.luau: sizes of the five foliage pieces and the leaf, blade and succulent sockets on the pots were updated from `emit`; `art/out/pieces.json` regenerated.
- `art/decor/preview.py` got a `close` argument that renders the five plants on one row (the two small ones on plinths) to `plants_close.png`.

Triangles: leaves_fiddle 616, blades_snake 420, leaves_silk 1920, leaves_pothos 796, leaves_succulent 380. Items: plant_silk 2304 (still the heaviest, same as before), plant_fiddle 988, plant_snake 708, plant_pothos 1036, plant_succulent 620. Still at most 4 MeshParts per plant, all under 3,000. Renders: `art/out/decor/preview.png`, `art/out/decor/plants_close.png` (Cycles CPU, 24 samples).

## Taste fix 2: leaves attach to soil or stems

Ari's note: leaves were floating; they should attach to the pot dirt or a branch. Changes in `art/decor/pieces.py` (plus regenerated `Pieces.luau` sizes and sockets, and `art/out/pieces.json`):

- Fiddle: tapered trunk (26 mm to 6 mm) with 8 short branches; every leaf sits on a 5 cm petiole that starts on a branch or on the upper trunk. 22 leaves.
- Silk: 8 thin tapered stems from the soil, 11 leaves per stem with their bases on the stem (88 leaves, was 96).
- Pothos: 5 short stems from the soil carry the mound leaves; 3 vines start inside the soil, climb over the rim and trail down the outside, vine leaves have their bases on the vine.
- Snake: blade bases start 5 mm below the soil surface. Succulent: every rosette leaf and the bud springs from the soil (the upper rings used to float 12 to 24 mm above it); steeper rings start nearer the centre.
- Stem leaves have a narrow base row (10 to 20 percent of the width) so the row really meets the stem.
- Automated check: `plant_check` in `pieces.py` (runs in the piece build, so `check.sh` fails on it). For each leaf, all three vertices of its base row must be within 1 cm of a stem segment (radius subtracted) or a soil solid, and the first point of every stem, branch, petiole and vine must touch another stem or soil. Verified it fails: lifting the succulent leaves 3 cm produced failures.
- Snake and the two small pots have no soil mesh (it would need a new piece and material); their pot floor, top at the soil height, counts as the soil disc. Concern for Ari: they show the pot colour inside rather than dirt.

Triangles: leaves_fiddle 880, trunk_fiddle 276, blades_snake 420, leaves_silk 1760, trunk_silk 412, leaves_pothos 776, leaves_succulent 380. Items: plant_silk 2460 (heaviest), plant_fiddle 1444, plant_snake 708, plant_pothos 1016, plant_succulent 620. At most 4 MeshParts per plant. Renders: `art/out/decor/plants_close.png`, `art/out/decor/preview.png` (Cycles CPU), copied to `/mnt/project-files/phase4-renders/plants_close.png` and `decor.png`.
