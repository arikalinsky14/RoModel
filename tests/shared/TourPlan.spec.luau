--!strict
-- The walk as the showcase builds it (phase 6 task 15e): inputs come from TourPlan, the function
-- ShowcaseTour calls, over the real House1994 with its start items as the bath, living and kitchen
-- houses have them, with and without deck changes.
local T = require("../T")
local Types = require("../../src/shared/Types")
local Units = require("../../src/shared/Units")
local House = require("../../src/shared/house/House1994")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local Zones = require("../../src/shared/zones/Zones")
local TourDoors = require("../../src/shared/round/TourDoors")
local TourPath = require("../../src/shared/round/TourPath")
local TourPlan = require("../../src/shared/round/TourPlan")
local TourShot = require("../../src/shared/round/TourShot")
local Recipe = require("../../src/shared/furniture/Recipe")
local Grid = require("../../src/shared/placement/Grid")

local RoomGraph = require("../../src/shared/house/RoomGraph")

local GRID = Units.GRID
local WALK = 13 -- a 15 s slot: 2 s overhead, then the walk

local function live(
	geo: HouseGeo.Geo,
	scope: Types.ScopeId,
	round: number,
	index: number,
	obstacles: { TourPath.Rect },
	deckRenovated: boolean
): (TourPath.Path, TourPlan.Inputs)
	local inp = TourPlan.inputs(geo, House.scopes[scope].seeds, obstacles, WALK, index, deckRenovated, nil)
	local path = TourPath.build(geo, inp.rooms, TourShot.seed(round, index + 1), inp.opts)
	assert(path ~= nil, "a path")
	return path, inp
end

local function yawOf(p: TourPath.Path): number
	return math.atan2(p.samples[1].dz, p.samples[1].dx)
end

local function apart(a: number, b: number): number
	return math.abs(math.atan2(math.sin(a - b), math.cos(a - b)))
end

local function maxZ(p: TourPath.Path): number
	local m = 0
	for _, s in p.samples do
		m = math.max(m, s.z)
	end
	return m
end

-- the start house's hinged doors of a zone, as DoorSwing reads them off the placed models
type StartDoor = { door: TourDoors.Door, yaw: number, itemId: string, halfW: number }
local function startDoors(scope: Types.ScopeId): { StartDoor }
	local zone = Zones.get(scope)
	local out: { StartDoor } = {}
	for _, p in zone.startItems or {} do
		local info = Recipe.mountInfo(p.itemId)
		local fp = Recipe.footprintOf(p.itemId)
		if info and fp and info.mount == "doorway" then
			local at = Grid.center(p, fp, zone)
			assert(at ~= nil, "door centre")
			local yaw = Grid.angle(p.rot)
			local door = { id = p.id, x = at.x, z = at.z, nx = math.sin(yaw), nz = math.cos(yaw) }
			table.insert(out, { door = door, yaw = yaw, itemId = p.itemId, halfW = fp.x / 2 })
		end
	end
	return out
end

-- degrees of a 100 degree wide view the leaf spans, seen from a sample
local function leafSpan(s: TourPath.Sample, leaf: TourDoors.Leaf): number
	local look = math.atan2(s.dz, s.dx)
	local lo, hi = math.huge, -math.huge
	for i = 0, 40 do
		local k = i / 40
		local a = math.atan2(leaf.az + (leaf.bz - leaf.az) * k - s.z, leaf.ax + (leaf.bx - leaf.ax) * k - s.x)
		local rel = math.atan2(math.sin(a - look), math.cos(a - look))
		if math.abs(rel) <= math.rad(50) then
			lo, hi = math.min(lo, rel), math.max(hi, rel)
		end
	end
	return if hi > lo then math.deg(hi - lo) else 0
end

return function(t: T.Api)
	local geo = HouseGeo.build(House, nil)
	local DECK_Z = House.cells.z * GRID
	-- chair, fire pit and side table on the deck, and a floor-only restain with nothing on it
	local deckItems: { TourPath.Rect } = {
		TourShot.obstacle(55 * GRID, 67 * GRID, 0.6, 0.6, 0),
		TourShot.obstacle(60 * GRID, 68 * GRID, 0.9, 0.9, 0),
		TourShot.obstacle(70 * GRID, 66 * GRID, 0.5, 0.5, 0),
	}

	t.test("a changed deck is a required stop: the walk goes through the sliding door onto it", function()
		local cases: { { obstacles: { TourPath.Rect }, renovated: boolean } } = {
			{ obstacles = deckItems, renovated = false },
			{ obstacles = {}, renovated = true },
			{ obstacles = deckItems, renovated = true },
		}
		for _, c in cases do
			for round = 1, 6 do
				for index = 0, 3 do
					local obstacles = TourPlan.startRects(Zones.get("kitchen"))
					for _, o in c.obstacles do
						table.insert(obstacles, o)
					end
					local path, inp = live(geo, "kitchen", round, index, obstacles, c.renovated)
					t.ok(table.find(inp.rooms, "deck") ~= nil, "the deck is in the walk rooms")
					t.ok(table.find(path.rooms, "deck") ~= nil, "the deck is visited")
					t.ok(#path.gates >= 1, "the sliding door is a gate")
					t.ok(maxZ(path) > DECK_Z + 0.3, "the route reaches the deck, z " .. maxZ(path))
					-- the deck is never dropped, so a long deck route may pass 1.2 m/s a little
					t.ok(TourPath.cruiseSpeed(path, WALK) <= 1.4, "speed " .. TourPath.cruiseSpeed(path, WALK))
				end
			end
		end
	end)

	t.test("an unchanged deck stays off the walk", function()
		local path, inp = live(geo, "kitchen", 1, 0, TourPlan.startRects(Zones.get("kitchen")), false)
		t.ok(table.find(inp.rooms, "deck") == nil)
		t.eq(#path.gates, 0)
	end)

	t.test("bath walks use the hall and walk a route that is not paced", function()
		for round = 1, 12 do
			for index = 0, 3 do
				local path = live(geo, "bath", round, index, TourPlan.startRects(Zones.get("bath")), false)
				-- a short route is not paced back and forth: it walks once, then the camera looks
				-- around slowly for the rest of the slot (TourPath.at)
				t.ok(path.length >= 1, "round " .. round .. " index " .. index .. " walks " .. path.length)
				t.ok(TourPath.cruiseSpeed(path, WALK) >= TourPath.MIN_SPEED - 1e-6, "cruise speed")
				t.ok(table.find(path.rooms, "hall") ~= nil and table.find(path.rooms, "bath") ~= nil, "bath and hall")
			end
		end
	end)

	t.test("consecutive houses start facing 45 degrees or more apart, in every zone", function()
		for _, scope in { "kitchen", "living", "bath" } :: { Types.ScopeId } do
			for round = 1, 12 do
				local prev: number? = nil
				for index = 0, 5 do
					local path = live(geo, scope, round, index, TourPlan.startRects(Zones.get(scope)), false)
					local y = yawOf(path)
					if prev ~= nil then
						t.ok(
							apart(y, prev) >= math.rad(45) - 1e-6,
							scope .. " round " .. round .. " index " .. index .. ": " .. math.deg(apart(y, prev))
						)
					end
					prev = y
				end
			end
		end
	end)

	t.test("some live walks tilt up at least 20 degrees", function()
		for _, scope in { "kitchen", "living", "bath" } :: { Types.ScopeId } do
			local ups, total = 0, 0
			for round = 1, 12 do
				for index = 0, 3 do
					local path = live(geo, scope, round, index, TourPlan.startRects(Zones.get(scope)), false)
					local top = 0
					for _, s in path.samples do
						top = math.max(top, s.pitch)
					end
					total += 1
					if top >= math.rad(20) then
						ups += 1
					end
				end
			end
			t.ok(ups >= total * 0.2, scope .. ": " .. ups .. " of " .. total .. " tilt up")
		end
	end)

	t.test("every doorway a live route passes swings its door", function()
		local seen = 0
		for _, scope in { "kitchen", "living", "bath" } :: { Types.ScopeId } do
			for round = 1, 8 do
				for index = 0, 3 do
					local path = live(geo, scope, round, index, TourPlan.startRects(Zones.get(scope)), false)
					for _, id in path.doors do
						for _, dw in geo.zone.doorways or {} do
							if dw.id == id then
								local door: TourDoors.Door = {
									id = id,
									x = dw.center.x,
									z = dw.center.z,
									nx = if dw.horizontal then 0 else 1,
									nz = if dw.horizontal then 1 else 0,
								}
								local plan = TourDoors.plan(path.samples, { door })
								t.ok(plan[id] ~= nil, scope .. ": door " .. id .. " opens")
								seen += 1
							end
						end
					end
				end
			end
		end
		t.ok(seen > 0, "some route crossed a doorway")
	end)

	t.test("bath walks reverse direction at most once", function()
		-- a reversal: a corner of the route where the heading turns over 150 degrees
		for round = 1, 20 do
			for index = 0, 3 do
				local path = live(geo, "bath", round, index, TourPlan.startRects(Zones.get("bath")), false)
				local pts = path.waypoints
				local n = 0
				local px, pz, have = 0, 0, false
				for i = 2, #pts do
					local dx, dz = pts[i].x - pts[i - 1].x, pts[i].z - pts[i - 1].z
					local d = math.sqrt(dx * dx + dz * dz)
					if d >= 0.05 then
						dx, dz = dx / d, dz / d
						if have and dx * px + dz * pz < math.cos(math.rad(150)) then
							n += 1
						end
						px, pz, have = dx, dz, true
					end
				end
				t.ok(n <= 1, "round " .. round .. " index " .. index .. ": " .. n .. " reversals")
			end
		end
	end)

	t.test("every room is walked to its deep side, not just past the threshold", function()
		for _, scope in { "kitchen", "living", "bath" } :: { Types.ScopeId } do
			for round = 1, 8 do
				for index = 0, 3 do
					local path = live(geo, scope, round, index, TourPlan.startRects(Zones.get(scope)), false)
					t.eq(
						#path.rooms,
						#HouseGeo.scopeRooms(geo, House.scopes[scope].seeds) - (if scope == "kitchen" then 1 else 0)
					)
					for _, room in geo.graph.rooms do
						if table.find(path.rooms, room.id) == nil then
							continue
						end
						local doors: { Types.Doorway } = {}
						for _, id in path.doors do
							local dw = (geo.zone.doorways :: { [string]: Types.Doorway })[id]
							if dw ~= nil and table.find(dw.rooms, room.id) ~= nil then
								table.insert(doors, dw)
							end
						end
						t.ok(#doors > 0, room.id .. " is entered by a door")
						local function off(x: number, z: number): number
							local best = math.huge
							for _, dw in doors do
								best = math.min(best, math.sqrt((x - dw.center.x) ^ 2 + (z - dw.center.z) ^ 2))
							end
							return best
						end
						local reach = 0
						for _, r in room.rects do
							for _, x in { r.x0 * GRID + 0.35, (r.x1 + 1) * GRID - 0.35 } do
								for _, z in { r.z0 * GRID + 0.35, (r.z1 + 1) * GRID - 0.35 } do
									reach = math.max(reach, off(x, z))
								end
							end
						end
						local deepest = 0
						for _, s in path.samples do
							if
								RoomGraph.roomAt(geo.graph, math.floor(s.x / GRID), math.floor(s.z / GRID)) == room.id
							then
								deepest = math.max(deepest, off(s.x, s.z))
							end
						end
						t.ok(
							deepest >= 0.7 * reach,
							string.format(
								"%s %d/%d: %s only %.1f of %.1f m deep",
								scope,
								round,
								index,
								room.id,
								deepest,
								reach
							)
						)
					end
				end
			end
		end
	end)

	t.test("an open door leaf never fills the view on the start house", function()
		local swungSeen = 0
		for _, scope in { "kitchen", "living", "bath" } :: { Types.ScopeId } do
			local doors = startDoors(scope)
			local list: { TourDoors.Door } = {}
			for _, d in doors do
				table.insert(list, d.door)
			end
			for round = 1, 8 do
				for index = 0, 3 do
					local path = live(geo, scope, round, index, TourPlan.startRects(Zones.get(scope)), false)
					local plan = TourDoors.plan(path.samples, list)
					for _, d in doors do
						local angle = plan[d.door.id]
						if angle == nil then
							continue
						end
						swungSeen += 1
						local hx, hz = TourDoors.hinge(d.itemId, d.halfW)
						local leaf = TourDoors.leaf(d.door.x, d.door.z, d.yaw, hx, hz, d.halfW, angle)
						for i, s in path.samples do
							if TourDoors.fade(TourDoors.distance(s.x, s.z, leaf)) < 0.5 then
								local span = leafSpan(s, leaf)
								t.ok(
									span <= 50,
									string.format("%s %s sample %d: leaf spans %.0f", scope, d.door.id, i, span)
								)
							end
						end
					end
				end
			end
		end
		t.ok(swungSeen > 0, "some door swung")
	end)
end
