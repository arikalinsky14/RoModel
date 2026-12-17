--!strict
-- Rules a zone must meet before RoomBuilder can draw it and the house can run it. Pure, so a
-- spec and the server start can both call it. Returns the problems found (empty when fine).

local Types = require("../Types")
local Grid = require("../placement/Grid")
local Recipe = require("../furniture/Recipe")
local Openings = require("./Openings")

local EPS = 1e-6
local MIN_PIER = 0.05 -- wall left between two openings, meters

local ZoneCheck = {}

function ZoneCheck.problems(zone: Types.ZoneDef): { string }
	local out: { string } = {}
	local function add(msg: string)
		table.insert(out, zone.id .. ": " .. msg)
	end

	-- RoomBuilder: exactly two rooms side by side along x, separated by the interior wall
	if #zone.rooms ~= 2 then
		add("needs exactly two rooms")
		return out
	end
	local first, second = zone.rooms[1], zone.rooms[2]
	local midLine = first.min.x + first.size.x
	if math.abs(second.min.x - (midLine + zone.interiorThickness)) > EPS then
		add("second room must start one interior thickness east of the first")
	end
	if first.min.x ~= 0 or first.min.z ~= 0 or second.min.z ~= 0 then
		add("rooms must start at z 0 and the first at x 0")
	end
	if first.size.z ~= second.size.z or math.abs(zone.size.z - first.size.z) > EPS then
		add("rooms and zone must share one depth")
	end
	if math.abs(zone.size.x - (second.min.x + second.size.x)) > EPS then
		add("zone size x must end at the second room's east edge")
	end

	local rooms: { [string]: boolean } = {}
	for _, r in zone.rooms do
		rooms[r.id] = true
	end
	local seen: { [string]: boolean } = {}
	for _, w in zone.walls do
		if seen[w.id] then
			add("duplicate wall " .. w.id)
		end
		seen[w.id] = true
		if not rooms[w.room] then
			add("wall " .. w.id .. " names an unknown room")
		end
		if (w.normal.x == 0) == (w.normal.z == 0) or math.abs(w.normal.x) + math.abs(w.normal.z) ~= 1 then
			add("wall " .. w.id .. " normal is not axis aligned")
		end
		-- RoomBuilder assumes every inside end of a Z-normal wall touches the interior wall
		if w.normal.x == 0 then
			for _, p in { w.a, w.b } do
				local atEdge = math.abs(p.x) < EPS or math.abs(p.x - zone.size.x) < EPS
				local atMid = math.abs(p.x - midLine) < EPS or math.abs(p.x - second.min.x) < EPS
				if not atEdge and not atMid then
					add("wall " .. w.id .. " ends away from the zone edge and the interior wall")
				end
			end
		end
		-- openings: exterior walls only, inside the wall, clear of each other and the wall ends
		if w.openings then
			local dx, dz = w.b.x - w.a.x, w.b.z - w.a.z
			local len = math.sqrt(dx * dx + dz * dz)
			if w.interior == true and #w.openings > 0 then
				add("wall " .. w.id .. " is interior and cannot hold openings")
			end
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
				if o.sill + o.height > zone.wallHeight + EPS then
					add(tag .. " is taller than the wall")
				end
				prevHi = hi
			end
		end
	end

	local itemIds: { [string]: boolean } = {}
	local items = zone.startItems or {}
	for _, p in items do
		itemIds[p.id] = true
	end
	for _, p in items do
		local others: { Types.Placement } = {}
		for _, o in items do
			if o.id ~= p.id then
				table.insert(others, o)
			end
		end
		local reason, other = Grid.check(zone, Recipe.footprintOf, others, p, nil, Recipe.mountInfo)
		if reason ~= "ok" then
			add(("start item %s fails the grid rules: %s %s"):format(p.id, reason, tostring(other)))
		end
	end
	local surfaces: { [string]: boolean } = {}
	for _, s in zone.startSurfaces or {} do
		surfaces[s.id] = true
	end
	for _, f in zone.fixes or {} do
		if not itemIds[f.target] and not surfaces[f.target] then
			add("fix " .. f.id .. " targets nothing: " .. f.target)
		end
	end
	return out
end

return ZoneCheck
