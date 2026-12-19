--!strict
-- Writes art/out/pieces.json for the Blender scripts: every piece plus the catalog recipes.
-- Usage (from the repo root): lune run art/tools/dump_pieces

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local Pieces = require("../../src/shared/furniture/Pieces")
local Catalog = require("../../src/shared/furniture/Catalog")

local pieces = {}
for _, p in Pieces.list do
	table.insert(pieces, {
		id = p.id,
		family = p.family,
		kind = p.kind,
		size = p.size,
		sockets = p.sockets,
		slot = p.slot,
	})
end

local catalog = {}
for _, item in Catalog.items do
	local parts = {}
	for _, part in item.parts do
		table.insert(parts, { piece = part.piece, to = part.to, socket = part.socket, at = part.at })
	end
	table.insert(catalog, {
		id = item.id,
		parts = parts,
		category = item.category,
		mount = item.mount,
		mountHeight = item.mountHeight,
		footprint = item.footprint,
		dated = item.dated,
		swatches = item.swatches,
	})
end

if not fs.isDir("art/out") then
	fs.writeDir("art/out")
end
fs.writeFile("art/out/pieces.json", serde.encode("json", { pieces = pieces, catalog = catalog }, true))
print(string.format("wrote art/out/pieces.json (%d pieces, %d items)", #pieces, #catalog))
