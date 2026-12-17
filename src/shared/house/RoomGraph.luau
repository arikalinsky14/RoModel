--!strict
-- Rooms, floor patches and wall faces of one house (phase 5, decisions 4, 5, 7). Pure.
--
-- Rooms: 4-connected components of `floor` cells. Door cells join nothing. A room takes the id
-- of the first seed (house data order) whose cell it contains, else `room_<min cell key>`.
--
-- Patches (what a floor finish belongs to) come from the START layout plus removed start runs:
--   floor_<seedId>      the cells of a start component (`floor_room_<n>` if it has no seed)
--   floor_strip_<runId> cells of a removed START run (door cells on it included)
--   floor_door_<doorId> an open door cell (start or cut): thresholds, never part of a room
-- Cells of a removed ADDED run return to the start patch they had, because added walls only
-- cover floor cells and never change patches.
--
-- Faces: every existing run has `wall_<runId>_a` (-x or -z side) and `wall_<runId>_b`.
local Types = require("../Types")
local Units = require("../Units")
local CellMap = require("./CellMap")

export type Span = { from: number, to: number, room: string } -- offsets along the run, inclusive
export type FaceInfo = {
	id: string,
	run: string,
	side: string, -- "a" | "b"
	room: string?, -- room of the first span
	rooms: { string }, -- distinct rooms along the face, in span order
	spans: { Span },
}
export type PatchInfo = { id: string, cells: { number }, rects: { Types.CellRect } }
export type Graph = {
	map: CellMap.Map,
	rooms: { Types.RoomInfo },
	roomOf: { [number]: string }, -- cell key -> room id, floor cells only
	patches: { PatchInfo },
	patchOf: { [number]: string }, -- cell key -> patch id, floor and door cells
	faces: { [string]: FaceInfo },
}

local RoomGraph = {}

local FLOOR, DOOR = CellMap.FLOOR, CellMap.DOOR

-- Label 4-connected floor cells. Returns labels (0 = not floor), count, first flat index per label.
local function components(map: CellMap.Map): ({ number }, number, { number })
	local w, h = map.w, map.h
	local kinds = map.kinds
	local label: { number } = table.create(w * h, 0)
	local first: { number } = {}
	local stack: { number } = table.create(w * h, 0)
	local count = 0
	for idx = 1, w * h do
		if kinds[idx] == FLOOR and label[idx] == 0 then
			count += 1
			first[count] = idx
			label[idx] = count
			local sp = 1
			stack[1] = idx
			while sp > 0 do
				local c = stack[sp]
				sp -= 1
				local x = (c - 1) % w
				local z = (c - 1) // w
				local n
				if x > 0 then
					n = c - 1
					if kinds[n] == FLOOR and label[n] == 0 then
						label[n] = count
						sp += 1
						stack[sp] = n
					end
				end
				if x < w - 1 then
					n = c + 1
					if kinds[n] == FLOOR and label[n] == 0 then
						label[n] = count
						sp += 1
						stack[sp] = n
					end
				end
				if z > 0 then
					n = c - w
					if kinds[n] == FLOOR and label[n] == 0 then
						label[n] = count
						sp += 1
						stack[sp] = n
					end
				end
				if z < h - 1 then
					n = c + w
					if kinds[n] == FLOOR and label[n] == 0 then
						label[n] = count
						sp += 1
						stack[sp] = n
					end
				end
			end
		end
	end
	return label, count, first
end

-- Component names per decision 5: first seed in data order, else room_<min key>.
local function names(layout: CellMap.Layout, map: CellMap.Map, label: { number }, count: number, first: { number })
	local seedsIn: { { string } } = {}
	for i = 1, count do
		seedsIn[i] = {}
	end
	for _, seed in layout.seeds do
		local idx = CellMap.index(map, seed.cell.x, seed.cell.z)
		if idx ~= nil and label[idx] > 0 then
			table.insert(seedsIn[label[idx]], seed.id)
		end
	end
	local ids: { string } = {}
	for i = 1, count do
		local f = first[i] - 1
		local x, z = f % map.w, f // map.w
		ids[i] = seedsIn[i][1] or ("room_" .. Units.cellKey(x, z))
	end
	return ids, seedsIn
end

-- Greedy rectangle cover: scan row-major, grow right then down. Each labelled cell is covered
-- once. Returns rects per label.
local function greedyRects(label: { number }, w: number, h: number, count: number): { { Types.CellRect } }
	local out: { { Types.CellRect } } = {}
	for i = 1, count do
		out[i] = {}
	end
	local used: { boolean } = table.create(w * h, false)
	for z = 0, h - 1 do
		for x = 0, w - 1 do
			local idx = z * w + x + 1
			local l = label[idx]
			if l > 0 and not used[idx] then
				local x1 = x
				while x1 + 1 < w and label[idx + (x1 + 1 - x)] == l and not used[idx + (x1 + 1 - x)] do
					x1 += 1
				end
				local z1 = z
				while z1 + 1 < h do
					local base = (z1 + 1) * w + 1
					local ok = true
					for xx = x, x1 do
						if label[base + xx] ~= l or used[base + xx] then
							ok = false
							break
						end
					end
					if not ok then
						break
					end
					z1 += 1
				end
				for zz = z, z1 do
					local base = zz * w + 1
					for xx = x, x1 do
						used[base + xx] = true
					end
				end
				table.insert(out[l], { x0 = x, z0 = z, x1 = x1, z1 = z1 })
			end
		end
	end
	return out
end

local function keysByLabel(label: { number }, w: number, h: number, count: number): { { number } }
	local out: { { number } } = {}
	for i = 1, count do
		out[i] = {}
	end
	for idx = 1, w * h do
		local l = label[idx]
		if l > 0 then
			local f = idx - 1
			table.insert(out[l], (f // w) * Units.KEY_STRIDE + f % w)
		end
	end
	return out
end

function RoomGraph.build(layout: CellMap.Layout, edits: Types.WallEdits): Graph
	local map = CellMap.build(layout, edits)
	local w, h = map.w, map.h

	-- rooms
	local label, count, first = components(map)
	local ids, seedsIn = names(layout, map, label, count, first)
	local cellsOf = keysByLabel(label, w, h, count)
	local rectsOf = greedyRects(label, w, h, count)
	local rooms: { Types.RoomInfo } = {}
	local roomOf: { [number]: string } = {}
	for i = 1, count do
		for _, key in cellsOf[i] do
			roomOf[key] = ids[i]
		end
		table.insert(rooms, { id = ids[i], seeds = seedsIn[i], cells = cellsOf[i], rects = rectsOf[i] })
	end

	-- patches, from the start layout
	local startMap = CellMap.build(layout, CellMap.noEdits())
	local sLabel, sCount, sFirst = components(startMap)
	local sIds = names(layout, startMap, sLabel, sCount, sFirst)
	local stripOf: { [number]: string } = {}
	for _, def in layout.runs do
		if edits.removed[def.id] then
			local run = CellMap.normalise(def, true)
			for z = math.max(run.z0, 0), math.min(run.z1, h - 1) do
				for x = math.max(run.x0, 0), math.min(run.x1, w - 1) do
					local idx = z * w + x + 1
					if stripOf[idx] == nil then
						stripOf[idx] = run.id
					end
				end
			end
		end
	end
	local pLabel: { number } = table.create(w * h, 0)
	local pIds: { string } = {}
	local pIndex: { [string]: number } = {}
	for idx = 1, w * h do
		local kind = map.kinds[idx]
		local name: string? = nil
		if kind == FLOOR then
			local sl = sLabel[idx]
			if sl > 0 then
				name = "floor_" .. sIds[sl]
			else
				local strip = stripOf[idx]
				name = if strip ~= nil then "floor_strip_" .. strip else "floor_unknown"
			end
		elseif kind == DOOR then
			name = "floor_door_" .. (map.doorOf[idx] :: string)
		end
		if name ~= nil then
			local p = pIndex[name]
			if p == nil then
				table.insert(pIds, name)
				p = #pIds
				pIndex[name] = p
			end
			pLabel[idx] = p :: number
		end
	end
	local pCells = keysByLabel(pLabel, w, h, #pIds)
	local pRects = greedyRects(pLabel, w, h, #pIds)
	local patches: { PatchInfo } = {}
	local patchOf: { [number]: string } = {}
	for i, id in pIds do
		for _, key in pCells[i] do
			patchOf[key] = id
		end
		table.insert(patches, { id = id, cells = pCells[i], rects = pRects[i] })
	end

	-- faces
	local faces: { [string]: FaceInfo } = {}
	for _, run in map.runs do
		local len = CellMap.runLength(run)
		for _, side in { "a", "b" } do
			local spans: { Span } = {}
			local rs: { string } = {}
			local seen: { [string]: boolean } = {}
			for i = 0, len - 1 do
				local x = if run.horizontal then run.x0 + i else run.x0
				local z = if run.horizontal then run.z0 else run.z0 + i
				local nx, nz = x, z
				if run.horizontal then
					nz = if side == "a" then z - 1 else z + 1
				else
					nx = if side == "a" then x - 1 else x + 1
				end
				local room: string? = nil
				if x >= 0 and x < w and z >= 0 and z < h then
					local nIdx = CellMap.index(map, nx, nz)
					if nIdx ~= nil and map.kinds[nIdx] == FLOOR then
						room = ids[label[nIdx]]
					end
				end
				if room ~= nil then
					local last = spans[#spans]
					if last ~= nil and last.room == room and last.to == i - 1 then
						last.to = i
					else
						table.insert(spans, { from = i, to = i, room = room })
					end
					if not seen[room] then
						seen[room] = true
						table.insert(rs, room)
					end
				end
			end
			local id = "wall_" .. run.id .. "_" .. side
			faces[id] = {
				id = id,
				run = run.id,
				side = side,
				room = if spans[1] ~= nil then spans[1].room else nil,
				rooms = rs,
				spans = spans,
			}
		end
	end

	return { map = map, rooms = rooms, roomOf = roomOf, patches = patches, patchOf = patchOf, faces = faces }
end

-- Distinct room ids on either side of a run, sorted.
function RoomGraph.roomsBorderingRun(graph: Graph, runId: string): { string }
	local out: { string } = {}
	local seen: { [string]: boolean } = {}
	for _, side in { "a", "b" } do
		local face = graph.faces["wall_" .. runId .. "_" .. side]
		if face ~= nil then
			for _, room in face.rooms do
				if not seen[room] then
					seen[room] = true
					table.insert(out, room)
				end
			end
		end
	end
	table.sort(out)
	return out
end

function RoomGraph.roomAt(graph: Graph, x: number, z: number): string?
	if x < 0 or z < 0 or x >= graph.map.w or z >= graph.map.h then
		return nil
	end
	return graph.roomOf[Units.cellKey(x, z)]
end

function RoomGraph.patchAt(graph: Graph, x: number, z: number): string?
	if x < 0 or z < 0 or x >= graph.map.w or z >= graph.map.h then
		return nil
	end
	return graph.patchOf[Units.cellKey(x, z)]
end

return RoomGraph
