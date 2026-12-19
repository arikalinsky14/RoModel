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
	"sectional_corner",
	"chair_yback",
	"bed_upholstered_queen",
	"bed_canopy_queen",
	"bed_kids_twin",
	"hutch_china",
	"sink_pedestal",
	"tv_media_wall",
	"chair_office",
	"bench_shoe",
	"hooks_wall_coat",
	"vase_set",
	"plates_wall",
	"hamper_laundry",
	"fish_tank",
}
-- Price tiers from furniture-b3.md: 1 under 800, 2 from 800 to 2,000, 3 over 2,000.
local TIER: { [string]: number } = {
	sectional_corner = 3,
	chair_yback = 2,
	bed_upholstered_queen = 3,
	bed_canopy_queen = 3,
	bed_kids_twin = 2,
	hutch_china = 3,
	sink_pedestal = 1,
	tv_media_wall = 2,
	chair_office = 1,
	bench_shoe = 1,
	hooks_wall_coat = 1,
	vase_set = 1,
	plates_wall = 2,
	hamper_laundry = 1,
	fish_tank = 2,
}

local dumped: { [string]: boolean } = {}
local decoded = serde.decode("json", fs.readFile("art/out/pieces.json"))
for _, p in decoded.pieces do
	dumped[p.id] = true
end

return function(t: T.Api)
	t.test("furniture batch 3 items resolve, stay in the part cap and use real pieces", function()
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

	t.test("batch 3 mounts, hosts and slots", function()
		t.eq(Catalog.byId.hooks_wall_coat.mount, "wall")
		t.eq(Catalog.byId.plates_wall.mount, "wall")
		t.eq(Catalog.byId.vase_set.mount, "surface")
		t.eq(Catalog.byId.fish_tank.mount, "surface")
		t.eq(Catalog.byId.bench_shoe.hostsDecor, true)
		t.eq(Catalog.byId.hutch_china.hostsDecor, nil)
		t.eq(Catalog.byId.tv_media_wall.hostsDecor, nil)
		for _, id in { "hooks_wall_coat", "plates_wall" } do
			local info = Recipe.mountInfo(id)
			t.ok(info ~= nil and info.mountHeight + info.height <= WALL_HEIGHT + 1e-6, id .. " fits the wall")
		end
		-- Glass and water are see-through; mirror glass is not.
		local function alphaOf(id: string, slot: string): number?
			for _, part in Catalog.byId[id].parts do
				if Pieces.byId[part.piece].slot == slot then
					return Catalog.byId[id].swatches[1].finishes[slot].transparency
				end
			end
			return nil
		end
		t.eq(alphaOf("fish_tank", "glass"), 0.55)
		t.eq(alphaOf("fish_tank", "water"), 0.45)
		t.eq(alphaOf("hutch_china", "glass"), 0.5)
		local media = Recipe.mountInfo("tv_media_wall")
		t.ok(media ~= nil and media.height <= 2.2, "media wall top")
	end)
end
