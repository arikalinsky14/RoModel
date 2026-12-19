--!strict
-- Rules a house must meet before it can be built and played (phase 5 task 3b). Pure, so a spec
-- and the server start can both call it. Returns the problems found (empty when fine). Replaced
-- ZoneCheck in phase 5 task 4a.

local Types = require("../Types")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")
local CellMap = require("./CellMap")
local RoomGraph = require("./RoomGraph")
local HouseGeo = require("./HouseGeo")
local Openings = require("../zones/Openings")
local CeilingId = require("../zones/CeilingId")

local GRID = 0.15
local EPS = 1e-6
local MAX_WALL_ID = 32 -- the remote limit on a wall id (ArgCheck.wall)

local HouseCheck = {}

local function isInt(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge and n == math.floor(n)
end

local function cellOk(c: any, w: number, h: number): boolean
	return type(c) == "table" and isInt(c.x) and isInt(c.z) and c.x >= 0 and c.z >= 0 and c.x < w and c.z < h
end

function HouseCheck.problems(def: Types.HouseDef): { string }
	local out: { string } = {}
	local function add(msg: string)
		table.insert(out, def.id .. ": " .. msg)
	end

	local gridW, gridH = def.cells.x, def.cells.z
	if not (isInt(gridW) and isInt(gridH) and gridW > 0 and gridH > 0) then
		add("grid size is not positive whole cells")
		return out
	end

	-- runs, doors, seeds: ids and cells. Anything wrong here would break the cell map, so the
	-- house stops after this block.
	local structural = #out
	local runById: { [string]: Types.RunDef } = {}
	local runLen: { [string]: number } = {}
	for _, r in def.runs do
		if runById[r.id] ~= nil then
			add("duplicate run " .. r.id)
		end
		runById[r.id] = r
		if not (cellOk(r.a, gridW, gridH) and cellOk(r.b, gridW, gridH)) then
			add("run " .. r.id .. " is off the grid")
		elseif r.a.x ~= r.b.x and r.a.z ~= r.b.z then
			add("run " .. r.id .. " is not axis aligned")
		elseif r.a.x > r.b.x or r.a.z > r.b.z then
			add("run " .. r.id .. " has a after b")
		else
			runLen[r.id] = (r.b.x - r.a.x) + (r.b.z - r.a.z) + 1
		end
	end
	for _, r in def.runs do
		if #r.id > MAX_WALL_ID then
			add("run id " .. r.id .. " is longer than " .. MAX_WALL_ID)
		end
	end
	local extIds: { [string]: boolean } = {}
	for _, e in def.exterior do
		if extIds[e.id] or runById[e.id] ~= nil then
			add("duplicate wall id " .. e.id)
		end
		extIds[e.id] = true
		if #e.id > MAX_WALL_ID then
			add("wall id " .. e.id .. " is longer than " .. MAX_WALL_ID)
		end
	end
	local doorIds: { [string]: boolean } = {}
	local doorCells: { [string]: boolean } = {}
	for _, d in def.doors do
		if doorIds[d.id] then
			add("duplicate door " .. d.id)
		end
		doorIds[d.id] = true
		if runById[d.id] ~= nil or extIds[d.id] then
			add("door " .. d.id .. " shares its id with a wall")
		end
		local len = runLen[d.run]
		if runById[d.run] == nil then
			add("door " .. d.id .. " is on an unknown run " .. d.run)
		elseif len ~= nil then
			if not (isInt(d.at) and isInt(d.width) and d.at >= 0 and d.width > 0 and d.at + d.width <= len) then
				add("door " .. d.id .. " does not fit its run")
			else
				if d.at < 1 or d.at + d.width > len - 1 then
					add("door " .. d.id .. " is within one cell of the run end")
				end
				for i = d.at, d.at + d.width - 1 do
					local key = d.run .. "#" .. i
					if doorCells[key] then
						add("door " .. d.id .. " overlaps another door on " .. d.run)
						break
					end
					doorCells[key] = true
				end
			end
		end
	end
	local seedIds: { [string]: boolean } = {}
	for _, s in def.seeds do
		if seedIds[s.id] then
			add("duplicate seed " .. s.id)
		end
		seedIds[s.id] = true
		for _, prefix in { "strip_", "door_", "room_" } do
			if string.sub(s.id, 1, #prefix) == prefix then
				add("seed " .. s.id .. " uses the reserved prefix " .. prefix)
			end
		end
		local rect = s.rect
		if s.outdoor == true then
			-- an outdoor seed lies beside the grid: its rect starts at or past the north edge
			if
				rect == nil
				or not (isInt(rect.x0) and isInt(rect.z0) and isInt(rect.x1) and isInt(rect.z1))
				or rect.x0 < 0
				or rect.x1 >= gridW
				or rect.z0 < gridH
				or rect.x0 > rect.x1
				or rect.z0 > rect.z1
			then
				add("outdoor seed " .. s.id .. " has no rect north of the grid")
			elseif
				not (
					type(s.cell) == "table"
					and isInt(s.cell.x)
					and isInt(s.cell.z)
					and s.cell.x >= rect.x0
					and s.cell.x <= rect.x1
					and s.cell.z >= rect.z0
					and s.cell.z <= rect.z1
				)
			then
				add("outdoor seed " .. s.id .. " has its cell outside its rect")
			end
		elseif rect ~= nil then
			add("seed " .. s.id .. " has a rect but is not outdoor")
		elseif not cellOk(s.cell, gridW, gridH) then
			add("seed " .. s.id .. " is off the grid")
		end
	end
	for _, e in def.exterior do
		Openings.problems(e, def.wallHeight, add)
	end
	if #out > structural then
		return out
	end

	local okBuild, geoOrErr = pcall(function(): HouseGeo.Geo
		return HouseGeo.build(def)
	end)
	if not okBuild then
		add("cell map failed: " .. tostring(geoOrErr))
		return out
	end
	local geo = geoOrErr :: HouseGeo.Geo
	local graph = geo.graph

	-- exactly one seed per start room
	local seeded: { [string]: number } = {}
	for _, s in def.seeds do
		if s.outdoor == true then
			local room = RoomGraph.roomAt(graph, s.cell.x, s.cell.z)
			if room ~= s.id then
				add(("outdoor seed %s is not in its own room (found %s)"):format(s.id, tostring(room)))
			else
				seeded[s.id] = (seeded[s.id] or 0) + 1
			end
		elseif CellMap.kindAt(graph.map, s.cell.x, s.cell.z) ~= "floor" then
			add("seed " .. s.id .. " is not on a floor cell")
		else
			local room = RoomGraph.roomAt(graph, s.cell.x, s.cell.z) :: string
			seeded[room] = (seeded[room] or 0) + 1
			if room ~= s.id then
				add(("seed %s shares a room with seed %s"):format(s.id, room))
			end
		end
	end
	for _, room in graph.rooms do
		if (seeded[room.id] or 0) == 0 then
			add("start room " .. room.id .. " has no seed")
		end
	end

	-- each start door joins two distinct rooms
	for _, d in def.doors do
		local r = runById[d.run]
		local horizontal = r.a.z == r.b.z
		local pairA: string?, pairB: string?
		local ok = true
		for i = d.at, d.at + d.width - 1 do
			local x = if horizontal then r.a.x + i else r.a.x
			local z = if horizontal then r.a.z else r.a.z + i
			local ra: string?, rb: string?
			if horizontal then
				ra, rb = RoomGraph.roomAt(graph, x, z - 1), RoomGraph.roomAt(graph, x, z + 1)
			else
				ra, rb = RoomGraph.roomAt(graph, x - 1, z), RoomGraph.roomAt(graph, x + 1, z)
			end
			if ra == nil or rb == nil or ra == rb then
				ok = false
				break
			end
			if i == d.at then
				pairA, pairB = ra, rb
			elseif ra ~= pairA or rb ~= pairB then
				ok = false
				break
			end
		end
		if not ok then
			add("door " .. d.id .. " does not join two distinct rooms")
		end
	end

	-- exterior walls tile every grid edge, face outward and name the room beside them
	local edges: { [string]: { { lo: number, hi: number, wall: Types.Wall } } } = { s = {}, n = {}, e = {}, w = {} }
	local edgeLen: { [string]: number } = { s = gridW, n = gridW, e = gridH, w = gridH }
	for _, e in def.exterior do
		local horizontal = e.a.z == e.b.z
		local vertical = e.a.x == e.b.x
		local nx, nz = e.normal.x, e.normal.z
		local edge: string? = nil
		if horizontal and not vertical then
			if nz == -1 and nx == 0 and e.a.z == 0 then
				edge = "s"
			elseif nz == 1 and nx == 0 and math.abs(e.a.z - gridH * GRID) < EPS then
				edge = "n"
			end
		elseif vertical and not horizontal then
			if nx == -1 and nz == 0 and e.a.x == 0 then
				edge = "w"
			elseif nx == 1 and nz == 0 and math.abs(e.a.x - gridW * GRID) < EPS then
				edge = "e"
			end
		end
		if edge == nil then
			add("exterior wall " .. e.id .. " is not on a grid edge facing outward")
			continue
		end
		local c0 = (if horizontal then e.a.x else e.a.z) / GRID
		local c1 = (if horizontal then e.b.x else e.b.z) / GRID
		if math.abs(c0 - math.floor(c0 + 0.5)) > 1e-4 or math.abs(c1 - math.floor(c1 + 0.5)) > 1e-4 then
			add("exterior wall " .. e.id .. " does not end on cell boundaries")
			continue
		end
		local lo: number, hi: number = math.floor(c0 + 0.5), math.floor(c1 + 0.5)
		if lo >= hi then
			add("exterior wall " .. e.id .. " has a after b")
			continue
		end
		if lo < 0 then
			add("exterior wall " .. e.id .. " starts before the grid")
			continue
		end
		table.insert(edges[edge], { lo = lo, hi = hi, wall = e })
		local floorSeen = false
		for i = lo, hi - 1 do
			local cx, cz
			if edge == "s" then
				cx, cz = i, 0
			elseif edge == "n" then
				cx, cz = i, gridH - 1
			elseif edge == "w" then
				cx, cz = 0, i
			else
				cx, cz = gridW - 1, i
			end
			local room = RoomGraph.roomAt(graph, cx, cz)
			-- cells under an interior run end are wall cells and have no room
			if room ~= nil then
				floorSeen = true
				if room ~= e.room then
					add(("exterior wall %s names room %s but the floor beside it is %s"):format(e.id, e.room, room))
					break
				end
			end
		end
		if not floorSeen then
			add("exterior wall " .. e.id .. " has no floor beside it")
		end
	end
	for edge, list in edges do
		table.sort(list, function(a: { lo: number }, b: { lo: number }): boolean
			return a.lo < b.lo
		end)
		local cursor = 0
		for _, seg in list do
			if seg.lo > cursor then
				add(("exterior edge %s has a gap before wall %s"):format(edge, seg.wall.id))
			elseif seg.lo < cursor then
				add(("exterior edge %s has wall %s overlapping the wall before it"):format(edge, seg.wall.id))
			end
			cursor = math.max(cursor, seg.hi)
		end
		if cursor < edgeLen[edge] then
			add(("exterior edge %s has a gap at its end"):format(edge))
		elseif cursor > edgeLen[edge] then
			add(("exterior edge %s runs past the grid"):format(edge))
		end
	end

	-- items: unique ids, then the same grid rules a player placement meets
	local itemIds: { [string]: boolean } = {}
	local itemById: { [string]: Types.Placement } = {}
	local placements: { Types.Placement } = {}
	for _, p in def.startItems do
		if itemIds[p.id] then
			add("duplicate item " .. p.id)
		end
		itemIds[p.id] = true
		itemById[p.id] = p
		local lp = HouseGeo.localise(geo, p)
		if lp == nil then
			add(("start item %s is not on an exposed face of wall %s"):format(p.id, tostring(p.wall)))
		else
			table.insert(placements, lp)
		end
	end
	for _, p in placements do
		local others: { Types.Placement } = {}
		for _, o in placements do
			if o.id ~= p.id then
				table.insert(others, o)
			end
		end
		local reason, other = Grid.check(geo.zone, Recipe.footprintOf, others, p, nil, Recipe.mountInfo)
		if reason ~= "ok" then
			add(("start item %s fails the grid rules: %s %s"):format(p.id, reason, tostring(other)))
		end
	end

	-- surfaces: unique ids, known ids, and every patch and wall face covered
	local surfaceIds: { [string]: Types.StartSurface } = {}
	for _, s in def.startSurfaces do
		if surfaceIds[s.id] ~= nil then
			add("duplicate surface " .. s.id)
		end
		surfaceIds[s.id] = s
	end
	-- floors: one surface per floor piece (decision 5a). Doorway thresholds are not player surfaces.
	-- Walls: one per face piece (decision 7a), so a face that borders several rooms needs one each.
	local known: { [string]: "floor" | "wall" | "ceiling" } = {}
	local pieceRoom: { [string]: string } = {}
	for room, list in graph.floorPieces do
		for _, piece in list do
			known[piece.id] = "floor"
			pieceRoom[piece.id] = room
			if surfaceIds[piece.id] == nil then
				add("no surface for floor piece " .. piece.id)
			end
			-- phase 6: every floor piece has a ceiling above it (never door thresholds); outdoor
			-- pieces (phase 7) have none
			if piece.outdoor ~= true then
				local ceilingId = CeilingId.fromFloor(piece.id) :: string
				known[ceilingId] = "ceiling"
				pieceRoom[ceilingId] = room
				if surfaceIds[ceilingId] == nil then
					add("no surface for ceiling piece " .. ceilingId)
				end
			end
		end
	end
	local facePieces = RoomGraph.allFacePieces(graph)
	for id, piece in facePieces do
		known[id] = "wall"
		pieceRoom[id] = piece.room
		if surfaceIds[id] == nil then
			add("no surface for wall face " .. id)
		end
	end
	for _, e in def.exterior do
		local id = "wall_" .. e.id
		known[id] = "wall"
		if surfaceIds[id] == nil then
			add("no surface for exterior wall " .. id)
		end
	end
	for id, s in surfaceIds do
		local kind = known[id]
		if kind == nil then
			add("surface " .. id .. " matches no patch or wall face")
		elseif kind ~= s.kind then
			add("surface " .. id .. " has the wrong kind")
		end
	end

	-- scopes
	local function roomOfItem(p: Types.Placement, depth: number): string?
		if p.surface ~= nil then
			local host = itemById[p.surface]
			if host == nil or depth > 8 then
				return nil
			end
			return roomOfItem(host, depth + 1)
		end
		if p.wall ~= nil then
			local ext = geo.exterior[p.wall]
			if ext ~= nil then
				return ext.room
			end
			local seg = HouseGeo.segmentFor(geo, p)
			return if seg then seg.wall.room else nil
		end
		return RoomGraph.roomAt(graph, p.cellX, p.cellZ)
	end
	local extRoom: { [string]: string } = {}
	for _, e in def.exterior do
		extRoom["wall_" .. e.id] = e.room
	end
	local function surfaceInScope(id: string, scopeRooms: { [string]: boolean }): boolean
		local room = pieceRoom[id] or extRoom[id]
		return room ~= nil and scopeRooms[room] == true
	end
	for key, scope in def.scopes do
		local tag = "scope " .. tostring(key)
		local scopeRooms: { [string]: boolean } = {}
		for _, room in graph.rooms do
			if RoomGraph.inScope(room, scope.seeds) then
				scopeRooms[room.id] = true
			end
		end
		if scope.scopeId ~= key then
			add(tag .. " has scopeId " .. tostring(scope.scopeId))
		end
		if #scope.seeds == 0 then
			add(tag .. " has no seeds")
		end
		for _, seed in scope.seeds do
			if not seedIds[seed] then
				add(tag .. " names unknown seed " .. seed)
			end
		end
		local fixIds: { [string]: boolean } = {}
		for _, f in scope.fixes do
			if fixIds[f.id] then
				add(tag .. " has duplicate fix " .. f.id)
			end
			fixIds[f.id] = true
			local ftag = tag .. " fix " .. f.id
			local item = itemById[f.target]
			if item == nil and surfaceIds[f.target] == nil then
				add(ftag .. " targets nothing: " .. f.target)
			elseif item ~= nil then
				local room = roomOfItem(item, 0)
				if room == nil or not scopeRooms[room] then
					add(ftag .. " targets an item outside the scope: " .. f.target)
				end
				if f.part ~= nil then
					local found = false
					for _, dm in item.damage or {} do
						if dm.part == f.part then
							found = true
						end
					end
					if not found then
						add(ftag .. " names part " .. tostring(f.part) .. " that is not damaged on " .. f.target)
					end
				end
			else
				if f.part ~= nil then
					add(ftag .. " names a part of a surface")
				end
				if not surfaceInScope(f.target, scopeRooms) then
					add(ftag .. " targets a surface outside the scope: " .. f.target)
				end
			end
		end
	end
	return out
end

return HouseCheck
