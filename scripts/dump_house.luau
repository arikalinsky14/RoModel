--!strict
-- Prints the 1994 house shell plus its RoomGraph rooms as JSON (input of scripts/house_sheet.py).
-- Usage: lune run scripts/dump_house
local serde = require("@lune/serde")
local CellMap = require("../src/shared/house/CellMap")
local RoomGraph = require("../src/shared/house/RoomGraph")
local Shell = require("../src/shared/house/House1994Shell")

local edits = CellMap.noEdits()
local graph = RoomGraph.build(Shell, edits)

local rooms = {}
for _, r in graph.rooms do
	table.insert(rooms, { id = r.id, cells = #r.cells, rects = r.rects })
end

print(serde.encode("json", {
	grid = 0.15,
	house = Shell,
	rooms = rooms,
}, false))
