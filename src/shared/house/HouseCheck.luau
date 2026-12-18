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
	local doorIds: { [string]: boolean } = {}
	for _, d in def.doors do
		if doorIds[d.id] then
			add("duplicate door " .. d.id)
		end
		doorIds[d.id] = true
		local len = runLen[d.run]
		if runById[d.run] == nil then
			add("door " .. d.id .. " is on an unknown run " .. d.run)
		elseif len ~= nil then
			if not (isInt(d.at) and isInt(d.width) and d.at >= 0 and d.width > 0 and d.at + d.width <= len) then
				add("door " .. d.id .. " does not fit its run")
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
	local extIds: { [string]: boolean } = {}
	for _, e in def.exterior do
		if extIds[e.id] or runById[e.id] ~= nil then
			add("duplicate wall id " .. e.id)
		end
		extIds[e.id] = true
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

	-- items: unique ids, then the same grid rules a player placement meets
	local itemIds: { [string]: boolean } = {}
	local placements: { Types.Placement } = {}
	for _, p in def.startItems do
		if itemIds[p.id] then
			add("duplicate item " .. p.id)
		end
		itemIds[p.id] = true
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
	for key, scope in def.scopes do
		local tag = "scope " .. tostring(key)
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
			if not itemIds[f.target] and surfaceIds[f.target] == nil then
				add(tag .. " fix " .. f.id .. " targets nothing: " .. f.target)
			end
		end
	end
	return out
end

return HouseCheck
