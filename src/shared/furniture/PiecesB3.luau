--!strict
-- Furniture batch 3 pieces (docs/plans/furniture-b3.md): sofa2, beds2, cabinets2 and smalls families.
-- Sizes come from art/out/<family>/items.json. Recipes place parts by `at`, so no sockets.
-- Art slots are kept as is: velvet, water, rock, accent and trim are their own finish slots.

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
	-- sofa2
	p("sofa2", "sf_sec_body", "frame", v(2.6, 0.6, 1.9), "fabric", 1000),
	p("sofa2", "sf_sec_seat", "cushion", v(2.4, 0.14, 1.505), "fabric", 500),
	p("sofa2", "sf_sec_back", "cushion", v(2.4, 0.38, 0.2553), "fabric", 450),
	p("sofa2", "sf_sec_legs", "leg", v(2.42, 0.15, 1.72), "wood", 150),
	p("sofa2", "sf_ychair_frame", "frame", v(0.455, 0.88, 0.534), "wood", 500),
	p("sofa2", "sf_ychair_seat", "cushion", v(0.4, 0.06, 0.4), "fabric", 350),

	-- beds2
	p("beds2", "ub_frame", "frame", v(1.88, 1.16, 2.285), "velvet", 1700),
	p("beds2", "ub_legs", "leg", v(1.67, 0.15, 2.035), "wood", 150),
	p("beds2", "cn_frame", "frame", v(1.77, 2.0, 2.205), "wood", 1500),
	p("beds2", "cn_finials", "fixture", v(1.7671, 0.06, 2.2021), "metal", 300),
	p("beds2", "kd_frame", "frame", v(1.21, 0.9, 2.235), "paint", 500),
	p("beds2", "kd_legs", "leg", v(1.21, 0.16, 2.065), "wood", 80),
	p("beds2", "kd_knobs", "fixture", v(0.7266, 0.07, 0.0666), "knob", 60),

	-- cabinets2
	p("cabinets2", "cab2_hutch_body", "frame", v(1.0, 2.0, 0.422), "paint", 1300),
	p("cabinets2", "cab2_hutch_top", "frame", v(1.0, 0.035, 0.45), "wood", 250),
	p("cabinets2", "cab2_hutch_glass", "fixture", v(0.915, 0.925, 0.006), "glass", 450),
	p("cabinets2", "cab2_hutch_pulls", "fixture", v(0.112, 0.877, 0.0725), "metal", 150),
	p("cabinets2", "cab2_sink_basin", "fixture", v(0.56, 0.85, 0.45), "porcelain", 350),
	p("cabinets2", "cab2_sink_tap", "fixture", v(0.22, 0.1103, 0.1146), "metal", 150),
	p("cabinets2", "cab2_media_panel", "frame", v(1.8, 2.1, 0.033), "wood", 400),
	p("cabinets2", "cab2_media_console", "frame", v(1.8, 0.5, 0.42), "paint", 450),
	p("cabinets2", "cab2_media_pulls", "fixture", v(0.9995, 0.12, 0.01), "metal", 100),
	p("cabinets2", "cab2_tv_bezel", "fixture", v(1.3, 0.845, 0.2), "knob", 150),
	p("cabinets2", "cab2_tv_screen", "fixture", v(1.27, 0.73, 0.014), "glass", 200),
	p("cabinets2", "cab2_chair_seat", "cushion", v(0.5, 0.575, 0.5693), "fabric", 200),
	p("cabinets2", "cab2_chair_frame", "frame", v(0.5876, 0.617, 0.5588), "metal", 150),
	p("cabinets2", "cab2_chair_casters", "leg", v(0.6441, 0.083, 0.6158), "knob", 80),

	-- smalls
	p("smalls", "sm_shoe_wood", "frame", v(0.9, 0.45, 0.35), "wood", 250),
	p("smalls", "sm_shoe_shelf", "shelf", v(0.8, 0.022, 0.29), "trim", 80),
	p("smalls", "sm_hooks_wood", "frame", v(0.82, 0.158, 0.12), "wood", 80),
	p("smalls", "sm_hooks_metal", "fixture", v(0.5712, 0.0785, 0.0935), "metal", 100),
	p("smalls", "sm_vase_a", "decor", v(0.145, 0.3, 0.145), "paint", 120),
	p("smalls", "sm_vase_b", "decor", v(0.176, 0.222, 0.176), "stone", 120),
	p("smalls", "sm_vase_c", "decor", v(0.108, 0.15, 0.108), "porcelain", 120),
	p("smalls", "sm_plates", "decor", v(0.68, 0.435, 0.025), "paint", 600),
	p("smalls", "sm_plate_inlay", "decor", v(0.5698, 0.3335, 0.004), "linen", 300),
	p("smalls", "sm_hamper_body", "frame", v(0.466, 0.58, 0.466), "wood", 200),
	p("smalls", "sm_hamper_lid", "frame", v(0.474, 0.07, 0.474), "wood", 100),
	p("smalls", "sm_hamper_trim", "fixture", v(0.52, 0.2456, 0.09), "knob", 60),
	p("smalls", "sm_tank_glass", "decor", v(0.496, 0.276, 0.256), "glass", 350),
	p("smalls", "sm_tank_frame", "decor", v(0.5, 0.3, 0.26), "metal", 150),
	p("smalls", "sm_tank_water", "decor", v(0.486, 0.206, 0.246), "water", 100),
	p("smalls", "sm_tank_gravel", "decor", v(0.488, 0.07, 0.248), "rock", 50),
	p("smalls", "sm_tank_plants", "decor", v(0.428, 0.18, 0.1324), "leaf", 100),
	p("smalls", "sm_tank_fish", "decor", v(0.203, 0.076, 0.059), "accent", 100),
}

return list
