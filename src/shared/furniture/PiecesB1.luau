--!strict
-- Furniture batch 1 pieces (docs/plans/furniture-b1.md): bedset, softseat, island, spa and accent families.
-- Sizes come from art/out/<family>/items.json. Recipes place parts by `at`, so no sockets.
-- bed_bedding_queen and bed_pillow are reused from family "bedroom" (see Pieces.luau).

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
	-- bedset
	p("bedset", "bs_bed_frame", "frame", v(1.72, 0.28, 2.10), "wood", 1100),
	p("bedset", "bs_bed_headboard", "frame", v(1.78, 0.92, 0.091), "wood", 650),
	p("bedset", "bs_night_case", "frame", v(0.50, 0.55, 0.40), "wood", 320),
	p("bedset", "bs_pull_bar", "fixture", v(0.12, 0.014, 0.024), "metal", 30),
	p("bedset", "bs_desk_case", "frame", v(1.20, 0.75, 0.60), "wood", 850),

	-- softseat
	p("softseat", "curved_sofa_body", "frame", v(2.386, 0.650, 0.998), "fabric", 1400),
	p("softseat", "curved_sofa_seat", "cushion", v(1.973, 0.175, 0.710), "fabric", 600),
	p("softseat", "curved_sofa_legs", "leg", v(1.689, 0.170, 0.592), "wood", 200),
	p("softseat", "pouf_round", "cushion", v(0.50, 0.40, 0.50), "fabric", 240),

	-- island
	p("island", "island_base", "frame", v(1.20, 0.86, 0.778), "paint", 1200),
	p("island", "island_top", "top", v(1.30, 0.04, 1.05), "stone", 900),
	p("island", "island_pulls", "fixture", v(0.102, 0.14, 0.034), "metal", 120),
	p("island", "stool_frame", "frame", v(0.472, 0.88, 0.472), "wood", 160),
	p("island", "stool_seat", "seat", v(0.386, 0.074, 0.386), "fabric", 90),
	p("island", "hood_body", "body", v(0.76, 1.00, 0.505), "steel", 900),

	-- spa
	p("spa", "spa_tub_body", "body", v(1.70, 0.60, 0.80), "porcelain", 1900),
	p("spa", "spa_tub_filler", "fixture", v(0.309, 0.816, 0.167), "metal", 400),
	p("spa", "spa_shower_tray", "body", v(1.20, 0.06, 0.90), "stone", 600),
	p("spa", "spa_shower_glass", "fixture", v(0.77, 1.94, 0.01), "glass", 700),
	p("spa", "spa_shower_frame", "fixture", v(0.816, 2.12, 0.879), "metal", 900),

	-- accent
	p("accent", "acc_lantern_stand", "frame", v(0.34, 1.00, 0.34), "metal", 250),
	p("accent", "acc_lantern_shade", "lamp", v(0.467, 0.45, 0.46), "linen", 600),
	p("accent", "acc_mirror_frame", "frame", v(0.70, 1.80, 0.562), "wood", 700),
	p("accent", "acc_mirror_glass", "fixture", v(0.626, 1.713, 0.008), "glass", 300),
	p("accent", "acc_gallery_frames", "decor", v(1.20, 0.80, 0.025), "wood", 600),
	p("accent", "acc_gallery_prints", "decor", v(1.162, 0.762, 0.004), "paint", 350),
	p("accent", "acc_credenza_case", "frame", v(1.60, 0.50, 0.45), "wood", 1000),
	p("accent", "acc_credenza_legs", "leg", v(1.486, 0.21, 0.356), "metal", 250),
}

return list
