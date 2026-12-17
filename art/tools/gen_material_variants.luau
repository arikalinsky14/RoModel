--!strict
-- Writes src/materials/<variant>.model.json for every material that has a colour map, and removes
-- stale ones. Rojo syncs the folder into MaterialService (default.project.json).
-- Usage (from the repo root): lune run art/tools/gen_material_variants

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Materials = require("../../src/shared/reno/Materials")

local DIR = "src/materials"
local SUFFIX = ".model.json"

local wanted = Materials.variantModels()
for _, name in fs.readDir(DIR) do
	if string.sub(name, -#SUFFIX) == SUFFIX and wanted[string.sub(name, 1, -#SUFFIX - 1)] == nil then
		fs.removeFile(DIR .. "/" .. name)
	end
end
for name, model in wanted do
	fs.writeFile(DIR .. "/" .. name .. SUFFIX, serde.encode("json", model, true) .. "\n")
end
print("wrote " .. tostring(#Materials.list) .. " materials, variants with maps: " .. tostring(#(function()
	local n = {}
	for k in wanted do
		table.insert(n, k)
	end
	return n
end)()))
