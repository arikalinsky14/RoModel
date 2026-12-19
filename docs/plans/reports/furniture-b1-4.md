# furniture-b1 task 4: spa

Status: done. Family `spa`, files in `art/spa/` (pieces.py, preview.py), exports and `items.json` in `art/out/spa/`.
Not committed (controller commits). Render: `art/out/spa/preview.png` (Workbench, 800 x 600, 3 rounds not needed beyond 3 renders: layout and camera fixes only).

## Pieces (m, x by y by z) and triangles

| piece | slot | size | tris |
|---|---|---|---|
| spa_tub_body | porcelain | 1.700 x 0.600 x 0.800 | 1120 |
| spa_tub_filler | metal | 0.309 x 0.816 x 0.167 | 444 |
| spa_shower_tray | stone | 1.200 x 0.060 x 0.900 | 220 |
| spa_shower_glass | glass | 0.770 x 1.940 x 0.010 | 44 |
| spa_shower_frame | metal | 0.816 x 2.120 x 0.879 | 704 |

## Items (tris, size) and suggested recipes (offsets = piece base centre in the item frame, origin floor centre)

- spa_tub: 1564 tris, 1.874 x 0.816 x 0.800 (the filler adds 0.17 m at +x and 0.22 m height). Long axis x.
  - spa_tub_body (0, 0, 0); spa_tub_filler (0.869, 0, 0), spout reaches back over the rim toward -x.
  - Swatches: White and brass; White and matte black; Matte black and brass (porcelain #F4F2EC or #2B2B2E; metal #C9A13A or #1F1F21).
- spa_shower: 968 tris, 1.200 x 2.180 x 0.900. Back at +z against the wall, open side -z.
  - spa_shower_tray (0, 0, 0); spa_shower_glass (-0.2, 0.06, -0.42); spa_shower_frame (-0.192, 0.06, 0.0105).
  - Glass spans x -0.6 to 0.17 (about two thirds of width), gap on the +x side. Frame: top rail, edge posts, bottom channel, stabiliser bar to the wall, wall riser with rain head (0.3 m out, 0.3 m disc), valve lever.
  - Swatches: Warm stone and matte black (stone #B9B2A6); White and brass (stone #EDEAE2); Charcoal and chrome (stone #3D3D40, metal #C4C8CC). Glass #BFD6DD in all.

Parts per item: 2 and 3 (limit 6). Max triangles per item: 1564.

## Notes and concerns

- `porcelain` and `stone` are not in kit HEX/SURF defaults; pieces.py adds them locally (art/common untouched). The kit export writes slot names as given.
- Glass is opaque in the preview; the glass slot needs transparency (about 0.7) set in registration. The pale tint is for visibility.
- Tub is a flat-shaded 40-segment loft, rim is a rolled profile of 4 rings. Plinth is part of the porcelain piece.
- The shower frame's stabiliser bar and the riser sit at the wall edge, so wall placement must keep z=+0.45 flush. Item origin is the tray centre.
- Brief said tub 1.7 x 0.8: the body matches; item bounds include the filler (1.874 wide). Register item size from items.json or drop the filler part if footprint must be 1.7.
- Renders are Workbench; no EEVEE tried (software GL container).
