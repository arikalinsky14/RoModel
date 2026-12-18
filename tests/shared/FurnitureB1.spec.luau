--!strict
local T = require("../T")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Catalog = require("../../src/shared/furniture/Catalog")
local Pieces = require("../../src/shared/furniture/Pieces")
local Recipe = require("../../src/shared/furniture/Recipe")

local MAX_PARTS = 6
local ITEMS = {
	"bed_platform_queen",
	"nightstand_modern",
	"desk_writing",
	"sofa_curved",
	"pouf_round",
	"kitchen_island",
	"counter_stool",
	"range_hood",
	"spa_tub",
	"spa_shower",
	"lamp_lantern_floor",
	"mirror_arch_floor",
	"gallery_set_five",
	"credenza_slatted",
}
-- Price tiers from ui-research: 1 under 800, 2 from 800 to 2,000, 3 over 2,000.
local TIER: { [string]: number } = {
	bed_platform_queen = 3,
	sofa_curved = 3,
	kitchen_island = 3,
	spa_tub = 3,
	spa_shower = 3,
	desk_writing = 2,
	credenza_slatted = 2,
	mirror_arch_floor = 2,
	lamp_lantern_floor = 2,
	gallery_set_five = 2,
	range_hood = 2,
	pouf_round = 1,
	counter_stool = 1,
	nightstand_modern = 1,
}

local dumped: { [string]: boolean } = {}
local decoded = serde.decode("json", fs.readFile("art/out/pieces.json"))
for _, p in decoded.pieces do
	dumped[p.id] = true
end

return function(t: T.Api)
	t.test("furniture batch 1 items resolve, stay in the part cap and use real pieces", function()
		for _, id in ITEMS do
			local item = Catalog.byId[id]
			t.ok(item ~= nil, id)
			if item == nil then
				continue
			end
			t.ok(item.dated ~= true, id .. " is sold")
			t.ok(#item.parts <= MAX_PARTS, id .. " parts")
			t.ok(#item.swatches >= 2 and #item.swatches <= 4, id .. " swatches")
			t.eq(Recipe.validate(item), {}, id)
			for _, part in item.parts do
				t.ok(Pieces.byId[part.piece] ~= nil, id .. " piece " .. part.piece)
				t.ok(dumped[part.piece] == true, id .. " not in pieces.json: " .. part.piece)
			end
			local r = Recipe.resolve(item)
			local tier = if r.price < 800 then 1 elseif r.price <= 2000 then 2 else 3
			t.eq(tier, TIER[id], id .. " price " .. r.price)
		end
	end)

	t.test("batch 1 mounts and lights", function()
		t.eq(Catalog.byId.range_hood.mount, "wall")
		t.eq(Catalog.byId.range_hood.mountHeight, 1.65)
		t.eq(Catalog.byId.gallery_set_five.mount, "wall")
		t.eq(Catalog.byId.lamp_lantern_floor.light ~= nil, true)
		t.eq(Catalog.byId.kitchen_island.hostsDecor, true)
	end)
end
