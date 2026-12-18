# furniture-b3 group 1: sofa2

Status: done. Render: art/out/sofa2/preview.png (Workbench, EGL errors are harmless; 1 round, no fixes needed visually), close-up art/out/sofa2/preview_close.png.
Files: art/sofa2/pieces.py, art/sofa2/preview.py, art/out/sofa2/*.fbx, art/out/sofa2/items.json. Smooth shading (45 deg) on all curved fabric pieces and the chair frame (40).

## Pieces (m, x by y by z; slot; triangles)
| piece | slot | size | tris |
|---|---|---|---|
| sf_sec_body | fabric | 2.600 x 0.600 x 1.900 | 752 |
| sf_sec_seat | fabric | 2.400 x 0.140 x 1.505 | 564 |
| sf_sec_back | fabric | 2.400 x 0.380 x 0.255 | 564 |
| sf_sec_legs | wood | 2.420 x 0.150 x 1.720 | 72 |
| sf_ychair_frame | wood | 0.455 x 0.880 x 0.534 | 404 |
| sf_ychair_seat | fabric | 0.400 x 0.060 x 0.400 | 188 |

## Items (fronts at -z, origin base centre, footprint centred)
- sectional_corner: 1952 tris, 4 parts, 2.6 x 0.88 x 1.9, bounds x -1.3..1.3, z -0.95..0.95 (chaise on the left, reaches front; right arm; back along +z).
  Recipe: sf_sec_body (0, 0.14, 0); sf_sec_seat (-0.09, 0.40, -0.1975); sf_sec_back (-0.09, 0.50, 0.69); sf_sec_legs (0, 0, 0).
- chair_yback: 592 tris, 2 parts, 0.455 x 0.88 x 0.534, bounds x -0.2275..0.2275, z -0.267..0.267 (parts shifted by -0.0445 in z).
  Recipe: sf_ychair_frame (0, 0, 0); sf_ychair_seat (0, 0.40, -0.0445). Final offsets in items.json.
Max per item: 1952. Looks: sectional Oatmeal, Slate, Moss, Rust (fabric; wood walnut, oak or black); chair Cane, Sage, Ink.

## Concerns
- Weave on the chair seat is not modelled (plain fabric slot, flat colour); the open front of the chaise side has no arm by design.
- Chair seat height 0.46 and width 0.455 are small dining proportions; footprint may be tight against 0.5 grid choices.
- Sectional is not mirrorable in the recipe; a right-hand chaise would need a yaw or mirrored pieces.
