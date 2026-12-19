# furniture-b1 task 3: island family

Status: done. Render: art/out/island/preview.png (Workbench fallback, 800 x 600, 2 rounds; round 1 camera too low and
stools hidden, round 2 raised). Round 0 fix: top slab was drawn at y 0, moved to y 0.86; size expectations updated.
Script: art/island/pieces.py, preview.py. FBX and items.json: art/out/island/. Family "island". Slot "stone" added at
runtime in pieces.py (KIT.HEX / KIT.SURF), art/common untouched.

## Pieces (m, x by y by z) and triangles
| piece | slot | size | tris |
|---|---|---|---|
| island_base | paint | 1.200 x 0.860 x 0.778 | 924 |
| island_top | stone | 1.300 x 0.040 x 1.050 | 108 |
| island_pulls | metal | 0.102 x 0.140 x 0.034 | 264 |
| stool_frame | wood | 0.472 x 0.880 x 0.472 | 560 |
| stool_seat | fabric | 0.386 x 0.074 x 0.386 | 200 |
| hood_body | steel | 0.760 x 1.000 x 0.505 | 176 |

## Items
| item | parts | tris | size |
|---|---|---|---|
| kitchen_island | 3 | 1296 | 1.300 x 0.900 x 1.072 |
| counter_stool | 2 | 760 | 0.472 x 0.880 x 0.472 |
| range_hood | 1 | 176 | 0.760 x 1.000 x 0.505 |

## Suggested recipes (offsets are generated; read them from art/out/island/items.json)
- kitchen_island (category kitchen, hostsDecor): island_base + island_top + island_pulls, no manual offsets (the kit keeps natural
  positions; top at y 0.86..0.90, base centred 0.12 m toward -z of the top so the overhang is on +z). Looks: white / white stone,
  sage / black stone, navy / white stone, walnut / black stone (brass pulls, matte black on sage).
- counter_stool: stool_frame + stool_seat, no manual offsets. Seat top 0.65. Looks: walnut + oatmeal, white oak + sage, black + navy.
- range_hood: hood_body alone. Wall item, back at +z, origin bottom centre; preview mounts bottom at 1.55 m (brief says about 1.65).
  Looks: stainless, matte black, white.

## Concerns
- Brief says island base "1.2 x 0.9": read as width x height to top (0.9). Base depth chosen 0.75 so the 1.05 top gives a 0.27 m seat
  overhang. Pulls protrude 0.022 m past the top front, so the item is 1.072 deep.
- Hood is a closed solid underneath (no hollow mouth) to save triangles; fine from below only if the camera never looks up into it.
- Stool back rail is flat, not curved. Two back rails.
- Placement socket under the island overhang for stools is for the registration task; stool centre about 0.6 m behind the island centre.
- Preview used Workbench (EEVEE not run); no Cycles final.
