# furniture-b1 task 2: softseat

Status: done. Render: art/out/softseat/preview.png (Workbench fallback, 800 x 600; 3 rounds: missing sofas from an origin offset, then camera framing, then arc steps raised from 14 to 24 to remove visible facets).
Files: art/softseat/pieces.py, art/softseat/preview.py, art/out/softseat/*.fbx, art/out/softseat/items.json.

## Pieces (m, x by y by z) and triangles
| piece | slot | size | tris |
|---|---|---|---|
| curved_sofa_body | fabric | 2.386 x 0.650 x 0.998 | 1040 |
| curved_sofa_seat | fabric | 1.973 x 0.175 x 0.710 | 596 |
| curved_sofa_legs | wood | 1.689 x 0.170 x 0.592 | 112 |
| pouf_round | fabric | 0.500 x 0.400 x 0.500 | 440 |

## Items
- sofa_curved: 1748 tris, 3 parts, 2.386 x 0.800 x 0.998. Seat top 0.47, back 0.80, front at -z.
  Recipe (base centre offsets, item frame, from items.json): curved_sofa_body (0, 0.15, 0.0009), curved_sofa_seat (0, 0.295, -0.1051), curved_sofa_legs (0, 0, -0.0355).
- pouf_round: 440 tris, 1 part, 0.5 x 0.4 x 0.5. Recipe: pouf_round (0, 0, 0).
- Looks: Cream #E6DCC3, Rust #B4552D, Olive #6B6B35, Charcoal #3C3E42 on fabric; legs walnut #6B4528 (cream, rust) or oak #C98E4B (olive, charcoal).

## Concerns
- Sofa is 2.39 wide (brief about 2.3) and 1.0 deep, from the arc; the item bounding box is a rectangle, so the empty space in front of the ends is claimed.
- Sofa pieces keep an arc-centre-free frame (re-centred), so a bounding-box check treats it as a plain box.
- Seat cushion and body share the fabric slot, so they always match colour.
- Legs are mostly hidden under the body in the render; they are 0.17 tall tapered pegs.
- Preview via Workbench, not EEVEE (software GL).
