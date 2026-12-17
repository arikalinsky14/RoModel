--!strict
local fs = require("@lune/fs")
local serde = require("@lune/serde")
local T = require("../T")
local Materials = require("../../src/shared/reno/Materials")
local MaterialAssets = require("../../src/shared/reno/MaterialAssets")
local Palette = require("../../src/shared/reno/Palette")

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
}

return function(t: T.Api)
	t.test("every material has a unique id, a known base and a positive tile size", function()
		t.eq(#Materials.list, 16)
		local seen: { [string]: boolean } = {}
		for _, m in Materials.list do
			t.ok(not seen[m.id], "duplicate " .. m.id)
			seen[m.id] = true
			t.ok(BASES[m.base] == true, "base of " .. m.id)
			t.ok(m.studsPerTile > 0, "tile size of " .. m.id)
			t.eq(m.variant, "RM_" .. m.id)
		end
		for id in MaterialAssets do
			t.ok(Materials.byId[id] ~= nil, "asset for unknown material " .. id)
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
end
