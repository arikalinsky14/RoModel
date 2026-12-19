# furniture-b1 task 5: accent

Status: done. Files: art/accent/pieces.py, art/accent/preview.py, art/out/accent/*.fbx, items.json.
Render: art/out/accent/preview.png (Workbench fallback, 800 x 600, one round after a layout fix; EEVEE not used because the
container has software GL only). Generate: `bash scripts/blender.sh --background --python art/accent/pieces.py -- art/out`.
Round 1 fixes: lantern item width expectation (rib rings add 9 mm); preview layout so the mirror was not hidden.

## Pieces (m, x by y by z; triangles)

| piece | slot | size | tris |
|---|---|---|---|
| acc_lantern_stand | metal | 0.340 x 1.000 x 0.340 | 288 |
| acc_lantern_shade | linen | 0.467 x 0.450 x 0.460 | 720 |
| acc_mirror_frame | wood | 0.700 x 1.800 x 0.562 | 312 |
| acc_mirror_glass | glass | 0.626 x 1.713 x 0.008 | 64 |
| acc_gallery_frames | wood | 1.200 x 0.800 x 0.025 | 880 |
| acc_gallery_prints | paint | 1.162 x 0.762 x 0.004 | 220 |
| acc_credenza_case | wood | 1.600 x 0.500 x 0.450 | 2352 |
| acc_credenza_legs | metal | 1.486 x 0.210 x 0.356 | 48 |

## Items, suggested recipes (offsets are the base centre of each piece in the item frame, from items.json)

| item | category | mount | size | tris | parts |
|---|---|---|---|---|---|
| lamp_lantern_floor | light | floor | 0.467 x 1.38 x 0.46 | 1008 | stand (0,0,0); shade (0,0.93,0) |
| mirror_arch_floor | decor | floor | 0.70 x 1.80 x 0.5625 | 376 | frame (0,0,0.2613); glass (0,0.05,-0.002) |
| gallery_set_five | decor | wall | 1.20 x 0.80 x 0.025 | 1100 | frames (0,0,0); prints (0,0.019,0.004) |
| credenza_slatted | living | floor | 1.60 x 0.70 x 0.45 | 2400 | case (0,0.2,0); legs (0,0,0) |

- Lantern: shade is a low-poly sphere (18 segments) with five rib rings, linen slot so a point light can glow; sphere centre at y 1.155. Light at about (0, 1.155, 0).
- Mirror: front -z, back stand leg runs to z +0.52 at the floor (item footprint 0.7 x 0.56, origin at the frame plane, so the hitbox is deeper at +z). Frame uses the wood slot; swatches may set black or brass colours on it. Glass uses the glass slot (preview colour #8FA3AD; a bath-style dark glass default would look black).
- Gallery: wall at +z, origin bottom centre of the cluster, five frames (0.38x0.52, 0.38x0.24, 0.48x0.52, 0.48x0.24, 0.26x0.60) with 4 cm gaps. Prints are plain blank panels in one paint slot; the mount height is the catalog's choice (bottom of cluster).
- Credenza: top has a 2 cm overhang, two slat doors (21 slats each) on -z, legs are splayed metal pegs (slot metal, so looks pair walnut or oak with brass or black). Top surface is y 0.70 for hosted decor.
- Swatches suggested in items.json: walnut, white oak, matte black, brass (lamp stand, mirror frame, credenza legs).

## Concerns

- Credenza case is 2352 triangles (2400 per item), within the cap but the heaviest; trim the slat count to 16 per door if headroom is needed.
- Gallery prints are one flat colour (single paint slot), so the openings read as blank cards.
- Mirror frame mesh includes the back leg in the wood slot; a metal leg would need another piece.
- Shade facets are visible at 18 segments; raise to 24 (about 960 tris) if it looks too chunky in Studio.
- Not checked in Studio or with EEVEE.
