# furniture-b2 task 1: lounge

Status: done. Render: art/out/lounge/preview.png (Workbench fallback, 800 x 600, 1 round; one fix before it: barrel
chair depth was 0.735, cushion shifted forward to 0.75). Files: art/lounge/pieces.py, art/lounge/preview.py,
art/out/lounge/*.fbx, art/out/lounge/items.json. Sheet shows cream, rust, olive, charcoal fabric with walnut #5E3F2C and white oak #D8C3A0.

## Pieces (m, x by y by z; slot; triangles)
| piece | slot | size | tris |
|---|---|---|---|
| lg_barrel_shell | fabric | 0.748 x 0.580 x 0.725 | 548 |
| lg_barrel_cushion | fabric | 0.540 x 0.120 x 0.540 | 160 |
| lg_barrel_legs | wood | 0.530 x 0.190 x 0.530 | 48 |
| lg_daybed_frame | wood | 2.140 x 0.800 x 1.060 | 224 |
| lg_daybed_mattress | fabric | 2.000 x 0.180 x 1.000 | 108 |
| lg_daybed_pillows | linen | 1.942 x 0.340 x 0.950 | 420 |

## Items (3 parts each, fronts at -z, origin base centre, footprint centred)
- barrel_chair: 756 tris, 0.748 x 0.75 x 0.75. Recipe (base centre offsets): lg_barrel_shell (0, 0.17, 0.0125);
  lg_barrel_cushion (0, 0.30, -0.105); lg_barrel_legs (0, 0, 0).
- daybed: 752 tris, 2.14 x 0.80 x 1.06 (2.0 x 1.0 mattress, back and arms in the frame, back along +z).
  Recipe: lg_daybed_frame (0, 0, 0); lg_daybed_mattress (0, 0.30, -0.03); lg_daybed_pillows (0, 0.45, -0.03).
  Pillows piece = two bolsters plus one back pillow, all linen.
Max per item: 756. Looks: Cream, Rust, Olive, Charcoal fabric; wood alternates walnut and white oak; linen #EFE8D8.

## Concerns
- Preview is Workbench, so linen shows grey in the render; slot colour is #EFE8D8.
- Daybed footprint 2.14 x 1.06 claims the arm width beyond the 2.0 mattress.
- Barrel shell is open at the front, so the footprint corners ahead of the shell ends are empty.
- Render camera is wide, so details are small; no black faces or floating parts seen.
