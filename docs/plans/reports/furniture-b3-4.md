# Furniture b3, group 4: smalls

Family `smalls`, script `art/smalls/pieces.py`, preview `art/smalls/preview.py`. Exports in `art/out/smalls/` (FBX per piece plus items.json). Status: done, 1 render round plus close-ups, no fixes needed after render (earlier fixes before render: Catmull-Rom y overshoot clamped so vases sit at y 0, vase set centred, plates cluster shifted to y 0).

Render: `art/out/smalls/preview.png` (Cycles CPU 16 samples, 800 x 600; EEVEE/Workbench unavailable on EGL here). Close-ups not committed (rendered to /tmp via the 4th preview arg). Tank glass and water are made see-through in the preview only.

## Items

| item | mount | tris | parts | footprint x y z |
|---|---|---|---|---|
| bench_shoe | floor | 872 | 2 | 0.900 x 0.450 x 0.350 |
| hooks_wall_coat | wall | 1112 | 2 | 0.820 x 0.158 x 0.120 |
| vase_set | floor | 2040 | 3 | 0.341 x 0.300 x 0.281 |
| plates_wall | wall | 1680 | 2 | 0.680 x 0.435 x 0.025 |
| hamper_laundry | floor | 2400 | 3 | 0.520 x 0.681 x 0.474 |
| fish_tank | floor | 1104 | 6 | 0.500 x 0.300 x 0.260 |

## Pieces (triangles)

- sm_shoe_wood (wood): 764
- sm_shoe_shelf (paint): 108
- sm_hooks_wood (wood): 216
- sm_hooks_metal (metal): 896
- sm_vase_a (paint): 760
- sm_vase_b (stone): 680
- sm_vase_c (porcelain): 600
- sm_plates (paint): 1200
- sm_plate_inlay (linen): 480
- sm_hamper_body (wood): 1728
- sm_hamper_lid (wood): 288
- sm_hamper_trim (knob): 384
- sm_tank_glass (glass): 176
- sm_tank_frame (knob): 284
- sm_tank_water (water): 44
- sm_tank_gravel (rock): 348
- sm_tank_plants (leaf): 180
- sm_tank_fish (paint): 72

## Recipe offsets (item frame, base centre; footprint bounds are centred on the origin in x and z)

- bench_shoe bounds min [-0.45, 0.0, -0.175] max [0.45, 0.45, 0.175]
  - sm_shoe_wood at (0.0000, 0.0000, 0.0000)
  - sm_shoe_shelf at (0.0000, 0.1480, 0.0000)
- hooks_wall_coat bounds min [-0.41, 0.0, -0.06] max [0.41, 0.158, 0.06]
  - sm_hooks_wood at (0.0000, 0.0000, 0.0000)
  - sm_hooks_metal at (0.0000, 0.0540, -0.0057)
- vase_set bounds min [-0.1703, 0.0, -0.1407] max [0.1702, 0.3, 0.1408]
  - sm_vase_a at (-0.0978, 0.0000, 0.0683)
  - sm_vase_b at (0.0822, 0.0000, 0.0383)
  - sm_vase_c at (-0.0278, 0.0000, -0.0867)
- plates_wall bounds min [-0.34, -0.0, -0.0125] max [0.34, 0.435, 0.0125]
  - sm_plates at (0.0000, -0.0000, 0.0000)
  - sm_plate_inlay at (-0.0029, 0.0493, 0.0020)
- hamper_laundry bounds min [-0.26, 0.0, -0.237] max [0.26, 0.6806, 0.237]
  - sm_hamper_body at (0.0000, 0.0000, 0.0000)
  - sm_hamper_lid at (0.0000, 0.5800, 0.0000)
  - sm_hamper_trim at (0.0000, 0.4350, 0.0000)
- fish_tank bounds min [-0.25, 0.0, -0.13] max [0.25, 0.3, 0.13]
  - sm_tank_glass at (0.0000, 0.0160, 0.0000)
  - sm_tank_frame at (0.0000, 0.0000, 0.0000)
  - sm_tank_water at (0.0000, 0.0440, 0.0000)
  - sm_tank_gravel at (0.0000, 0.0160, 0.0000)
  - sm_tank_plants at (0.0000, 0.0400, 0.0150)
  - sm_tank_fish at (0.0465, 0.1300, -0.0055)

## Notes and concerns

- Wall items: hooks_wall_coat height 0.158 (mountHeight at most 2.2), plates_wall height 0.435 (mountHeight at most 1.9). Origin bottom centre, wall at +z, back flush with footprint edge.
- Local slots added in pieces.py (not in kit): stone, porcelain (vase b, c), water, leaf, rock (gravel); knob and glass defaults overridden. Registering needs these slot names and a Transparency choice for tank glass and water.
- fish_tank uses 6 parts (the cap); all other items 2 or 3.
- Hamper is round with ridged weave; reads as ribbed basket rather than true weave (kept subtle on purpose). Handles stick out to 0.52 wide.
- vase_set has three different slots so looks can be multi-colour; vase tops are shallow closed recesses.
- Shoe bench dark gaps between slats are real 12.5 mm gaps.
