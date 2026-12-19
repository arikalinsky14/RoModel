# Furniture b4 task 2: builtins

Status: done (3 render rounds, Workbench because EEVEE/EGL cannot run here). Not committed, per instructions.
Files: art/builtins/pieces.py, art/builtins/preview.py, art/out/builtins/*.fbx and items.json.
Render: art/out/builtins/preview.png (all five looks of both items), art/out/builtins/close.png (close-up).

## Pieces (triangles, slot)
bi_bookcase_body 1248 paint; bi_bookcase_pulls 368 metal (smooth 40); bi_bookcase_books 648 fabric (accent);
bi_fire_surround 720 stone; bi_fire_firebox 220 knob (dark); bi_fire_logs 156 wood (smooth 40);
bi_fire_flame 126 glow (smooth 50, local slot, hex #FF9A2E).
Local slots added in pieces.py only: stone, glow, knob override.

## Items (footprints centred, back at +z, footprint equals mesh bounds)
bookcase_wall: 2264 tris, 3 parts, 1.8 x 2.35 x 0.4, bounds x -0.9..0.9, z -0.2..0.2.
 offsets (x,y,z): body (0,0,0), pulls (0,0.7,-0.1945), books (0,0.955,0.088).
fireplace_mantel: 1222 tris, 4 parts, 1.5 x 1.25 x 0.4, bounds x -0.75..0.75, z -0.2..0.2.
 offsets: surround (0,0,0), firebox (0,0.045,0.0525), logs (0.02,0.0711,0.085), flame (0.005,0.185,0.085).
Offsets are in items.json; use that, do not retype.
Looks (5 each): White, Navy, Walnut, Stone grey, Brick red.

## Render fixes
Round 1: item bounds over 0.4 deep and 2.35 tall (crown, pulls, mantel, logs overhang) fixed to exact sizes.
Round 2: preview framing; fireplaces were hidden behind the partition, moved. Books got gaps.
Round 3: partition coplanar with firebox back (preview only), moved.

## Concerns
- Glow slot is emissive only in Roblox (Neon material on the flame part); preview shows plain orange.
- Books are plain boxes in partial rows, deliberately simple; at phone distance they read as spine clusters.
- Stone slot colours double as paint colours for the surround (white, navy, walnut, brick), so the catalog slot should map to SmoothPlastic or Concrete per look.
- Firebox back is a separate dark piece; the glow slot needs a registered default colour in the catalog task.
