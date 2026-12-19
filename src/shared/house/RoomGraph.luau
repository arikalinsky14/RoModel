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
-- Origins (decision 5a): see RoomInfo.origins. A patch carries the origins of its start room,
-- or of the start rooms on both sides of its run (strips and doors).
--
-- Faces: every existing run has `wall_<runId>_a` (-x or -z side) and `wall_<runId>_b`.
local Types = require("../Types")
local Units = require("../Units")
local CellMap = require("./CellMap")

export type Span = { from: number, to: number, room: string } -- offsets along the run, inclusive
export type FaceInfo = {
	id: string,
	run: string,
	side: "a" | "b",
	rooms: { string }, -- distinct rooms along the face, in span order
	spans: { Span },
}
-- One wall surface (decision 7a): a face bordering one room is one piece with the face id; a face
-- bordering several rooms is one piece per room, id `<faceId>@<roomId>`.
export type FacePiece = { id: string, face: string, run: string, side: "a" | "b", room: string, spans: { Span } }
export type PatchInfo = { id: string, origins: { string }, cells: { number }, rects: { Types.CellRect } }
export type Graph = {
	map: CellMap.Map,
	rooms: { Types.RoomInfo },
	roomOf: { [number]: string }, -- cell key -> room id, floor cells only
	patches: { PatchInfo },
	patchOf: { [number]: string }, -- cell key -> patch id, floor and door cells
	floorPieces: { [string]: { Types.FloorPiece } }, -- room id -> floor surfaces (decision 5a)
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
		local origins: { string } = {}
		local info: Types.RoomInfo =
			{ id = ids[i], seeds = seedsIn[i], origins = origins, cells = cellsOf[i], rects = rectsOf[i] }
		table.insert(rooms, info)
	end

	-- start layout: components, their origins (first seed of the start room), removed start runs
	local startMap = CellMap.build(layout, CellMap.noEdits())
	local sLabel, sCount, sFirst = components(startMap)
	local sIds = names(layout, startMap, sLabel, sCount, sFirst)
	local stripRuns: { CellMap.EffRun } = {}
	local stripOf: { [number]: number } = {} -- flat index -> index into stripRuns
	for _, def in layout.runs do
		if edits.removed[def.id] then
			local run = CellMap.normalise(def, true)
			table.insert(stripRuns, run)
			local j = #stripRuns
			for z = math.max(run.z0, 0), math.min(run.z1, h - 1) do
				for x = math.max(run.x0, 0), math.min(run.x1, w - 1) do
					local idx = z * w + x + 1
					if stripOf[idx] == nil then
						stripOf[idx] = j
					end
				end
			end
		end
	end
	local runById: { [string]: CellMap.EffRun } = {}
	for _, run in map.runs do
		runById[run.id] = run
	end
	local doorRun: { [string]: string } = {}
	for _, door in layout.doors do
		doorRun[door.id] = door.run
	end
	for _, door in edits.doors do
		doorRun[door.id] = door.run
	end

	-- origins of the start rooms on both sides of a run (start map floor cells only)
	local function sideOrigins(run: CellMap.EffRun): { string }
		local set: { [string]: boolean } = {}
		local out: { string } = {}
		local function visit(x: number, z: number)
			if x >= 0 and z >= 0 and x < w and z < h then
				local l = sLabel[z * w + x + 1]
				local o = if l > 0 then sIds[l] else nil
				if o ~= nil and not set[o] then
					set[o] = true
					table.insert(out, o)
				end
			end
		end
		for z = run.z0, run.z1 do
			for x = run.x0, run.x1 do
				if run.horizontal then
					visit(x, z - 1)
					visit(x, z + 1)
				else
					visit(x - 1, z)
					visit(x + 1, z)
				end
			end
		end
		table.sort(out)
		return out
	end

	-- patches: each start label, strip run and door maps to a patch index once
	local pLabel: { number } = table.create(w * h, 0)
	local pIds: { string } = {}
	local pOrigins: { { string } } = {}
	local startPatch: { [number]: number } = {}
	local stripPatch: { [number]: number } = {}
	local doorPatch: { [string]: number } = {}
	local unknownPatch = 0
	local doorPatches: { [number]: CellMap.EffRun } = {}
	local function newPatch(id: string, origins: { string }): number
		table.insert(pIds, id)
		table.insert(pOrigins, origins)
		return #pIds
	end
	for idx = 1, w * h do
		local kind = map.kinds[idx]
		local p: number? = nil
		if kind == FLOOR then
			local sl = sLabel[idx]
			if sl > 0 then
				p = startPatch[sl]
				if p == nil then
					p = newPatch("floor_" .. sIds[sl], { sIds[sl] })
					startPatch[sl] = p
				end
			else
				local j = stripOf[idx]
				if j ~= nil then
					p = stripPatch[j]
					if p == nil then
						p = newPatch("floor_strip_" .. stripRuns[j].id, sideOrigins(stripRuns[j]))
						stripPatch[j] = p
					end
				else
					if unknownPatch == 0 then
						unknownPatch = newPatch("floor_unknown", {})
					end
					p = unknownPatch
				end
			end
		elseif kind == DOOR then
			local did = map.doorOf[idx]
			p = doorPatch[did]
			if p == nil then
				local run = runById[doorRun[did]]
				p = newPatch("floor_door_" .. did, {})
				if run ~= nil then
					doorPatches[p] = run
				end
				doorPatch[did] = p
			end
		end
		if p ~= nil then
			pLabel[idx] = p
		end
	end
	-- door patches take the final origins of the patches on both sides of their run
	for pi, run in doorPatches do
		local set: { [string]: boolean } = {}
		local out: { string } = {}
		local function visit(x: number, z: number)
			if x >= 0 and z >= 0 and x < w and z < h then
				local q = pLabel[z * w + x + 1]
				if q > 0 and q ~= pi and doorPatches[q] == nil then
					for _, o in pOrigins[q] do
						if not set[o] then
							set[o] = true
							table.insert(out, o)
						end
					end
				end
			end
		end
		for z = run.z0, run.z1 do
			for x = run.x0, run.x1 do
				if run.horizontal then
					visit(x, z - 1)
					visit(x, z + 1)
				else
					visit(x - 1, z)
					visit(x + 1, z)
				end
			end
		end
		table.sort(out)
		pOrigins[pi] = out
	end
	local pCells = keysByLabel(pLabel, w, h, #pIds)
	local pRects = greedyRects(pLabel, w, h, #pIds)
	local patches: { PatchInfo } = {}
	local patchOf: { [number]: string } = {}
	for i, id in pIds do
		for _, key in pCells[i] do
			patchOf[key] = id
		end
		table.insert(patches, { id = id, origins = pOrigins[i], cells = pCells[i], rects = pRects[i] })
	end

	-- room origins and floor pieces: one piece per (room, patch) pair
	local nP = #pIds
	local comboOf: { [number]: number } = {}
	local cLabel: { number } = table.create(w * h, 0)
	local comboRoom: { number } = {}
	local comboPatch: { number } = {}
	local roomsOfPatch: { number } = table.create(nP, 0)
	for idx = 1, w * h do
		local rl = label[idx]
		if rl > 0 then
			local pi = pLabel[idx]
			local key = (rl - 1) * (nP + 1) + pi
			local c = comboOf[key]
			if c == nil then
				table.insert(comboRoom, rl)
				table.insert(comboPatch, pi)
				c = #comboRoom
				comboOf[key] = c
				roomsOfPatch[pi] += 1
			end
			cLabel[idx] = c :: number
		end
	end
	local cRects = greedyRects(cLabel, w, h, #comboRoom)
	local floorPieces: { [string]: { Types.FloorPiece } } = {}
	local originSets: { { [string]: boolean } } = {}
	for i = 1, count do
		floorPieces[ids[i]] = {}
		originSets[i] = {}
	end
	for c = 1, #comboRoom do
		local rl, pi = comboRoom[c], comboPatch[c]
		local pid = pIds[pi]
		local pieceId = if roomsOfPatch[pi] == 1 then pid else pid .. "@" .. ids[rl]
		table.insert(floorPieces[ids[rl]], { patch = pid, id = pieceId, rects = cRects[c] })
		for _, o in pOrigins[pi] do
			originSets[rl][o] = true
		end
	end
	for i = 1, count do
		local list = rooms[i].origins
		for o in originSets[i] do
			table.insert(list, o)
		end
		table.sort(list)
	end

	-- faces. Spans include doorway cells: a door cell is still part of the wall, so task 4
	-- subtracts openings from the face area itself.
	local faces: { [string]: FaceInfo } = {}
	local sides: { "a" | "b" } = { "a", "b" }
	for _, run in map.runs do
		local len = CellMap.runLength(run)
		for _, side in sides do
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
			faces[id] = { id = id, run = run.id, side = side, rooms = rs, spans = spans }
		end
	end

	-- outdoor rooms (phase 7): seeds with a rect beside the grid. Each is one room with one patch
	-- and one floor piece `floor_<seedId>`, untouched by wall edits (no run can reach them).
	for _, seed in layout.seeds do
		local rect = seed.rect
		if seed.outdoor == true and rect ~= nil then
			local keys: { number } = {}
			local pid = "floor_" .. seed.id
			for z = rect.z0, rect.z1 do
				for x = rect.x0, rect.x1 do
					local key = Units.cellKey(x, z)
					table.insert(keys, key)
					roomOf[key] = seed.id
					patchOf[key] = pid
				end
			end
			table.insert(rooms, {
				id = seed.id,
				seeds = { seed.id },
				origins = { seed.id },
				cells = keys,
				rects = { table.clone(rect) },
				outdoor = true,
			})
			table.insert(patches, { id = pid, origins = { seed.id }, cells = keys, rects = { table.clone(rect) } })
			floorPieces[seed.id] = {
				{ patch = pid, id = pid, rects = { table.clone(rect) }, outdoor = true },
			}
		end
	end

	return {
		map = map,
		rooms = rooms,
		roomOf = roomOf,
		patches = patches,
		patchOf = patchOf,
		floorPieces = floorPieces,
		faces = faces,
	}
end

-- The wall surfaces of a face, in room order of FaceInfo.rooms (none when the face borders no room).
function RoomGraph.facePieces(face: FaceInfo): { FacePiece }
	local out: { FacePiece } = {}
	local split = #face.rooms > 1
	for _, room in face.rooms do
		local spans: { Span } = {}
		for _, sp in face.spans do
			if sp.room == room then
				table.insert(spans, sp)
			end
		end
		table.insert(out, {
			id = if split then face.id .. "@" .. room else face.id,
			face = face.id,
			run = face.run,
			side = face.side,
			room = room,
			spans = spans,
		})
	end
	return out
end

-- Every wall piece of the house keyed by piece id.
function RoomGraph.allFacePieces(graph: Graph): { [string]: FacePiece }
	local out: { [string]: FacePiece } = {}
	for _, face in graph.faces do
		for _, piece in RoomGraph.facePieces(face) do
			out[piece.id] = piece
		end
	end
	return out
end

-- The floor piece a doorway threshold copies (decision 7a): the piece of the larger room beside
-- the doorway (more cells; a tie goes to the smaller room id), on the cell next to the door.
-- Nil when no room touches the doorway.
function RoomGraph.thresholdPiece(graph: Graph, doorId: string): string?
	local map = graph.map
	local bestRoom: string? = nil
	local bestSize = -1
	local bestPatch: string? = nil
	local sizeOf: { [string]: number } = {}
	for _, room in graph.rooms do
		sizeOf[room.id] = #room.cells
	end
	for idx, id in map.doorOf do
		if id == doorId then
			local f = idx - 1
			local x, z = f % map.w, f // map.w
			for _, d in { { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } } do
				local room = RoomGraph.roomAt(graph, x + d[1], z + d[2])
				if room ~= nil then
					local size = sizeOf[room]
					if size > bestSize or (size == bestSize and bestRoom ~= nil and room < bestRoom) then
						bestRoom, bestSize = room, size
						bestPatch = graph.patchOf[Units.cellKey(x + d[1], z + d[2])]
					end
				end
			end
		end
	end
	if bestRoom == nil then
		return nil
	end
	for _, piece in graph.floorPieces[bestRoom] or {} do
		if piece.patch == bestPatch then
			return piece.id
		end
	end
	return nil
end

-- True when the room has origins and every one is in scopeSeeds (decision 5a).
function RoomGraph.inScope(room: Types.RoomInfo, scopeSeeds: { string }): boolean
	if #room.origins == 0 then
		return false
	end
	local set: { [string]: boolean } = {}
	for _, s in scopeSeeds do
		set[s] = true
	end
	for _, o in room.origins do
		if not set[o] then
			return false
		end
	end
	return true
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

-- Cells north of the grid (z >= map.h) belong to outdoor rooms only.
function RoomGraph.roomAt(graph: Graph, x: number, z: number): string?
	if x < 0 or z < 0 or x >= graph.map.w then
		return nil
	end
	return graph.roomOf[Units.cellKey(x, z)]
end

function RoomGraph.patchAt(graph: Graph, x: number, z: number): string?
	if x < 0 or z < 0 or x >= graph.map.w then
		return nil
	end
	return graph.patchOf[Units.cellKey(x, z)]
end

return RoomGraph
