# Phase 5 task 11: art for out-of-scope rooms and doors

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` (with art) passes. Four families built, nothing registered in Luau, nothing uploaded.

Run: `bash scripts/blender.sh --background --python art/<family>/pieces.py -- art/out` (exports FBX and `art/out/<family>/items.json`), then `art/<family>/preview.py -- out.png 800 cycles`. Shared helpers in `art/common/kit.py`; `art/tools/tricount.py` now also reads every `items.json` and fails an item above 3,000 triangles or above 6 parts.

Renders (Cycles CPU 16 samples, Standard view, one sun plus 0.3 gray world; EEVEE not used because it is software GL in the cloud): `/mnt/project-files/phase5-renders/{bedroom,laundry,closet,doors}.png`, copies in `art/out/<family>/preview.png`.

Render rounds: 2 for bedroom (headboard showed a wall-coloured gap under the cap rail, panel raised to the rail), 2 for closet (camera framing), 2 for doors (camera framing and wall width), 1 for laundry. No black faces or floating parts seen. Door fit was checked visually against 50 mm casing drawn at HouseBuilder sizes (CASING 0.05, DOORWAY_HEIGHT 2.0).

## Conventions

- Front is -z, bed head and wall items back at +z, Y up, metres, origin at the floor centre (door: doorway floor centre, z 0 the mid line). Piece offsets (`at`, base centre of each piece in the item frame) are in `items.json`, computed from geometry.
- Slots in use: `wood`, `paint`, `metal` (brass; almond on appliances), `steel` (rod), `glass` (dryer window), `fabric` (bedspread), and one NEW slot `linen` (pillows). `linen` needs a Look/Palette entry like `fabric` got; until then map it to the same colour or let swatches carry it.
- Finishes suggested per item are in `items.json` `looks` (hex per slot, era palette of house-1990s.md). Brass #C9A13A, honey oak #C98E4B, almond #E8DEC8 (dials #D9CFB8).
- Only part count reuse that real meshes allow: `bed_pillow` (queen twice, twin once), `laundry_cabinet` (washer and dryer), `door_hinges_brass` and `door_knob_brass` (all four doors, only x offset changes). Queen and twin boards, rails and bedding differ per width (different meshes); code is shared.

## bedroom

Pieces

| piece | slot | size x y z (m) | tris |
|---|---|---|---|
| bed_head_queen | wood | 1.754 x 1.317 x 0.084 | 456 |
| bed_foot_queen | wood | 1.754 x 0.717 x 0.084 | 456 |
| bed_rails_queen | wood | 1.710 x 0.160 x 2.050 | 88 |
| bed_bedding_queen | fabric | 1.600 x 0.388 x 2.035 | 1192 |
| bed_head_twin | wood | 1.224 x 1.317 x 0.084 | 456 |
| bed_foot_twin | wood | 1.224 x 0.717 x 0.084 | 456 |
| bed_rails_twin | wood | 1.180 x 0.160 x 2.050 | 88 |
| bed_bedding_twin | fabric | 1.070 x 0.388 x 2.035 | 928 |
| bed_pillow | linen | 0.680 x 0.130 x 0.481 | 108 |
| dresser_case | wood | 1.530 x 0.850 x 0.510 | 284 |
| dresser_drawers | wood | 1.440 x 0.689 x 0.032 | 336 |
| dresser_pulls | metal | 0.848 x 0.501 x 0.028 | 744 |
| night_case | wood | 0.520 x 0.620 x 0.420 | 592 |
| night_drawer | wood | 0.450 x 0.145 x 0.031 | 56 |
| night_pull | metal | 0.122 x 0.032 x 0.028 | 124 |

Suggested item recipes

| item | category / mount / kind | parts (piece @ x,y,z) | size x y z | tris | dated |
|---|---|---|---|---|---|
| bed_queen_oak | bedroom / floor / - | bed_head_queen @ 0.000, 0.000, 1.060<br>bed_foot_queen @ 0.000, 0.000, -1.060<br>bed_rails_queen @ 0.000, 0.200, 0.000<br>bed_bedding_queen @ 0.000, 0.280, -0.003<br>bed_pillow @ -0.370, 0.605, 0.830<br>bed_pillow @ 0.370, 0.605, 0.830 | 1.754 x 1.317 x 2.204 | 2408 | yes |
| bed_twin_oak | bedroom / floor / - | bed_head_twin @ 0.000, 0.000, 1.060<br>bed_foot_twin @ 0.000, 0.000, -1.060<br>bed_rails_twin @ 0.000, 0.200, 0.000<br>bed_bedding_twin @ 0.000, 0.280, -0.003<br>bed_pillow @ 0.000, 0.605, 0.830 | 1.224 x 1.317 x 2.204 | 2036 | yes |
| dresser_6_oak | bedroom / floor / - | dresser_case @ 0.000, 0.000, 0.005<br>dresser_drawers @ 0.000, 0.085, -0.244<br>dresser_pulls @ 0.000, 0.194, -0.275 | 1.530 x 0.850 x 0.548 | 1364 | yes |
| nightstand_oak | bedroom / floor / - | night_case @ 0.000, 0.000, 0.000<br>night_drawer @ 0.000, 0.412, -0.177<br>night_pull @ 0.000, 0.469, -0.207 | 0.520 x 0.620 x 0.431 | 772 | yes |

## laundry

Pieces

| piece | slot | size x y z (m) | tris |
|---|---|---|---|
| laundry_cabinet | paint | 0.686 x 0.920 x 0.700 | 152 |
| washer_lid | paint | 0.596 x 0.030 x 0.500 | 152 |
| washer_console | paint | 0.686 x 0.140 x 0.100 | 12 |
| washer_dials | metal | 0.590 x 0.060 x 0.030 | 220 |
| dryer_console | paint | 0.686 x 0.140 x 0.100 | 56 |
| dryer_dials | metal | 0.510 x 0.084 x 0.030 | 140 |
| dryer_door | paint | 0.540 x 0.540 x 0.059 | 184 |
| dryer_window | glass | 0.370 x 0.370 x 0.012 | 92 |

Suggested item recipes

| item | category / mount / kind | parts (piece @ x,y,z) | size x y z | tris | dated |
|---|---|---|---|---|---|
| washer_almond | laundry / floor / - | laundry_cabinet @ 0.000, 0.000, 0.000<br>washer_console @ 0.000, 0.920, 0.300<br>washer_lid @ 0.000, 0.920, -0.070<br>washer_dials @ 0.000, 0.965, 0.255 | 0.686 x 1.060 x 0.700 | 536 | yes |
| dryer_almond | laundry / floor / - | laundry_cabinet @ 0.000, 0.000, 0.000<br>dryer_console @ 0.000, 0.920, 0.300<br>dryer_door @ 0.000, 0.200, -0.366<br>dryer_window @ 0.000, 0.285, -0.398<br>dryer_dials @ 0.000, 0.953, 0.248 | 0.686 x 1.060 x 0.754 | 624 | yes |

## closet

Pieces

| piece | slot | size x y z (m) | tris |
|---|---|---|---|
| closet_wire_shelf | paint | 1.200 x 0.249 x 0.305 | 352 |
| closet_rod | steel | 1.172 x 0.025 x 0.025 | 44 |

Suggested item recipes

| item | category / mount / kind | parts (piece @ x,y,z) | size x y z | tris | dated |
|---|---|---|---|---|---|
| closet_shelf_rod | closet / wall / - | closet_wire_shelf @ 0.000, 0.000, 0.000<br>closet_rod @ 0.000, -0.000, 0.000 | 1.200 x 0.249 x 0.305 | 396 | yes |

## doors

Pieces

| piece | slot | size x y z (m) | tris |
|---|---|---|---|
| door_hinges_brass | metal | 0.040 x 1.530 x 0.014 | 216 |
| door_knob_brass | metal | 0.064 x 0.064 x 0.185 | 384 |
| door_hollow_w075 | wood | 0.650 x 1.940 x 0.040 | 44 |
| door_sixpanel_w075 | wood | 0.650 x 1.940 x 0.040 | 660 |
| door_hollow_w09 | wood | 0.800 x 1.940 x 0.040 | 44 |
| door_sixpanel_w09 | wood | 0.800 x 1.940 x 0.040 | 660 |

Suggested item recipes

| item | category / mount / kind | parts (piece @ x,y,z) | size x y z | tris | dated |
|---|---|---|---|---|---|
| door_hollow_075 | door / doorway / hinged | door_hollow_w075 @ 0.000, 0.010, 0.000<br>door_hinges_brass @ -0.305, 0.215, -0.027<br>door_knob_brass @ 0.260, 0.878, 0.000 | 0.650 x 1.940 x 0.185 | 644 | yes |
| door_sixpanel_075 | door / doorway / hinged | door_sixpanel_w075 @ 0.000, 0.010, 0.000<br>door_hinges_brass @ -0.305, 0.215, -0.027<br>door_knob_brass @ 0.260, 0.878, 0.000 | 0.650 x 1.940 x 0.185 | 1260 | no |
| door_hollow_09 | door / doorway / hinged | door_hollow_w09 @ 0.000, 0.010, 0.000<br>door_hinges_brass @ -0.380, 0.215, -0.027<br>door_knob_brass @ 0.335, 0.878, 0.000 | 0.800 x 1.940 x 0.185 | 644 | yes |
| door_sixpanel_09 | door / doorway / hinged | door_sixpanel_w09 @ 0.000, 0.010, 0.000<br>door_hinges_brass @ -0.380, 0.215, -0.027<br>door_knob_brass @ 0.335, 0.878, 0.000 | 0.800 x 1.940 x 0.185 | 1260 | no |

## Notes for the Luau task

- Doors: slab width is the doorway minus 2 x CASING: 0.65 m (doorway 0.75) and 0.80 m (doorway 0.90); height 1.94 m, slab bottom at y 0.01, so it ends 0.01 under the head casing. Thickness 0.04 for both styles. Hinge pin axis is x = -width/2, z = 0 (hinge on the -x side seen from the front); rotate the door about that axis for half open. Knob is on +x, 0.065 from the free edge, 0.91 m up, projects 0.07 each side, so the door item is 0.185 deep (wall is 0.15). Hollow core and six panel use the `wood` slot; the white look is a swatch with `wood` set to white (#EDEAE0) like the sofa swatches do. A sliding recipe drops the hinge and knob parts and adds its own.
- Hollow core = dated start door, six panel = sold; `dated` flags in items.json follow that. Beds, dresser and nightstand are all dated start items.
- Bed: mattress top at 0.60 m; the item footprint is 1.75 x 2.20 (queen) and 1.22 x 2.20 (twin), so the twin fits the 3.0 m wide bedrooms with a nightstand either side. Queen has 6 parts (the cap); do not add a part.
- Dresser pulls piece holds all six pulls; nightstand has its own single pull piece. Drawers are one mesh (fronts only, no drawer boxes, nothing opens).
- Washer and dryer footprints 0.69 x 0.70 (dryer 0.75 deep with its door). Their `dials` use the `metal` slot so the almond swatch colours them almond.
- Closet shelf is a wall item: back at +z, origin at the rod bottom, deck 0.215 above the rod centre. Mount it so the deck is about 1.75 m up (origin y 1.52). 1.2 m wide only; a 0.9 or 1.8 m variant is one more width in `art/closet/pieces.py`.
- Not built, as asked: casing, beam, post, column pieces. Nothing registered in Pieces.luau or catalog data; `art/out/pieces.json` untouched.
- The upload script (task 13) hashes FBX bytes (ledger 7b); every export here is new, so all pieces are new uploads.
- Concerns: part cap reading. I took 'one per material' as at most 6 parts, not strictly one mesh per slot (the queen bed has three wood parts, two pillow parts using the same mesh). If the recipe wants one mesh per slot, the three wood bed pieces need merging, which loses the shared-width reuse.
