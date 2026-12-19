# Furniture b2 group 3: benches

Render: art/out/benches/preview.png (Workbench fallback, 800x600; EEVEE/EGL unavailable). One round, no fixes needed beyond removing a duplicated tray box and correcting cart expect size.

## Pieces (size x,y,z m; slot; tris)
- bch_dining_wood: 1.400 x 0.450 x 0.350, wood, 156
- bch_dining_metal: 1.274 x 0.147 x 0.294, metal, 180
- bch_bed_frame: 1.260 x 0.360 x 0.360, wood, 156
- bch_bed_pad: 1.300 x 0.120 x 0.400, fabric, 188
- bch_bed_caps: 1.231 x 0.030 x 0.351, metal, 48
- bch_console_wood: 1.100 x 0.800 x 0.350, wood, 308
- bch_console_metal: 1.047 x 0.233 x 0.317, metal, 92
- bch_cart_frame: 0.720 x 0.852 x 0.400, metal, 772
- bch_cart_tray: 0.680 x 0.030 x 0.360, wood, 108
- bch_cart_glass: 0.680 x 0.012 x 0.360, glass, 44
- bch_cart_wheels: 0.745 x 0.117 x 0.120, knob, 104

## Items (size, tris, recipe offsets = base centre in item frame, footprint centred on origin)
- bench_dining: 1.400 x 0.450 x 0.350, 336 tris, 2 parts, bounds [-0.7, 0.0, -0.175]..[0.7, 0.45, 0.175]
    - bch_dining_wood (wood) at 0.0000, 0.0000, 0.0000
    - bch_dining_metal (metal) at 0.0000, 0.0000, 0.0000
    looks: Oak black {"wood": "#D8C3A0", "metal": "#1F1F20"}; Walnut brass {"wood": "#6B4A33", "metal": "#B08D3A"}; Black brass {"wood": "#1F1F20", "metal": "#B08D3A"}
- bench_bed_end: 1.300 x 0.480 x 0.400, 392 tris, 3 parts, bounds [-0.65, 0.0, -0.2]..[0.65, 0.48, 0.2]
    - bch_bed_frame (wood) at 0.0000, 0.0000, 0.0000
    - bch_bed_pad (fabric) at 0.0000, 0.3600, 0.0000
    - bch_bed_caps (metal) at 0.0000, 0.0000, 0.0000
    looks: Oatmeal oak {"wood": "#D8C3A0", "fabric": "#D9CDB4", "metal": "#B08D3A"}; Charcoal walnut {"wood": "#6B4A33", "fabric": "#3E4247", "metal": "#B08D3A"}; Navy black {"wood": "#1F1F20", "fabric": "#243252", "metal": "#B08D3A"}
- console_entry: 1.100 x 0.800 x 0.350, 400 tris, 2 parts, bounds [-0.55, 0.0, -0.175]..[0.55, 0.8, 0.175]
    - bch_console_wood (wood) at 0.0000, 0.0000, 0.0000
    - bch_console_metal (metal) at 0.0000, 0.0000, 0.0000
    looks: Walnut brass {"wood": "#6B4A33", "metal": "#B08D3A"}; Oak black {"wood": "#D8C3A0", "metal": "#1F1F20"}; Black brass {"wood": "#1F1F20", "metal": "#B08D3A"}
- bar_cart: 0.745 x 0.852 x 0.448, 1028 tris, 4 parts, bounds [-0.3725, 0.0, -0.2]..[0.3725, 0.852, 0.248]
    - bch_cart_frame (metal) at 0.0000, 0.0000, 0.0000
    - bch_cart_tray (wood) at 0.0000, 0.1775, 0.0000
    - bch_cart_glass (glass) at 0.0000, 0.7080, 0.0000
    - bch_cart_wheels (knob) at 0.0000, 0.0015, 0.1880
    looks: Brass walnut {"metal": "#B08D3A", "wood": "#6B4A33", "glass": "#8FA3AD", "knob": "#1F1F20"}; Black oak {"metal": "#1F1F20", "wood": "#D8C3A0", "glass": "#8FA3AD", "knob": "#1F1F20"}; Brass black {"metal": "#B08D3A", "wood": "#1F1F20", "glass": "#8FA3AD", "knob": "#1F1F20"}

## Concerns
- Bar cart footprint is 0.745 x 0.448 (wheels stick out 0.024 at the back beyond the 0.4 frame) so size differs from brief 0.8 x 0.45 slightly; items.json bounds are exact.
- Cart wheels are small in the sheet; bar cart has 1028 tris, frame is the bulk.
- Look names two words. Piece ids prefixed bch_. needs-ari: import FBX files in art/out/benches/.
