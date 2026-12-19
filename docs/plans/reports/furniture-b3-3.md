# Furniture b3 task 3: cabinets2

Status: done (not committed). Family `cabinets2`, script `art/cabinets2/pieces.py`, preview `art/cabinets2/preview.py`.
Render: `art/out/cabinets2/preview.png` (Workbench, 800x600; EEVEE not used, per the brief command). Close-up of sinks checked via CLOSE=1.
FBX and `items.json` in `art/out/cabinets2/`. Smooth option used on pulls, sink, tap, chair pieces (40 to 45 deg).

## Pieces (triangles, slot)
hutch: cab2_hutch_body 1164 paint, cab2_hutch_top 108 wood, cab2_hutch_glass 88 glass, cab2_hutch_pulls 352 metal.
sink: cab2_sink_basin 1408 porcelain (local slot), cab2_sink_tap 696 metal.
media: cab2_media_panel 748 wood, cab2_media_console 376 paint, cab2_media_pulls 176 metal, cab2_tv_bezel 372 knob, cab2_tv_screen 44 glass.
chair: cab2_chair_seat 376 fabric, cab2_chair_frame 452 metal, cab2_chair_casters 980 knob.

## Items (tris, parts, size, footprint centred, covers mesh)
- hutch_china 1712, 4 parts, 1.0 x 2.0 x 0.45. Offsets: body (0,0,0.014), top (0,0.9,0), glass (0,0.98,-0.135), pulls (0,0.58,-0.1812).
- sink_pedestal 2104, 2 parts, 0.56 x 0.96 x 0.45 (rim 0.85, tap top 0.96). Offsets: basin (0,0,0), tap (0,0.85,0.1547).
- tv_media_wall 1716, 5 parts, 1.8 x 2.1 x 0.45. Offsets: panel (0,0,0.2085), console (0,0,-0.015), pulls (0,0.19,-0.2135), bezel (0,0.49,0), screen (0,0.59,-0.006).
- chair_office 1808, 3 parts, 0.644 x 1.0 x 0.616. Offsets: seat (0,0.425,0.0055), frame (0,0.063,-0.0035), casters (0,0,0). Z shifted by -0.0291 so the footprint is centred.

Max triangles per item 2104. Offsets are from `art/out/cabinets2/items.json`; use those, not typed values.

## Render fixes
Round 1: hutch, sink and media wall exceeded their depth or height (pulls and crown stuck out); pulled fronts back and trimmed the crown. Round 2: widened the layout, spread chairs, added close-up; shifted the chair so its footprint is centred. 3 rounds not needed.

## Concerns
- Item category strings ("dining", "bath", "living", "office") are my guess; the registering task should set them. Chair category "office" may not exist.
- Slots `knob` (TV bezel, casters) and `porcelain` are used locally; knob here is dark (#2B2B2D) so the registrar should map it.
- Hutch upper glass is a thin 6 mm box; glass doors are not openable (cosmetic).
- Chair has no armrests. Seen from behind the back-support plate is visible (intended).
- Sink: hostsDecor not set (a tap is part of the mesh).
