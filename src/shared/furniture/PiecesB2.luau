--!strict
-- Furniture batch 2 pieces (docs/plans/furniture-b2.md): lounge, lamps2, benches and storage families.
-- Sizes come from art/out/<family>/items.json. Recipes place parts by `at`, so no sockets.

local Types = require("../Types")

type PieceDef = Types.PieceDef
type Vec3 = Types.Vec3

local function v(x: number, y: number, z: number): Vec3
	return { x = x, y = y, z = z }
end

local function p(family: string, id: string, kind: Types.PieceKind, size: Vec3, slot: string, price: number): PieceDef
	return { id = id, family = family, kind = kind, size = size, sockets = {}, slot = slot, price = price }
end

local list: { PieceDef } = {
	-- lounge
	p("lounge", "lg_barrel_shell", "frame", v(0.7484, 0.58, 0.725), "fabric", 500),
	p("lounge", "lg_barrel_cushion", "cushion", v(0.54, 0.12, 0.54), "fabric", 250),
	p("lounge", "lg_barrel_legs", "leg", v(0.53, 0.19, 0.53), "wood", 100),
	p("lounge", "lg_daybed_frame", "frame", v(2.14, 0.8, 1.06), "wood", 600),
	p("lounge", "lg_daybed_mattress", "cushion", v(2.0, 0.18, 1.0), "fabric", 450),
	p("lounge", "lg_daybed_pillows", "cushion", v(1.9417, 0.34, 0.95), "linen", 300),

	-- lamps2
	p("lamps2", "l2_tripod_legs", "leg", v(0.5496, 1.2, 0.48), "wood", 300),
	p("lamps2", "l2_tripod_hub", "fixture", v(0.12, 0.2, 0.12), "metal", 150),
	p("lamps2", "l2_tripod_shade", "lamp", v(0.5, 0.42, 0.5), "linen", 450),
	p("lamps2", "l2_mushroom_body", "lamp", v(0.28, 0.3, 0.28), "paint", 350),
	p("lamps2", "l2_scroll_rods", "frame", v(0.47, 1.2984, 0.032), "wood", 120),
	p("lamps2", "l2_scroll_finials", "fixture", v(0.514, 1.3, 0.032), "metal", 100),
	p("lamps2", "l2_scroll_print", "decor", v(0.43, 1.268, 0.006), "paint", 200),

	-- benches
	p("benches", "bch_dining_wood", "frame", v(1.4, 0.45, 0.35), "wood", 250),
	p("benches", "bch_dining_metal", "leg", v(1.274, 0.147, 0.294), "metal", 150),
	p("benches", "bch_bed_frame", "frame", v(1.26, 0.36, 0.36), "wood", 200),
	p("benches", "bch_bed_pad", "cushion", v(1.3, 0.12, 0.4), "fabric", 250),
	p("benches", "bch_bed_caps", "fixture", v(1.231, 0.03, 0.351), "metal", 80),
	p("benches", "bch_console_wood", "frame", v(1.1, 0.8, 0.35), "wood", 700),
	p("benches", "bch_console_metal", "fixture", v(1.047, 0.233, 0.317), "metal", 300),
	p("benches", "bch_cart_frame", "frame", v(0.72, 0.852, 0.4), "metal", 500),
	p("benches", "bch_cart_tray", "shelf", v(0.68, 0.03, 0.36), "wood", 150),
	p("benches", "bch_cart_glass", "top", v(0.68, 0.012, 0.36), "glass", 200),
	p("benches", "bch_cart_wheels", "fixture", v(0.745, 0.117, 0.12), "knob", 80),

	-- storage
	p("storage", "sto_wardrobe_case", "frame", v(1.0, 2.0, 0.58), "wood", 600),
	p("storage", "sto_wardrobe_doors", "fixture", v(0.994, 1.865, 0.0225), "paint", 450),
	p("storage", "sto_wardrobe_pulls", "fixture", v(0.114, 0.26, 0.02), "metal", 100),
	p("storage", "sto_shelf_boards", "shelf", v(0.9, 0.4, 0.22), "wood", 200),
	p("storage", "sto_shelf_brackets", "fixture", v(0.62, 0.55, 0.18), "metal", 150),
	p("storage", "sto_stand_wood", "frame", v(0.6, 0.62, 0.53), "wood", 200),
	p("storage", "sto_stand_pots", "decor", v(0.142, 0.51, 0.502), "paint", 150),
	p("storage", "sto_stand_soil", "decor", v(0.114, 0.422, 0.474), "knob", 30),
	p("storage", "sto_stand_leaves", "decor", v(0.3601, 0.6175, 0.6197), "leaf", 120),
}

return list
