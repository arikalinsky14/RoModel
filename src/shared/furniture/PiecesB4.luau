--!strict
-- Furniture batch 4 pieces (docs/plans/furniture-b4.md): textiles, builtins and patio families.
-- Sizes come from art/out/<family>/items.json. Recipes place parts by `at`, so no sockets.
-- Patio pieces are registered so they upload; no patio item is in the catalog yet (no deck room).
-- The fireplace flame keeps its own `glow` finish slot (no Neon material is allowed).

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
	-- textiles
	p("textiles", "throw_fold", "decor", v(0.4481, 0.0487, 0.25), "fabric", 250),
	p("textiles", "throw_pillow_flat", "decor", v(0.4326, 0.4209, 0.2304), "fabric", 150),
	p("textiles", "throw_pillow_lean", "decor", v(0.4326, 0.4209, 0.2304), "fabric", 150),
	p("textiles", "curtain_rod_160", "fixture", v(1.5985, 0.06, 0.06), "metal", 300),
	p("textiles", "curtain_panels_160", "decor", v(1.51, 2.252, 0.0781), "fabric", 700),
	p("textiles", "curtain_rod_240", "fixture", v(2.3985, 0.06, 0.06), "metal", 350),
	p("textiles", "curtain_panels_240", "decor", v(2.31, 2.252, 0.0781), "fabric", 1000),
	-- builtins
	p("builtins", "bi_bookcase_body", "frame", v(1.8, 2.35, 0.4), "paint", 1600),
	p("builtins", "bi_bookcase_pulls", "fixture", v(0.9845, 0.14, 0.01), "metal", 150),
	p("builtins", "bi_bookcase_books", "decor", v(1.71, 1.316, 0.18), "fabric", 500),
	p("builtins", "bi_fire_surround", "frame", v(1.5, 1.25, 0.4), "stone", 1500),
	p("builtins", "bi_fire_firebox", "fixture", v(0.96, 0.74, 0.295), "knob", 300),
	p("builtins", "bi_fire_logs", "decor", v(0.56, 0.1598, 0.18), "wood", 150),
	p("builtins", "bi_fire_flame", "lamp", v(0.427, 0.3, 0.135), "glow", 200),
	-- patio
	p("patio", "pt_chair_frame", "frame", v(0.7, 0.8, 0.75), "wood", 400),
	p("patio", "pt_chair_cushions", "cushion", v(0.56, 0.47, 0.6995), "fabric", 250),
	p("patio", "pt_pit_body", "frame", v(0.9, 0.5, 0.9), "paint", 600),
	p("patio", "pt_pit_ring", "fixture", v(0.53, 0.105, 0.53), "metal", 250),
	p("patio", "pt_pit_flame", "lamp", v(0.4, 0.12, 0.4), "glow", 150),
	p("patio", "pt_side_table", "frame", v(0.45, 0.5, 0.45), "metal", 300),
}

return list
