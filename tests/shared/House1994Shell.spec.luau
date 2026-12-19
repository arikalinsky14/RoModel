--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local Units = require("../../src/shared/Units")
local CellMap = require("../../src/shared/house/CellMap")
local RoomGraph = require("../../src/shared/house/RoomGraph")
local Shell = require("../../src/shared/house/House1994Shell")
local House = require("../../src/shared/house/House1994")
local HouseCheck = require("../../src/shared/house/HouseCheck")

local GRID = Units.GRID

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end

local function build(): (CellMap.Map, RoomGraph.Graph)
	local edits = CellMap.noEdits()
	return CellMap.build(Shell, edits), RoomGraph.build(Shell, edits)
end

local function roomById(g: RoomGraph.Graph, id: string): Types.RoomInfo?
	for _, r in g.rooms do
		if r.id == id then
			return r
		end
	end
	return nil
end

-- Bounding size of a room in cells.
local function extent(r: Types.RoomInfo): (number, number)
	local x0, z0, x1, z1 = math.huge, math.huge, -math.huge, -math.huge
	for _, k in r.cells do
		local x, z = Units.keyCell(k)
		x0, x1 = math.min(x0, x), math.max(x1, x)
		z0, z1 = math.min(z0, z), math.max(z1, z)
	end
	return x1 - x0 + 1, z1 - z0 + 1
end

return function(t: T.Api)
	t.test("every seed is on a floor cell and in its own room", function()
		local map, g = build()
		local seen: { [string]: boolean } = {}
		for _, seed in Shell.seeds do
			if seed.outdoor ~= true then
				t.eq(CellMap.kindAt(map, seed.cell.x, seed.cell.z), "floor", seed.id .. " floor")
			end
			t.eq(RoomGraph.roomAt(g, seed.cell.x, seed.cell.z), seed.id, seed.id .. " room")
			t.ok(not seen[seed.id], "unique " .. seed.id)
			seen[seed.id] = true
			t.ok(
				string.sub(seed.id, 1, 6) ~= "strip_"
					and string.sub(seed.id, 1, 5) ~= "door_"
					and string.sub(seed.id, 1, 5) ~= "room_",
				"reserved prefix " .. seed.id
			)
		end
	end)

	t.test("exactly one seed per room, no seedless rooms", function()
		local _, g = build()
		t.eq(#g.rooms, #Shell.seeds)
		for _, r in g.rooms do
			t.eq(#r.seeds, 1, r.id .. " seeds")
			t.ok(string.sub(r.id, 1, 5) ~= "room_", "seedless " .. r.id)
		end
	end)

	t.test("runs are ordered, axis aligned and inside the grid", function()
		local ids: { [string]: boolean } = {}
		for _, r in Shell.runs do
			t.ok(not ids[r.id], "unique run " .. r.id)
			ids[r.id] = true
			t.ok(r.a.x == r.b.x or r.a.z == r.b.z, "axis " .. r.id)
			t.ok(r.a.x <= r.b.x and r.a.z <= r.b.z, "a <= b " .. r.id)
			t.ok(r.a.x >= 0 and r.a.z >= 0 and r.b.x < Shell.cells.x and r.b.z < Shell.cells.z, "grid " .. r.id)
		end
	end)

	t.test("doors are sized and pass HouseCheck's door rules", function()
		for _, d in Shell.doors do
			t.ok(d.width == 5 or d.width == 6 or d.width == 8, "width " .. d.id)
		end
		-- overlap, run end gap, id clashes and two-room rules live in HouseCheck
		local def = copy(House) :: Types.HouseDef
		for _, p in HouseCheck.problems(def) do
			t.ok(string.find(p, "door", 1, true) == nil, p)
		end
	end)

	t.test("every room is reachable from the entry through doors", function()
		local map, g = build()
		local byId: { [string]: Types.RunDef } = {}
		for _, r in Shell.runs do
			byId[r.id] = r
		end
		local adj: { [string]: { string } } = {}
		for _, seed in Shell.seeds do
			adj[seed.id] = {}
		end
		for _, d in Shell.doors do
			local r = byId[d.run]
			local horizontal = r.a.z == r.b.z
			local x = if horizontal then r.a.x + d.at else r.a.x
			local z = if horizontal then r.a.z else r.a.z + d.at
			t.eq(CellMap.kindAt(map, x, z), "door", d.id .. " cell")
			local rx0, rz0, rx1, rz1 = x, z - 1, x, z + 1
			if not horizontal then
				rx0, rz0, rx1, rz1 = x - 1, z, x + 1, z
			end
			local ra, rb = RoomGraph.roomAt(g, rx0, rz0), RoomGraph.roomAt(g, rx1, rz1)
			t.ok(ra ~= nil and rb ~= nil and ra ~= rb, "two rooms at " .. d.id)
			if ra ~= nil and rb ~= nil then
				table.insert(adj[ra], rb)
				table.insert(adj[rb], ra)
			end
		end
		local seen: { [string]: boolean } = { entry = true }
		local queue = { "entry" }
		local head = 1
		while head <= #queue do
			local cur = queue[head]
			head += 1
			for _, n in adj[cur] do
				if not seen[n] then
					seen[n] = true
					table.insert(queue, n)
				end
			end
		end
		for _, seed in Shell.seeds do
			-- the deck (outdoor, phase 7) is reached through the sliding door, not a cell door
			t.ok(seen[seed.id] == true or seed.outdoor == true, "reachable " .. seed.id)
		end
	end)

	t.test("floor area is in the target band", function()
		local _, g = build()
		local floor = 0
		for _, r in g.rooms do
			if r.outdoor ~= true then
				floor += #r.cells
			end
		end
		local gross = Shell.cells.x * Shell.cells.z * GRID * GRID
		t.ok(gross >= 130 and gross <= 160, "gross m2 " .. gross)
		t.ok(floor * GRID * GRID >= 130 and floor * GRID * GRID <= 160, "floor m2 " .. floor * GRID * GRID)
	end)

	t.test("room sizes", function()
		local _, g = build()
		local function size(id: string): (number, number)
			local r = roomById(g, id)
			t.ok(r ~= nil, id)
			return extent(r :: Types.RoomInfo)
		end
		for _, id in { "bed_2", "bed_3" } do
			local w, h = size(id)
			t.ok(w >= 20 and h >= 20, id .. " at least 3.0 x 3.0")
		end
		local mw, mh = size("bed_main")
		t.ok(mw >= 26 and mh >= 26, "main at least 3.9 x 3.9")
		-- phase 4 pairs stay rectangles (cells equal bounding box)
		for _, id in { "kitchen", "dining", "living", "entry", "bath", "hall" } do
			local w, h = size(id)
			local r = roomById(g, id) :: Types.RoomInfo
			t.eq(#r.cells, w * h, id .. " rectangle")
		end
		local kw, kh = size("kitchen")
		t.eq(kw, 36)
		t.eq(kh, 28)
		local dw, dh = size("dining")
		t.eq(dw, 28)
		t.eq(dh, 28)
	end)

	t.test("kitchen to dining is load bearing, kitchen to living is not", function()
		local bearing: { [string]: boolean } = {}
		for _, r in Shell.runs do
			bearing[r.id] = r.loadBearing == true
		end
		t.ok(bearing.w_dining_kitchen)
		t.ok(not bearing.w_living_kitchen)
	end)

	t.test("exterior walls: windows in the right rooms, frosted baths, front door and sliding door", function()
		local windows: { [string]: number } = {}
		local frosted: { [string]: boolean } = {}
		local doorsByRoom: { [string]: number } = {}
		for _, w in Shell.exterior do
			local len = math.abs((w.b.x - w.a.x) + (w.b.z - w.a.z))
			for _, o in w.openings or {} do
				t.ok(o.along - o.width / 2 >= 0 and o.along + o.width / 2 <= len + 1e-9, "inside wall " .. w.id)
				if o.kind == "window" then
					windows[w.room] = (windows[w.room] or 0) + 1
					if o.frosted then
						frosted[w.room] = true
					end
				else
					doorsByRoom[w.room] = (doorsByRoom[w.room] or 0) + 1
				end
			end
		end
		for _, id in { "bed_main", "bed_2", "bed_3", "living", "kitchen", "dining" } do
			t.ok((windows[id] or 0) >= 1, "window " .. id)
		end
		t.ok(frosted.bath and frosted.ensuite, "frosted baths")
		t.ok(doorsByRoom.entry == 1 and doorsByRoom.dining == 1 and doorsByRoom.laundry == 1, "exterior doors")
		t.eq(Shell.wallHeight, 2.4)
		t.ok(Shell.lot.garage ~= nil and Shell.lot.deck ~= nil, "lot features")
	end)
end
