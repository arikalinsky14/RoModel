--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local Units = require("../../src/shared/Units")
local House = require("../../src/shared/house/House1994")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local RoomGraph = require("../../src/shared/house/RoomGraph")
local CellMap = require("../../src/shared/house/CellMap")
local TourPath = require("../../src/shared/round/TourPath")
local TourShot = require("../../src/shared/round/TourShot")

local GRID = Units.GRID
local SCOPES: { Types.ScopeId } = { "kitchen", "living", "bath" }

local function geoWith(edits: Types.WallEdits?): HouseGeo.Geo
	return HouseGeo.build(House, edits)
end

local function scopeOf(geo: HouseGeo.Geo, id: Types.ScopeId): { string }
	-- the tour does not visit outdoor rooms yet (phase 7 task 3 routes it through the sliding door)
	local outdoor: { [string]: boolean } = {}
	for _, r in geo.zone.rooms do
		if r.outdoor == true then
			outdoor[r.id] = true
		end
	end
	local out: { string } = {}
	for _, room in HouseGeo.scopeRooms(geo, House.scopes[id].seeds) do
		if not outdoor[room] then
			table.insert(out, room)
		end
	end
	return out
end

local function build(
	geo: HouseGeo.Geo,
	rooms: { string },
	seed: number | string,
	opts: TourPath.Options?
): TourPath.Path
	local path = TourPath.build(geo, rooms, seed, opts)
	assert(path ~= nil, "path expected")
	return path
end

local function kindAt(geo: HouseGeo.Geo, x: number, z: number): number
	local map = geo.graph.map
	local cx, cz = math.floor(x / GRID), math.floor(z / GRID)
	if cx < 0 or cz < 0 or cx >= map.w or cz >= map.h then
		return 0
	end
	return map.kinds[cz * map.w + cx + 1]
end

-- distance from a point to the nearest wall or outside cell, metres (cell edge based)
local function wallDist(geo: HouseGeo.Geo, x: number, z: number): number
	local best = math.huge
	local map = geo.graph.map
	local cx, cz = math.floor(x / GRID), math.floor(z / GRID)
	for dz = -8, 8 do
		for dx = -8, 8 do
			local k = kindAt(geo, (cx + dx + 0.5) * GRID, (cz + dz + 0.5) * GRID)
			if k ~= CellMap.FLOOR and k ~= CellMap.DOOR then
				-- distance to that cell's box
				local x0, z0 = (cx + dx) * GRID, (cz + dz) * GRID
				local qx = math.max(x0 - x, 0, x - (x0 + GRID))
				local qz = math.max(z0 - z, 0, z - (z0 + GRID))
				best = math.min(best, math.sqrt(qx * qx + qz * qz))
			end
		end
	end
	local _ = map
	return best
end

local function roomOfPoint(geo: HouseGeo.Geo, x: number, z: number): string?
	return RoomGraph.roomAt(geo.graph, math.floor(x / GRID), math.floor(z / GRID))
end

local function checkInside(t: T.Api, geo: HouseGeo.Geo, path: TourPath.Path, label: string)
	for i, s in path.samples do
		local k = kindAt(geo, s.x, s.z)
		if k ~= CellMap.FLOOR and k ~= CellMap.DOOR then
			error(string.format("%s: sample %d (%.2f, %.2f) is not floor", label, i, s.x, s.z), 2)
		end
	end
	t.ok(#path.samples > 0, label .. " has samples")
end

local function visitedRooms(geo: HouseGeo.Geo, path: TourPath.Path): { [string]: boolean }
	local seen: { [string]: boolean } = {}
	for _, s in path.samples do
		local r = roomOfPoint(geo, s.x, s.z)
		if r ~= nil then
			seen[r] = true
		end
	end
	return seen
end

local function removed(ids: { string }): Types.WallEdits
	local e = CellMap.noEdits()
	for _, id in ids do
		e.removed[id] = true
	end
	return e
end

return function(t: T.Api)
	t.test("every scope: inside floor cells and every scope room is visited", function()
		local geo = geoWith()
		for _, id in SCOPES do
			local rooms = scopeOf(geo, id)
			local path = build(geo, rooms, 11)
			checkInside(t, geo, path, id)
			local seen = visitedRooms(geo, path)
			for _, r in rooms do
				t.ok(seen[r] == true, id .. " visits " .. r)
			end
			t.eq(#path.skipped, 0, id .. " skips nothing")
			t.eq(#path.rooms, #rooms, id .. " room count")
		end
	end)

	t.test("keeps 0.35 m from walls away from doorways and tight corners", function()
		local geo = geoWith()
		for _, id in SCOPES do
			local path = build(geo, scopeOf(geo, id), 5)
			local near = 0
			for _, s in path.samples do
				if wallDist(geo, s.x, s.z) < 0.35 - 0.02 then
					-- allowed only inside a doorway (its cells or right beside them)
					local nearDoor = false
					for _, dw in geo.zone.doorways :: { [string]: Types.Doorway } do
						if math.abs(dw.center.x - s.x) < 1.0 and math.abs(dw.center.z - s.z) < 1.0 then
							nearDoor = true
						end
					end
					if not nearDoor then
						near += 1
					end
				end
			end
			t.eq(near, 0, id .. " samples closer than 0.35 m to a wall")
		end
	end)

	t.test("passes doorways through their centre", function()
		local geo = geoWith()
		for _, id in SCOPES do
			local path = build(geo, scopeOf(geo, id), 3)
			t.ok(#path.doors > 0, id .. " uses a doorway")
			for _, doorId in path.doors do
				local dw = (geo.zone.doorways :: { [string]: Types.Doorway })[doorId]
				local best = math.huge
				for _, s in path.samples do
					best = math.min(best, math.sqrt((s.x - dw.center.x) ^ 2 + (s.z - dw.center.z) ^ 2))
				end
				t.ok(best < 0.06, doorId .. " centre missed by " .. best)
			end
		end
	end)

	t.test("starts on the first stand point inside the scope: no jump at the start", function()
		local geo = geoWith()
		for _, id in SCOPES do
			local rooms = scopeOf(geo, id)
			for seed = 1, 6 do
				local path = build(geo, rooms, seed)
				local first, second = path.samples[1], path.samples[2]
				local room = roomOfPoint(geo, first.x, first.z)
				t.ok(
					room ~= nil and table.find(rooms, room) ~= nil,
					id .. " starts in the scope, in " .. tostring(room)
				)
				t.ok(
					math.sqrt((first.x - second.x) ^ 2 + (first.z - second.z) ^ 2) < 0.2,
					id .. " seed " .. seed .. ": the first step is one sample, not a cut"
				)
				local at0 = TourPath.at(path, 0, 13)
				t.near(at0.x, first.x, 1e-9)
				t.near(at0.z, first.z, 1e-9)
				for i = 2, #path.samples do
					local a, b = path.samples[i - 1], path.samples[i]
					t.ok(math.sqrt((a.x - b.x) ^ 2 + (a.z - b.z) ^ 2) < 0.2, id .. " seed " .. seed .. " has no cut")
				end
			end
		end
	end)

	t.test("a small zone differs per slot: the bath is not the same route in every house", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "bath")
		local opts: TourPath.Options = {
			focus = nil,
			obstacles = nil,
			eagerClear = nil,
			maxLength = TourPath.maxLengthFor(13),
			minLength = TourPath.lengthFor(13),
		}
		local seen: { [string]: boolean } = {}
		local routes = 0
		local starts: { { x: number, z: number } } = {}
		for slot = 0, 3 do
			local p = build(geo, rooms, 3 * 100 + slot, opts)
			table.insert(starts, { x = p.samples[1].x, z = p.samples[1].z })
			local key = string.format("%.2f,%.2f|%.2f|%d", p.samples[1].x, p.samples[1].z, p.length, #p.samples)
			if not seen[key] then
				seen[key] = true
				routes += 1
			end
		end
		t.ok(routes >= 3, "only " .. routes .. " distinct bath routes in 4 slots")
		local apart = 0
		for i = 1, #starts do
			for j = i + 1, #starts do
				apart = math.max(apart, math.sqrt((starts[i].x - starts[j].x) ^ 2 + (starts[i].z - starts[j].z) ^ 2))
			end
		end
		t.ok(apart >= 0.3, string.format("bath start points are only %.2f m apart at most", apart))
	end)

	t.test("routes vary with the seed", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "living")
		local seen: { [string]: boolean } = {}
		local count = 0
		for seed = 1, 12 do
			local p = build(geo, rooms, seed)
			local key = string.format("%.1f,%.1f|%.1f,%.1f", p.samples[1].x, p.samples[1].z, p.length, #p.samples)
			if not seen[key] then
				seen[key] = true
				count += 1
			end
		end
		t.ok(count >= 3, "only " .. count .. " distinct routes in 12 seeds")
	end)

	t.test("maxLength rebuilds with fewer rooms, the focus room stays", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "living")
		local focus = { x = 0, z = 0 }
		for _, r in geo.graph.rooms do
			if r.id == rooms[1] then
				focus = { x = (r.rects[1].x0 + 0.5) * GRID, z = (r.rects[1].z0 + 0.5) * GRID }
			end
		end
		local full =
			build(geo, rooms, 3, { focus = focus, obstacles = nil, eagerClear = nil, maxLength = nil, minLength = nil })
		local cut =
			build(geo, rooms, 3, { focus = focus, obstacles = nil, eagerClear = nil, maxLength = 1, minLength = nil })
		t.ok(cut.length <= full.length + 1e-6, "no longer than the full route")
		t.ok(#cut.rooms <= #full.rooms)
		t.ok(#cut.rooms >= 1)
	end)

	t.test("minLength: a short route lingers until it is long enough, same seed same route", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "bath")
		local short = build(geo, rooms, 2)
		local want = TourPath.lengthFor(13)
		local opts: TourPath.Options =
			{ focus = nil, obstacles = nil, eagerClear = nil, maxLength = nil, minLength = want }
		local long = build(geo, rooms, 2, opts)
		t.ok(short.length < want, "premise: the plain route is short")
		t.ok(long.length > short.length, "lingers")
		t.eq(long.samples, build(geo, rooms, 2, opts).samples)
		checkInside(t, geo, long, "linger")
	end)

	t.test("cruise 0.7 m/s, a long one is capped by maxLengthFor", function()
		local geo = geoWith()
		local path = build(geo, scopeOf(geo, "bath"), 2)
		local cruise = TourPath.walkTime(path)
		t.near(TourPath.cruiseSpeed(path, cruise), 0.7, 1e-6)
		t.near(TourPath.at(path, cruise, cruise).s, path.length, 1e-6)
		t.ok(TourPath.at(path, cruise / 2, cruise).s < path.length)
		t.near(TourPath.maxLengthFor(13), 1.2 * 13 * 0.92, 1e-9)
	end)

	t.test("a short route fills the slot: slowed to 0.35 m/s, then a look-around, never a frozen hold", function()
		local geo = geoWith()
		local path = build(geo, scopeOf(geo, "bath"), 2)
		local cruise, slow = TourPath.walkTime(path), TourPath.slowTime(path)
		t.near(slow, cruise * 0.7 / 0.35, 1e-6)
		-- a slot between cruise and slow time: the walk stretches over the whole slot
		local mid = (cruise + slow) / 2
		t.ok(TourPath.cruiseSpeed(path, mid) < 0.7 and TourPath.cruiseSpeed(path, mid) > 0.35)
		t.near(TourPath.at(path, mid, mid).s, path.length, 1e-6)
		t.ok(TourPath.at(path, mid * 0.9, mid).s < path.length, "still walking late in the slot")
		-- a slot longer than the slowest walk: speed floor, then the look direction keeps turning
		local duration = slow + 8
		t.near(TourPath.cruiseSpeed(path, duration), 0.35, 1e-6)
		local atEnd = TourPath.at(path, slow, duration)
		local later = TourPath.at(path, slow + 4, duration)
		local last = TourPath.at(path, duration, duration)
		t.near(atEnd.s, path.length, 1e-6)
		t.near(later.x, atEnd.x, 1e-9)
		t.near(last.z, atEnd.z, 1e-9)
		local function yaw(s: TourPath.Sample): number
			return math.atan2(s.dz, s.dx)
		end
		local function wrap(a: number): number
			return math.atan2(math.sin(a), math.cos(a))
		end
		t.near(math.abs(wrap(yaw(later) - yaw(atEnd))), math.rad(20) * 4, 1e-6)
		t.near(math.abs(wrap(yaw(last) - yaw(later))), math.rad(20) * 4, 1e-6)
		-- same turn direction while it sweeps
		t.near(wrap(yaw(later) - yaw(atEnd)), wrap(yaw(last) - yaw(later)), 1e-6)
		t.near(later.dx * later.dx + later.dz * later.dz, 1, 1e-6, "unit look")
	end)

	t.test("tick is called while building and never changes the route", function()
		local geo = geoWith()
		for _, id in SCOPES do
			local rooms = scopeOf(geo, id)
			local plain = build(geo, rooms, 5)
			local calls = 0
			local opts: TourPath.Options = {
				focus = nil,
				obstacles = nil,
				eagerClear = nil,
				maxLength = nil,
				minLength = nil,
				tick = function()
					calls += 1
				end,
			}
			local ticked = build(geo, rooms, 5, opts)
			t.ok(calls > 20, id .. " ticks while building (" .. calls .. ")")
			t.eq(ticked.samples, plain.samples)
			t.eq(ticked.waypoints, plain.waypoints)
		end
	end)

	t.test("deterministic per seed, seeds can differ", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "bath")
		local a, b = build(geo, rooms, "r12:3"), build(geo, rooms, "r12:3")
		t.eq(a.waypoints, b.waypoints)
		t.eq(a.samples, b.samples)
		t.eq(a.length, b.length)
		for seed = 1, 12 do
			t.eq(build(geo, rooms, seed).samples, build(geo, rooms, seed).samples, "seed " .. seed)
		end
	end)

	t.test("time scaling fits any duration", function()
		local geo = geoWith()
		local path = build(geo, scopeOf(geo, "kitchen"), 2)
		for _, d in { 5, 13, 40 } do
			local s0 = TourPath.at(path, 0, d)
			local s1 = TourPath.at(path, d, d)
			local over = TourPath.at(path, d * 3, d)
			t.near(s0.s, 0, 1e-9)
			t.near(s1.s, path.length, 1e-6)
			t.near(over.s, path.length, 1e-6)
			t.near(TourPath.at(path, -4, d).s, 0, 1e-9)
			local prev = -1
			for k = 0, 40 do
				local s = TourPath.at(path, d * k / 40, d)
				t.ok(s.s >= prev - 1e-9, "monotonic")
				prev = s.s
				t.near(s.dx * s.dx + s.dz * s.dz, 1, 1e-6, "unit look")
			end
		end
		t.ok(TourPath.cruiseSpeed(path, 10) >= TourPath.cruiseSpeed(path, 20))
	end)

	t.test("ends facing the focus", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "kitchen")
		local room
		for _, r in geo.graph.rooms do
			if r.id == "kitchen" then
				room = r
			end
		end
		local rect = room.rects[1]
		local focus = { x = (rect.x0 + rect.x1 + 1) / 2 * GRID, z = (rect.z0 + rect.z1 + 1) / 2 * GRID }
		local path = build(geo, rooms, 4, { focus = focus })
		local last = path.samples[#path.samples]
		local dx, dz = focus.x - last.x, focus.z - last.z
		local len = math.sqrt(dx * dx + dz * dz)
		t.ok(len > 0.5, "stands off the focus")
		t.ok((dx * last.dx + dz * last.dz) / len > 0.99, "faces the focus")
		t.eq(roomOfPoint(geo, last.x, last.z), "kitchen", "ends in the focus room")
		checkInside(t, geo, path, "focus")
	end)

	t.test("works on an edited house: wall removed", function()
		local geo0 = geoWith()
		for _, id in SCOPES do
			local e = removed({ "w_bath_hall" })
			local geo = geoWith(e)
			local rooms = scopeOf(geo, id)
			local path = build(geo, rooms, 6)
			checkInside(t, geo, path, id .. " removed")
			local seen = visitedRooms(geo, path)
			for _, r in rooms do
				t.ok(seen[r] == true, id .. " visits " .. r)
			end
		end
		local _ = geo0
		-- the bath scope merges: fewer rooms than before
		t.ok(#scopeOf(geoWith(removed({ "w_bath_hall" })), "bath") <= #scopeOf(geo0, "bath"))
	end)

	t.test("works on an edited house: wall added", function()
		local e = CellMap.noEdits()
		table.insert(e.added, { id = "n1", a = { x = 70, z = 40 }, b = { x = 70, z = 50 } })
		local geo = geoWith(e)
		for _, id in SCOPES do
			local rooms = scopeOf(geo, id)
			local path = build(geo, rooms, 8)
			checkInside(t, geo, path, id .. " added")
			local seen = visitedRooms(geo, path)
			for _, r in rooms do
				t.ok(seen[r] == true or table.find(path.skipped, r) ~= nil, id .. " accounts for " .. r)
			end
		end
	end)

	t.test("item footprints are avoided when the room allows", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "living")
		local plain = build(geo, rooms, 1)
		-- block a box on the plain path, at the sample farthest from every waypoint
		local mid = plain.samples[1]
		local farthest = -1
		for _, s in plain.samples do
			local near = math.huge
			for _, w in plain.waypoints do
				near = math.min(near, math.sqrt((s.x - w.x) ^ 2 + (s.z - w.z) ^ 2))
			end
			if near > farthest then
				farthest, mid = near, s
			end
		end
		local box = { x0 = mid.x - 0.3, z0 = mid.z - 0.3, x1 = mid.x + 0.3, z1 = mid.z + 0.3 }
		local path = build(geo, rooms, 1, { obstacles = { box } })
		checkInside(t, geo, path, "obstacle")
		local inside = 0
		for _, s in path.samples do
			if s.x > box.x0 and s.x < box.x1 and s.z > box.z0 and s.z < box.z1 then
				inside += 1
			end
		end
		t.eq(inside, 0, "samples inside the footprint")
	end)

	t.test("degenerate: one room scope, empty scope, unknown room", function()
		local geo = geoWith()
		local one = build(geo, { "bath" }, 3)
		checkInside(t, geo, one, "one room")
		t.eq(one.rooms, { "bath" })
		t.eq(TourPath.build(geo, {}, 1), nil)
		t.eq(TourPath.build(geo, { "nowhere" }, 1), nil)
		local dup = build(geo, { "bath", "bath" }, 3)
		t.eq(dup.rooms, { "bath" })
		-- a zero length path still plays
		local s = TourPath.at(one, 1, 0)
		t.ok(s ~= nil)
	end)

	t.test("degenerate: every room of the house, tiny rooms", function()
		local geo = geoWith()
		local all: { string } = {}
		local tiny = 0
		for _, r in geo.graph.rooms do
			if r.outdoor == true then
				continue -- the tour skips outdoor rooms for now
			end
			table.insert(all, r.id)
			if #r.cells < 400 then
				tiny += 1
			end
		end
		local path = build(geo, all, 21)
		checkInside(t, geo, path, "whole house")
		t.eq(#path.rooms + #path.skipped, #all)
		for _, r in geo.graph.rooms do
			if #r.cells < 400 then
				local one = build(geo, { r.id }, 2)
				checkInside(t, geo, one, "tiny " .. r.id)
				t.ok(#one.rooms == 1 or #one.skipped == 1)
			end
		end
		t.ok(tiny >= 0)
	end)

	t.test("NaN and infinite seeds fall back to seed 0", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "kitchen")
		local zero = build(geo, rooms, 0).samples
		t.eq(build(geo, rooms, 0 / 0).samples, zero, "nan")
		t.eq(build(geo, rooms, math.huge).samples, zero, "inf")
		t.eq(build(geo, rooms, -math.huge).samples, zero, "-inf")
	end)

	t.test("lazy clearance gives the same path as computing every cell", function()
		local geo = geoWith()
		for _, id in SCOPES do
			local rooms = scopeOf(geo, id)
			for _, seed in { 1, 7, "r3:2" } do
				local lazy = build(geo, rooms, seed)
				local eager = build(geo, rooms, seed, { eagerClear = true })
				t.eq(lazy.samples, eager.samples, id .. " samples " .. tostring(seed))
				t.eq(lazy.waypoints, eager.waypoints, id .. " waypoints")
				t.eq(lazy.rooms, eager.rooms, id .. " rooms")
			end
		end
	end)

	t.test("scope rooms crossed on the way count as visited once", function()
		local geo = geoWith()
		local all = {}
		for _, r in geo.graph.rooms do
			table.insert(all, r.id)
		end
		local path = build(geo, all, 9)
		local seen: { [string]: boolean } = {}
		for _, id in path.rooms do
			t.ok(not seen[id], "visited twice: " .. id)
			seen[id] = true
		end
		for _, id in path.skipped do
			t.ok(not seen[id], "visited and skipped: " .. id)
		end
	end)

	t.test("a small zone differs in its view: 3 of 4 slots start facing 45 degrees or more apart", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "bath")
		local function opts(): TourPath.Options
			return {
				focus = TourShot.focusPoint(geo.zone.rooms, rooms),
				obstacles = nil,
				eagerClear = nil,
				maxLength = TourPath.lengthFor(13),
				minLength = TourPath.lengthFor(13),
			}
		end
		for round = 1, 20 do
			local yaws: { number } = {}
			for slot = 0, 3 do
				local p = build(geo, rooms, TourShot.seed(round, slot), opts())
				local first = p.samples[1]
				table.insert(yaws, math.atan2(first.dz, first.dx))
			end
			-- greedy: the most slots whose start yaws are pairwise 45 degrees or more apart
			local picked: { number } = {}
			for _, y in yaws do
				local clash = false
				for _, q in picked do
					local d = math.abs(math.atan2(math.sin(y - q), math.cos(y - q)))
					if d < math.rad(45) then
						clash = true
					end
				end
				if not clash then
					table.insert(picked, y)
				end
			end
			t.ok(#picked >= 3, "round " .. round .. ": only " .. #picked .. " distinct start facings in 4 slots")
		end
	end)

	t.test("start facings follow the tour index, not the slot numbers", function()
		local geo = geoWith()
		local rooms = scopeOf(geo, "bath")
		-- slot sets whose numbers are all alike mod 4 would have shared one quadrant by seed
		local sets = { { 3, 7, 11, 15 }, { 2, 6, 10, 14 }, { 1, 5, 9, 13 }, { 0, 8, 12, 4 }, { 5, 2, 17, 9 } }
		for n, slots in sets do
			local yaws: { number } = {}
			for index, slot in slots do
				local p = build(geo, rooms, TourShot.seed(n, slot), {
					focus = TourShot.focusPoint(geo.zone.rooms, rooms),
					obstacles = nil,
					eagerClear = nil,
					maxLength = TourPath.lengthFor(13),
					minLength = TourPath.lengthFor(13),
					viewIndex = index - 1,
				})
				table.insert(yaws, math.atan2(p.samples[1].dz, p.samples[1].dx))
			end
			local picked = 0
			local kept: { number } = {}
			for _, y in yaws do
				local clash = false
				for _, q in kept do
					if math.abs(math.atan2(math.sin(y - q), math.cos(y - q))) < math.rad(45) then
						clash = true
					end
				end
				if not clash then
					picked += 1
					table.insert(kept, y)
				end
			end
			t.ok(picked >= 3, "set " .. n .. ": only " .. picked .. " distinct start facings")
		end
	end)

	t.test("some walks glance up at the ceiling mid route, and never at the start or end", function()
		local geo = geoWith()
		local ups, level = 0, 0
		for _, id in SCOPES do
			local rooms = scopeOf(geo, id)
			for seed = 100, 130 do
				local p = build(geo, rooms, seed, { focus = TourShot.focusPoint(geo.zone.rooms, rooms) })
				local top = 0
				for _, sm in p.samples do
					top = math.max(top, sm.pitch)
					t.ok(sm.pitch >= 0 and sm.pitch <= math.rad(45), "pitch in range")
					t.near(sm.dx * sm.dx + sm.dz * sm.dz, 1, 1e-6, "unit look")
				end
				t.near(p.samples[1].pitch, 0, 1e-9)
				t.near(p.samples[#p.samples].pitch, 0, 1e-9)
				if top > math.rad(10) then
					ups += 1
				else
					level += 1
				end
			end
		end
		t.ok(ups > 5 and level > 5, ups .. " look up, " .. level .. " stay level")
	end)

	t.test("walks keep to 0.7 m/s: a route that does not fit drops stand points, never rushes", function()
		local geo = geoWith()
		local over, total = 0, 0
		for _, id in SCOPES do
			local rooms = scopeOf(geo, id)
			for seed = 100, 160 do
				local p = build(geo, rooms, seed, {
					focus = TourShot.focusPoint(geo.zone.rooms, rooms),
					maxLength = TourPath.lengthFor(13),
					minLength = TourPath.lengthFor(13),
				})
				local v = TourPath.cruiseSpeed(p, 13)
				total += 1
				if v > 0.7 + 0.02 then
					over += 1
				end
				t.ok(v <= TourPath.MAX_SPEED, "never past the cap")
			end
		end
		t.eq(over, 0, over .. " of " .. total .. " walks above 0.7 m/s")
	end)

	-- Phase 7: the kitchen walk may go out through the sliding door onto the deck.
	local function deckRooms(geo: HouseGeo.Geo): { string }
		return HouseGeo.scopeRooms(geo, House.scopes.kitchen.seeds)
	end
	local DOOR_X0, DOOR_X1 = (30 + 19) * GRID - 0.9, (30 + 19) * GRID + 0.9 -- the 1.8 m sliding door
	local DECK_Z = House.cells.z * GRID

	t.test("a kitchen walk with the deck goes through the sliding door and out onto it", function()
		local geo = geoWith()
		local rooms = deckRooms(geo)
		t.ok(table.find(rooms, "deck") ~= nil, "the deck is in scope")
		for seed = 1, 12 do
			local path = build(geo, rooms, seed)
			t.eq(#path.skipped, 0, "seed " .. seed .. " skips nothing")
			t.ok(visitedRooms(geo, path).deck == true, "seed " .. seed .. " reaches the deck")
			t.ok(table.find(path.rooms, "deck") ~= nil, "seed " .. seed .. " lists the deck")
			-- every sample is inside the house floor or on the deck; the wall line is crossed only in the door span
			local prev: TourPath.Sample? = nil
			for i, smp in path.samples do
				local room = roomOfPoint(geo, smp.x, smp.z)
				t.ok(
					room ~= nil or kindAt(geo, smp.x, smp.z) == CellMap.DOOR,
					"seed " .. seed .. " sample " .. i .. " is in a room or a doorway"
				)
				if prev ~= nil and (prev.z < DECK_Z) ~= (smp.z < DECK_Z) then
					local x = (prev.x + smp.x) / 2
					t.ok(
						x >= DOOR_X0 - 0.05 and x <= DOOR_X1 + 0.05,
						"seed " .. seed .. " crosses at the door, x " .. x
					)
				end
				if room == "deck" then
					t.ok(smp.x > 30 * GRID and smp.x < 86 * GRID and smp.z < 77 * GRID, "inside the deck rect")
				end
				prev = smp
			end
		end
	end)

	t.test("a walk onto the deck lists the sliding door as a gate, one without the deck lists none", function()
		local geo = geoWith()
		local out = build(geo, deckRooms(geo), 3)
		t.ok(#out.gates >= 1, "a gate")
		t.ok(table.find(out.doors, out.gates[1].id) ~= nil, "the gate is a door passed")
		local indoor = build(geo, { "kitchen" }, 3)
		t.eq(#indoor.gates, 0)
	end)

	t.test("the deck walk is deterministic and the same scope without the deck is unchanged", function()
		local geo = geoWith()
		local a, b = build(geo, deckRooms(geo), 7), build(geo, deckRooms(geo), 7)
		t.eq(#a.samples, #b.samples)
		t.eq(a.rooms, b.rooms)
		t.eq(a.doors, b.doors)
		t.near(a.length, b.length, 1e-9)
		local indoor = scopeOf(geo, "kitchen")
		t.ok(table.find(indoor, "deck") == nil, "scopeOf drops the deck")
		local c = build(geo, indoor, 7)
		for _, id in c.rooms do
			t.ok(id ~= "deck", "no deck without it in the list")
		end
	end)

	t.test("a lone deck is a route of its own", function()
		local geo = geoWith()
		local path = build(geo, { "deck" }, 3)
		t.eq(path.rooms, { "deck" })
		for _, smp in path.samples do
			t.eq(roomOfPoint(geo, smp.x, smp.z), "deck")
		end
	end)
end
