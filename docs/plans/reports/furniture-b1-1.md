# furniture-b1 task 1: bedset

Status: done. Render: art/out/bedset/preview.png (Workbench, 800 x 600, one round, no fixes needed; EEVEE not used because cloud GL is software).
Files: art/bedset/pieces.py, art/bedset/preview.py, art/out/bedset/*.fbx, art/out/bedset/items.json.

## Pieces (m, x by y by z; triangles)
| piece | slot | size | tris |
|---|---|---|---|
| bs_bed_frame | wood | 1.72 x 0.28 x 2.10 | 200 |
| bs_bed_headboard | wood | 1.78 x 0.92 x 0.091 | 416 |
| bs_night_case | wood | 0.50 x 0.55 x 0.40 | 464 |
| bs_pull_bar | metal | 0.12 x 0.014 x 0.024 | 132 |
| bs_desk_case | wood | 1.20 x 0.75 x 0.60 | 376 |

## Items and recipes (offsets are part base centres in the item frame, y = bottom of the part)
- bed_platform_queen (616 new tris, plus bedding and pillows from bedroom, 5 parts, 1.78 x 0.92 x 2.17):
  bs_bed_frame (0, 0, 0.01); bs_bed_headboard (0, 0, 1.0845); bed_bedding_queen (0, 0.28, -0.0025);
  bed_pillow (-0.37, 0.605, 0.83); bed_pillow (0.37, 0.605, 0.83). Head at +z. Bedding and pillow triangles
  are from family bedroom (add them to the item total when registering; check the 3,000 cap there).
  items.json lists it as bed_platform_frame_only (new pieces only).
- nightstand_modern (596 tris, 2 parts, 0.50 x 0.55 x 0.418): bs_night_case (0, 0, 0); bs_pull_bar (0, 0.423, -0.206).
- desk_writing (508 tris, 2 parts, 1.20 x 0.75 x 0.60): bs_desk_case (0, 0, 0); bs_pull_bar (0, 0.6655, -0.267).
  bs_pull_bar is shared by both items.
Max per item: 616 (bed new pieces only). Fronts at -z, origin base centre.
Suggested looks: White oak wood #D8C3A0 / pull #202020; Walnut #5E3F2C / #202020; Matte black wood #2B2B2B / pull brass #B9A27A.

## Concerns
- Bedding queen uses the wood-agnostic fabric slot; the bed frame wood slot is the only paintable one in new pieces.
- The nightstand z is 0.418 because the pull stands 0.018 proud of the drawer front.
- bed_bedding_queen and bed_pillow are borrowed only in preview.py, not exported here.
