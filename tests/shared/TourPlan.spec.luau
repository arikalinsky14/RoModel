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

	t.test("every bath walk reaches the bath room centre, or its deepest free cell", function()
		local room: Types.RoomRect? = nil
		for _, r in geo.zone.rooms do
			if r.id == "bath" then
				room = r
			end
		end
		local bath = room :: Types.RoomRect
		local cx, cz = bath.min.x + bath.size.x / 2, bath.min.z + bath.size.z / 2
		local base = TourPlan.startRects(Zones.get("bath"))
		local function covered(o: { TourPath.Rect }, x: number, z: number): boolean
			for _, r in o do
				if x >= math.min(r.x0, r.x1) and x <= math.max(r.x0, r.x1) then
					if z >= math.min(r.z0, r.z1) and z <= math.max(r.z0, r.z1) then
						return true
					end
				end
			end
			return false
		end
		for round = 1, 12 do
			for index = 0, 3 do
				-- the start items plus up to three items a player could have left in the room
				local obstacles = table.clone(base)
				local state = round * 7919 + index * 104729
				local function rnd(): number
					state = (state * 1103515245 + 12345) % 2147483648
					return state / 2147483648
				end
				for _ = 1, math.floor(rnd() * 4) do
					table.insert(
						obstacles,
						TourShot.obstacle(
							bath.min.x + rnd() * bath.size.x,
							bath.min.z + rnd() * bath.size.z,
							0.6,
							0.6,
							0
						)
					)
				end
				-- the nearest free spot to the centre, on the 0.15 m grid
				local goal = math.huge
				for gz = 0, math.floor(bath.size.z / GRID) - 1 do
					for gx = 0, math.floor(bath.size.x / GRID) - 1 do
						local x, z = bath.min.x + (gx + 0.5) * GRID, bath.min.z + (gz + 0.5) * GRID
						if not covered(obstacles, x, z) then
							goal = math.min(goal, math.sqrt((x - cx) ^ 2 + (z - cz) ^ 2))
						end
					end
				end
				local path = live(geo, "bath", round, index, obstacles, false)
				local best = math.huge
				for _, s in path.samples do
					best = math.min(best, math.sqrt((s.x - cx) ^ 2 + (s.z - cz) ^ 2))
				end
				t.ok(
					best <= math.max(goal, 0) + 0.6,
					"round " .. round .. " index " .. index .. " gets within " .. best .. " (free spot " .. goal .. ")"
				)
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

	t.test("walks go deep: the route comes near the middle of every indoor room it visits", function()
		for _, scope in { "kitchen", "living", "bath" } :: { Types.ScopeId } do
			local sum, n, worst = 0, 0, 0
			for round = 1, 12 do
				for index = 0, 3 do
					local path = live(geo, scope, round, index, TourPlan.startRects(Zones.get(scope)), false)
					for _, r in geo.zone.rooms do
						if table.find(path.rooms, r.id) and r.outdoor ~= true and r.size.x * r.size.z > 5 then
							local cx, cz = r.min.x + r.size.x / 2, r.min.z + r.size.z / 2
							local best = math.huge
							for _, smp in path.samples do
								if
									smp.x >= r.min.x
									and smp.x <= r.min.x + r.size.x
									and smp.z >= r.min.z
									and smp.z <= r.min.z + r.size.z
								then
									best = math.min(best, math.sqrt((smp.x - cx) ^ 2 + (smp.z - cz) ^ 2))
								end
							end
							local ratio = best / (math.min(r.size.x, r.size.z) / 2)
							sum += ratio
							n += 1
							worst = math.max(worst, ratio)
						end
					end
				end
			end
			t.ok(n > 0, scope .. " has rooms")
			t.ok(sum / n <= 0.4, scope .. " mean closest approach " .. sum / n)
			if scope == "bath" then
				t.ok(worst <= 0.5, "bath worst " .. worst)
			end
		end
	end)
end
