--!strict
local T = require("../T")
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Catalog = require("../../src/shared/furniture/Catalog")
local Pieces = require("../../src/shared/furniture/Pieces")
local Recipe = require("../../src/shared/furniture/Recipe")

local MAX_PARTS = 6
local WALL_HEIGHT = 2.4
local ITEMS = {
	"barrel_chair",
	"daybed",
	"lamp_tripod_floor",
	"lamp_mushroom_table",
	"scroll_wall_tall",
	"bench_dining",
	"bench_bed_end",
	"console_entry",
	"bar_cart",
	"wardrobe_two_door",
	"shelf_wall_open",
	"plant_stand_tiered",
}
-- Price tiers from furniture-b2.md: 1 under 800, 2 from 800 to 2,000, 3 over 2,000.
local TIER: { [string]: number } = {
	daybed = 2,
	barrel_chair = 2,
	lamp_tripod_floor = 2,
	lamp_mushroom_table = 1,
	scroll_wall_tall = 1,
	bench_dining = 1,
	bench_bed_end = 1,
	console_entry = 2,
	bar_cart = 2,
	wardrobe_two_door = 2,
	shelf_wall_open = 1,
	plant_stand_tiered = 1,
}

local dumped: { [string]: boolean } = {}
local decoded = serde.decode("json", fs.readFile("art/out/pieces.json"))
for _, p in decoded.pieces do
	dumped[p.id] = true
end

return function(t: T.Api)
	t.test("furniture batch 2 items resolve, stay in the part cap and use real pieces", function()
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
			for _, sw in item.swatches do
				t.ok(#string.split(sw.name, " ") <= 2, id .. " swatch name " .. sw.name)
			end
			for _, part in item.parts do
				t.ok(Pieces.byId[part.piece] ~= nil, id .. " piece " .. part.piece)
				t.ok(dumped[part.piece] == true, id .. " not in pieces.json: " .. part.piece)
			end
			local r = Recipe.resolve(item)
			local tier = if r.price < 800 then 1 elseif r.price <= 2000 then 2 else 3
			t.eq(tier, TIER[id], id .. " price " .. r.price)
			-- Every part box sits inside the footprint, which is centred on the origin.
			for i, part in r.parts do
				local hx, hz = part.size.x / 2, part.size.z / 2
				local fx, fz = r.footprint.x / 2 + 1e-3, r.footprint.z / 2 + 1e-3
				t.ok(
					math.abs(part.offset.x) + hx <= fx and math.abs(part.offset.z) + hz <= fz,
					id .. " part " .. i .. " outside footprint"
				)
			end
		end
	end)

	t.test("batch 2 mounts, hosts and lights", function()
		t.eq(Catalog.byId.scroll_wall_tall.mount, "wall")
		t.eq(Catalog.byId.shelf_wall_open.mount, "wall")
		t.eq(Catalog.byId.lamp_mushroom_table.mount, "surface")
		t.eq(Catalog.byId.lamp_tripod_floor.light ~= nil, true)
		t.eq(Catalog.byId.console_entry.hostsDecor, true)
		t.eq(Catalog.byId.bar_cart.hostsDecor, true)
		for _, id in { "scroll_wall_tall", "shelf_wall_open" } do
			local info = Recipe.mountInfo(id)
			t.ok(info ~= nil and info.mountHeight + info.height <= WALL_HEIGHT + 1e-6, id .. " fits the wall")
		end
	end)
end
