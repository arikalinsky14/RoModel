--!strict
-- Rules a house must meet before it can be built and played (phase 5 task 3b). Pure, so a spec
-- and the server start can both call it. Returns the problems found (empty when fine). Replaces
-- ZoneCheck once the house is wired in (task 4).

local Types = require("../Types")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")
local CellMap = require("./CellMap")
local RoomGraph = require("./RoomGraph")
local HouseGeo = require("./HouseGeo")
local Openings = require("../zones/Openings")

local GRID = 0.15
local EPS = 1e-6
local MIN_PIER = 0.05 -- wall left between two openings, meters

local HouseCheck = {}

local function isInt(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge and n == math.floor(n)
end

local function cellOk(c: any, w: number, h: number): boolean
	return type(c) == "table" and isInt(c.x) and isInt(c.z) and c.x >= 0 and c.z >= 0 and c.x < w and c.z < h
end

-- Opening rules ported from ZoneCheck: kind, size, inside the wall, clear of each other and
-- the wall ends, not taller than the wall.
function HouseCheck.openingProblems(w: Types.Wall, wallHeight: number, add: (string) -> ())
	if w.openings == nil then
		return
	end
	local dx, dz = w.b.x - w.a.x, w.b.z - w.a.z
	local len = math.sqrt(dx * dx + dz * dz)
	local prevHi = 0
	for i, o in Openings.sorted(w.openings) do
		local tag = ("wall %s opening %d"):format(w.id, i)
		local lo, hi = o.along - o.width / 2, o.along + o.width / 2
		if o.kind ~= "window" and o.kind ~= "door" then
			add(tag .. " has an unknown kind")
		end
		if not (o.width > 0 and o.height > 0 and o.sill >= 0) then
			add(tag .. " has a bad size")
		end
		if o.kind == "door" and o.sill ~= 0 then
			add(tag .. " is a door with a sill")
		end
		if lo < -EPS or hi > len + EPS then
			add(tag .. " runs past the wall ends")
		elseif i > 1 and lo < prevHi - EPS then
			add(tag .. " overlaps the opening before it")
		elseif lo < prevHi + MIN_PIER - EPS or hi > len - MIN_PIER + EPS then
			add(tag .. " leaves too little wall beside it")
		end
		if o.sill + o.height > wallHeight + EPS then
			add(tag .. " is taller than the wall")
		end
		prevHi = hi
	end
end

function HouseCheck.problems(def: Types.HouseDef): { string }
	local out: { string } = {}
	local function add(msg: string)
		table.insert(out, def.id .. ": " .. msg)
	end

	local w, h = def.cells.x, def.cells.z
	if not (isInt(w) and isInt(h) and w > 0 and h > 0) then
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
		if not (cellOk(r.a, w, h) and cellOk(r.b, w, h)) then
			add("run " .. r.id .. " is off the grid")
		elseif r.a.x ~= r.b.x and r.a.z ~= r.b.z then
			add("run " .. r.id .. " is not axis aligned")
		elseif r.a.x > r.b.x or r.a.z > r.b.z then
			add("run " .. r.id .. " has a after b")
		else
			runLen[r.id] = (r.b.x - r.a.x) + (r.b.z - r.a.z) + 1
		end
	end
	local extIds: { [string]: boolean } = {}
	for _, e in def.exterior do
		if extIds[e.id] or runById[e.id] ~= nil then
			add("duplicate wall id " .. e.id)
		end
		extIds[e.id] = true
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
		if not cellOk(s.cell, w, h) then
			add("seed " .. s.id .. " is off the grid")
		end
	end
	for _, e in def.exterior do
		HouseCheck.openingProblems(e, def.wallHeight, add)
	end
	if #out > structural then
		return out
	end

	local okBuild, geoOrErr = pcall(HouseGeo.build, def)
	if not okBuild then
		add("cell map failed: " .. tostring(geoOrErr))
		return out
	end
	local geo = geoOrErr :: HouseGeo.Geo
	local graph = geo.graph

	-- exactly one seed per start room
	local seeded: { [string]: number } = {}
	for _, s in def.seeds do
		if CellMap.kindAt(graph.map, s.cell.x, s.cell.z) ~= "floor" then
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
		local x = if horizontal then r.a.x + d.at else r.a.x
		local z = if horizontal then r.a.z else r.a.z + d.at
		local ra: string?, rb: string?
		if horizontal then
			ra, rb = RoomGraph.roomAt(graph, x, z - 1), RoomGraph.roomAt(graph, x, z + 1)
		else
			ra, rb = RoomGraph.roomAt(graph, x - 1, z), RoomGraph.roomAt(graph, x + 1, z)
		end
		if ra == nil or rb == nil or ra == rb then
			add("door " .. d.id .. " does not join two distinct rooms")
		end
	end

	-- exterior walls tile every grid edge, face outward and name the room beside them
	local edges: { [string]: { { lo: number, hi: number, wall: Types.Wall } } } = { s = {}, n = {}, e = {}, w = {} }
	local edgeLen: { [string]: number } = { s = w, n = w, e = h, w = h }
	for _, e in def.exterior do
		local horizontal = e.a.z == e.b.z
		local vertical = e.a.x == e.b.x
		local nx, nz = e.normal.x, e.normal.z
		local edge: string? = nil
		if horizontal and not vertical then
			if nz == -1 and nx == 0 and e.a.z == 0 then
				edge = "s"
			elseif nz == 1 and nx == 0 and math.abs(e.a.z - h * GRID) < EPS then
				edge = "n"
			end
		elseif vertical and not horizontal then
			if nx == -1 and nz == 0 and e.a.x == 0 then
				edge = "w"
			elseif nx == 1 and nz == 0 and math.abs(e.a.x - w * GRID) < EPS then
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
		table.insert(edges[edge], { lo = lo, hi = hi, wall = e })
		local floorSeen = false
		for i = lo, hi - 1 do
			local cx, cz
			if edge == "s" then
				cx, cz = i, 0
			elseif edge == "n" then
				cx, cz = i, h - 1
			elseif edge == "w" then
				cx, cz = 0, i
			else
				cx, cz = w - 1, i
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
	local known: { [string]: "floor" | "wall" } = {}
	for _, p in graph.patches do
		known[p.id] = "floor"
		if surfaceIds[p.id] == nil then
			add("no surface for floor patch " .. p.id)
		end
	end
	for id, face in graph.faces do
		if #face.rooms > 0 then
			known[id] = "wall"
			if surfaceIds[id] == nil then
				add("no surface for wall face " .. id)
			end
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
	local patchById: { [string]: RoomGraph.PatchInfo } = {}
	for _, p in graph.patches do
		patchById[p.id] = p
	end
	local extRoom: { [string]: string } = {}
	for _, e in def.exterior do
		extRoom["wall_" .. e.id] = e.room
	end
	local function surfaceInScope(id: string, scopeRooms: { [string]: boolean }): boolean
		local patch = patchById[id]
		if patch ~= nil then
			for _, key in patch.cells do
				local room = graph.roomOf[key]
				if room ~= nil and scopeRooms[room] then
					return true
				end
			end
			return false
		end
		local face = graph.faces[id]
		if face ~= nil then
			for _, room in face.rooms do
				if scopeRooms[room] then
					return true
				end
			end
			return false
		end
		local room = extRoom[id]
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
