--!strict
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local T = require("../T")
local Materials = require("../../src/shared/reno/Materials")
local MaterialAssets = require("../../src/shared/reno/MaterialAssets")
local MaterialNormalAssets = require("../../src/shared/reno/MaterialNormalAssets")
local Palette = require("../../src/shared/reno/Palette")
local Catalog = require("../../src/shared/furniture/Catalog")

local DIR = "src/materials"
local SUFFIX = ".model.json"

local BASES = {
	CeramicTiles = true,
	WoodPlanks = true,
	Wood = true,
	Carpet = true,
	SmoothPlastic = true,
	Plaster = true,
	Marble = true,
	Granite = true,
	Fabric = true,
	Grass = true,
	Concrete = true,
	Asphalt = true,
}

return function(t: T.Api)
	t.test("every material has a unique id, a known base and a positive tile size", function()
		t.eq(#Materials.list, 25)
		local seen: { [string]: boolean } = {}
		for _, m in Materials.list do
			t.ok(not seen[m.id], "duplicate " .. m.id)
			seen[m.id] = true
			t.ok(BASES[m.base] == true, "base of " .. m.id)
			t.ok(m.studsPerTile > 0, "tile size of " .. m.id)
			t.eq(m.variant, "RM_" .. m.id)
		end
		for id in MaterialAssets do
			-- ceiling_stain is a Decal overlay, not a surface material
			t.ok(id == "ceiling_stain" or Materials.byId[id] ~= nil, "asset for unknown material " .. id)
		end
		for id in MaterialNormalAssets do
			t.ok(Materials.byId[id] ~= nil, "normal map for unknown material " .. id)
			t.ok(MaterialAssets[id] ~= nil, "normal map without colour map for " .. id)
		end
	end)

	t.test("variantName is nil without a colour map, so surfaces stay greybox", function()
		t.eq(
			Materials.variantName("tile_ceramic"),
			if MaterialAssets.tile_ceramic ~= nil then "RM_tile_ceramic" else nil
		)
		t.eq(Materials.variantName("nope"), nil)
		t.eq(Materials.variantName(nil), nil)
		t.eq(Materials.base("quartz"), "Marble")
	end)

	t.test("palette material ids all exist", function()
		local function check(list: { any })
			for _, f in list do
				t.ok(f.materialId == nil or Materials.byId[f.materialId] ~= nil, "palette id " .. tostring(f.id))
			end
		end
		check(Palette.wallFinishes.list)
		check(Palette.floorFinishes.list)
		check(Palette.surfaceReplace.wall.list)
		check(Palette.surfaceReplace.floor.list)
		for _, f in Palette.itemFinishes.list do
			t.ok(f.stone.materialId == nil or Materials.byId[f.stone.materialId] ~= nil)
		end
	end)

	t.test("every finish material matches the base of its material id", function()
		local function check(label: string, f: any)
			if f.materialId ~= nil then
				t.eq(Materials.base(f.materialId), f.material, label)
			end
		end
		for _, list in
			{
				Palette.wallFinishes.list,
				Palette.floorFinishes.list,
				Palette.surfaceReplace.wall.list,
				Palette.surfaceReplace.floor.list,
			} :: { any }
		do
			for _, f in list do
				check(f.id, f)
			end
		end
		for _, f in Palette.itemFinishes.list do
			for slotName, sf in f :: any do
				if type(sf) == "table" then
					check(f.id .. "." .. slotName, sf)
				end
			end
		end
		for _, item in Catalog.items do
			for _, sw in item.swatches do
				for slotName, sf in sw.finishes do
					check(item.id .. "." .. slotName, sf)
				end
			end
		end
	end)

	t.test("src/materials holds exactly the generated variant models", function()
		local wanted = Materials.variantModels()
		local found: { [string]: boolean } = {}
		for _, name in fs.readDir(DIR) do
			if string.sub(name, -#SUFFIX) == SUFFIX then
				local key = string.sub(name, 1, -#SUFFIX - 1)
				found[key] = true
				local model = wanted[key]
				t.ok(model ~= nil, "stale file " .. name)
				if model ~= nil then
					local disk = serde.decode("json", fs.readFile(DIR .. "/" .. name))
					t.eq(disk.className, model.className, "class of " .. name)
					for prop, value in model.properties do
						t.eq(disk.properties[prop], value, prop .. " of " .. name)
					end
				end
			end
		end
		for key in wanted do
			t.ok(found[key] == true, "missing file for " .. key .. " (run lune run art/tools/gen_material_variants)")
		end
	end)

	t.test("partMaterial: the variant's base material when its texture exists, else the greybox", function()
		t.eq(Materials.partMaterial("Pebble", "popcorn_ceiling"), "SmoothPlastic")
		t.eq(Materials.partMaterial("Concrete", "knockdown_ceiling"), "SmoothPlastic")
		t.eq(Materials.partMaterial("Pebble", nil), "Pebble")
		t.eq(Materials.partMaterial("Plaster", "no_such_material"), "Plaster")
	end)
end
