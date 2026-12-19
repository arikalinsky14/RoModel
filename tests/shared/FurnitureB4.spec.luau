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
	"throw_blanket",
	"throw_pillow_pair",
	"curtains_160",
	"curtains_240",
	"bookcase_wall",
	"fireplace_mantel",
}
-- Price tiers from furniture-b4.md: 1 under 800, 2 from 800 to 2,000, 3 over 2,000.
local TIER: { [string]: number } = {
	throw_blanket = 1,
	throw_pillow_pair = 1,
	curtains_160 = 2,
	curtains_240 = 2,
	bookcase_wall = 3,
	fireplace_mantel = 3,
}
local PATIO_PIECES = {
	"pt_chair_frame",
	"pt_chair_cushions",
	"pt_pit_body",
	"pt_pit_ring",
	"pt_pit_flame",
	"pt_side_table",
}
local PATIO_ITEMS = { "patio_armchair", "fire_pit_table", "patio_side_table" }

local dumped: { [string]: boolean } = {}
local decoded = serde.decode("json", fs.readFile("art/out/pieces.json"))
for _, p in decoded.pieces do
	dumped[p.id] = true
end

return function(t: T.Api)
	t.test("furniture batch 4 items resolve, stay in the part cap and use real pieces", function()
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
				t.ok(sw.finishes.paint ~= nil, id .. " paint dot " .. sw.name)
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

	t.test("batch 4 mounts, heights and rules", function()
		t.eq(Catalog.byId.throw_blanket.mount, "surface")
		t.eq(Catalog.byId.throw_pillow_pair.mount, "surface")
		t.eq(Catalog.byId.bookcase_wall.mount, nil)
		t.eq(Catalog.byId.fireplace_mantel.mount, nil)
		for _, id in { "curtains_160", "curtains_240" } do
			local item = Catalog.byId[id]
			t.eq(item.mount, "wall")
			t.eq(item.window, true)
			t.eq(item.mountHeight, 0.02)
			local info = Recipe.mountInfo(id)
			t.ok(info ~= nil and info.mountHeight + info.height <= WALL_HEIGHT + 1e-6, id .. " fits the wall")
		end
		t.eq(Catalog.byId.curtains_160.footprint, { x = 1.6, z = 0.08 })
		t.eq(Catalog.byId.curtains_240.footprint, { x = 2.4, z = 0.08 })
		local bookcase = Recipe.mountInfo("bookcase_wall")
		t.ok(bookcase ~= nil and bookcase.height <= 2.35 + 1e-6, "bookcase height")
		t.near(Recipe.resolved("fireplace_mantel").height, 1.25, 1e-3)
	end)

	t.test("the fireplace flame glows through its own slot and a light, never Neon", function()
		local item = Catalog.byId.fireplace_mantel
		t.ok(item.light ~= nil)
		for _, sw in item.swatches do
			t.eq(sw.finishes.glow.material, "SmoothPlastic")
		end
	end)

	t.test("patio pieces are registered and uploaded, patio items are not in the catalog", function()
		for _, id in PATIO_PIECES do
			t.ok(Pieces.byId[id] ~= nil, id)
			t.ok(dumped[id] == true, id .. " not in pieces.json")
		end
		for _, id in PATIO_ITEMS do
			t.eq(Catalog.byId[id], nil, id)
		end
	end)
end
