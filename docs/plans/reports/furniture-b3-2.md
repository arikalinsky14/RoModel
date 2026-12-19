# furniture-b3 group 2: beds2

Status: done. Render: art/out/beds2/preview.png (contact sheet), art/out/beds2/closeup.png.
Workbench engine (EGL errors in the container, so EEVEE unavailable). Not committed.

Run: `bash scripts/blender.sh --background --python art/beds2/pieces.py -- art/out`
Preview: `bash scripts/blender.sh --background --python art/beds2/preview.py -- art/out/beds2/preview.png 800 workbench [close]`

## Pieces (new, family beds2; triangles)
ub_frame 756 (slot velvet, local), ub_legs 48 (wood), cn_frame 968 (wood), cn_finials 256 (metal),
kd_frame 812 (paint), kd_legs 48 (wood), kd_knobs 128 (knob).
Local slot `velvet` (upholstery, added in pieces.py via KIT.HEX/SURF). Needs a `velvet` finish in the catalog
swatches (fabric/linen finish like the bedding), or switch the slot to fabric.

## Items (total triangles including reused bedding/pillows, parts)
- bed_upholstered_queen: 804 + 1408 = 2212 tris, 5 parts, footprint 1.88 x 2.285 (x z), height 1.30
- bed_canopy_queen: 1224 + 1408 = 2632 tris, 5 parts, footprint 1.77 x 2.205, height 2.06
- bed_kids_twin: 988 + 1036 = 2024 tris, 5 parts, footprint 1.21 x 2.235, height 1.095

Reused (bedroom family): queen bedding 1192, twin bedding 928, pillow 108 each.

## Recipe offsets (footprint centred on origin, head at +z flush with footprint edge)
bed_upholstered_queen (footprint x 1.88, z 2.285):
- ub_frame (0, 0.14, 0), ub_legs (0, 0, -0.06)
- bed_bedding_queen (0, 0.28, -0.055); bed_pillow (-0.37, 0.605, 0.7775), (0.37, 0.605, 0.7775)

bed_canopy_queen (footprint x 1.77, z 2.205):
- cn_frame (0, 0, 0), cn_finials (0, 2.0, 0)
- bed_bedding_queen (0, 0.28, -0.015); bed_pillow (+-0.37, 0.605, 0.8175)

bed_kids_twin (footprint x 1.21, z 2.235):
- kd_frame (0, 0.15, 0), kd_legs (0, 0, -0.035), kd_knobs (0, 1.025, 1.0825)
- bed_bedding_twin (0, 0.28, -0.03); bed_pillow (0, 0.605, 0.8025)

Offsets are the existing bed offsets (bedding z -0.0025, pillows z 0.83) plus the centring shift
(-0.0525, -0.0125, -0.0275). Exact values are in art/out/beds2/items.json (new pieces only; items there
list new pieces, like family bedset) and the reused offsets are produced by `reused()` in pieces.py.

## Render rounds
Round 1: all three read well. Fix: kids twin knobs floated beside the rounded corners, moved onto the flat top
(x +-0.33, y 1.06); canopy finial balls made as wide as the posts so the footprint is not widened.
Round 2: re-rendered and close-up checked (upholstered bed: panel seams, pillows clear of the headboard).

## Concerns
- Item part counts are 5 (max 6). Fabric of upholstered frame uses new slot velvet, see above.
- Canopy bed is mostly thin posts and rails: the 0.05 to 0.06 m members are about 0.2 studs; check they render on phone.
- Mattress rails on the upholstered bed have inner faces 1 cm from the bedding (0.81 vs 0.80), so the bedding
  spread is not clipped.
