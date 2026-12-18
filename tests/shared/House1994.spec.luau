--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local House = require("../../src/shared/house/House1994")
local HouseCheck = require("../../src/shared/house/HouseCheck")
local RoomGraph = require("../../src/shared/house/RoomGraph")
local CellMap = require("../../src/shared/house/CellMap")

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

local function broken(): Types.HouseDef
	return copy(House) :: Types.HouseDef
end

local function item(def: Types.HouseDef, id: string): Types.Placement
	for _, p in def.startItems do
		if p.id == id then
			return p
		end
	end
	error("no item " .. id)
end

local function run(def: Types.HouseDef, id: string): Types.RunDef
	for _, r in def.runs do
		if r.id == id then
			return r
		end
	end
	error("no run " .. id)
end

local function has(problems: { string }, needle: string): boolean
	for _, p in problems do
		if string.find(p, needle, 1, true) then
			return true
		end
	end
	return false
end

local function expect(t: T.Api, def: Types.HouseDef, needle: string)
	local problems = HouseCheck.problems(def)
	t.ok(has(problems, needle), needle .. " in: " .. table.concat(problems, " | "))
end

return function(t: T.Api)
	t.test("House1994 has no problems", function()
		t.eq(HouseCheck.problems(House), {})
	end)

	t.test("every phase 4 start item is in the house", function()
		local count = { k = 0, l = 0, b = 0 }
		for _, p in House.startItems do
			local prefix = string.sub(p.id, 1, 1)
			if p.id:match("^[klb]%d+$") then
				count[prefix] += 1
			end
		end
		t.eq(count.k, 16)
		t.eq(count.l, 7)
		t.eq(count.b, 7)
	end)

	t.test("scopes: seeds, fixes, references", function()
		t.eq(House.scopes.kitchen.seeds, { "kitchen", "dining" })
		t.eq(House.scopes.living.seeds, { "living", "entry" })
		t.eq(House.scopes.bath.seeds, { "bath", "hall" })
		t.eq(#House.scopes.kitchen.fixes, 4)
		t.eq(#House.scopes.living.fixes, 4)
		t.eq(#House.scopes.bath.fixes, 3)
		t.eq(House.scopes.kitchen.reference, 9000)
		t.eq(House.scopes.living.reference, 8000)
		t.eq(House.scopes.bath.reference, 6500)
	end)

	-- decision 2: inside a scope, the pair's own run is the only wall both of whose sides are in scope
	t.test("each scope can edit exactly its own interior run", function()
		local graph = RoomGraph.build(House, CellMap.noEdits())
		local editable: { [string]: { string } } = { kitchen = {}, living = {}, bath = {} }
		for scopeId, scope in House.scopes do
			local inScope: { [string]: boolean } = {}
			for _, room in graph.rooms do
				if RoomGraph.inScope(room, scope.seeds) then
					inScope[room.id] = true
				end
			end
			for _, r in House.runs do
				local rooms = RoomGraph.roomsBorderingRun(graph, r.id)
				local all = #rooms > 0
				for _, id in rooms do
					if not inScope[id] then
						all = false
					end
				end
				if all then
					table.insert(editable[scopeId], r.id)
				end
			end
		end
		t.eq(editable.kitchen, { "w_dining_kitchen" })
		t.eq(editable.living, { "w_living_entry" })
		t.eq(editable.bath, { "w_bath_hall" })
	end)

	t.test("phase 4 surface finishes carried over", function()
		local by: { [string]: Types.StartSurface } = {}
		for _, s in House.startSurfaces do
			by[s.id] = s
		end
		t.eq(by.floor_dining.material, "Carpet")
		t.eq(by.floor_dining.flaw, "rot")
		t.eq(by.floor_bath.material, "CeramicTiles")
		t.eq(by.wall_w_baths_bed3_a.flaw, "water")
		t.eq(by.wall_w_east_b_a.flaw, "stain")
		t.eq(by.wall_ex_s_living.flaw, "crack")
		t.eq(by.floor_bed_2.color, "#B9A98A")
		t.eq(by.floor_laundry.color, "#D8CDB4")
		t.eq(by.floor_ensuite.material, "CeramicTiles")
	end)

	t.test("overlapping items are caught", function()
		local d = broken()
		local k2 = item(d, "k2")
		local k3 = item(d, "k3")
		k2.cellX = k3.cellX
		expect(t, d, "start item")
	end)

	t.test("an item outside every room is caught", function()
		local d = broken()
		local p = item(d, "k9")
		p.cellX, p.cellZ = 0, 0
		expect(t, d, "start item k9 fails the grid rules")
	end)

	t.test("a wall item on a missing wall is caught", function()
		local d = broken()
		item(d, "l1").wall = "w_nothing"
		expect(t, d, "start item l1 is not on an exposed face")
	end)

	t.test("a wall item on the wrong face is caught", function()
		local d = broken()
		item(d, "l1").face = "a"
		expect(t, d, "start item l1")
		item(d, "l1").face = nil
		expect(t, d, "start item l1 is not on an exposed face")
	end)

	t.test("a wall item beyond its wall stretch is caught", function()
		local d = broken()
		item(d, "l5").cellX = 70
		expect(t, d, "start item l5")
	end)

	t.test("run a after b, off grid, not axis aligned", function()
		local d = broken()
		local r = run(d, "w_living_entry")
		r.a, r.b = r.b, r.a
		expect(t, d, "run w_living_entry has a after b")
		d = broken()
		run(d, "w_living_entry").b = { x = 66, z = 57 }
		expect(t, d, "run w_living_entry is off the grid")
		d = broken()
		run(d, "w_living_entry").b = { x = 67, z = 27 }
		expect(t, d, "run w_living_entry is not axis aligned")
		d = broken()
		run(d, "w_living_entry").a = { x = 66.5, z = 0 }
		expect(t, d, "run w_living_entry is off the grid")
	end)

	t.test("duplicate run, door, seed, item and surface ids are caught", function()
		local d = broken()
		d.runs[2].id = d.runs[1].id
		expect(t, d, "duplicate run")
		d = broken()
		d.doors[2].id = d.doors[1].id
		expect(t, d, "duplicate door")
		d = broken()
		d.seeds[2].id = d.seeds[1].id
		expect(t, d, "duplicate seed")
		d = broken()
		d.startItems[2].id = d.startItems[1].id
		expect(t, d, "duplicate item")
		d = broken()
		d.startSurfaces[2].id = d.startSurfaces[1].id
		expect(t, d, "duplicate surface")
	end)

	t.test("two seeds in one room, or none, are caught", function()
		local d = broken()
		d.seeds[2].cell = { x = d.seeds[1].cell.x + 1, z = d.seeds[1].cell.z }
		expect(t, d, "shares a room")
		expect(t, d, "has no seed")
		d = broken()
		table.remove(d.seeds, #d.seeds)
		expect(t, d, "has no seed")
	end)

	t.test("reserved seed prefixes are caught", function()
		for _, prefix in { "strip_", "door_", "room_" } do
			local d = broken()
			d.seeds[1].id = prefix .. "x"
			expect(t, d, "reserved prefix " .. prefix)
		end
	end)

	t.test("a scope seed that does not exist is caught", function()
		local d = broken()
		d.scopes.kitchen.seeds = { "kitchen", "pantry" }
		expect(t, d, "names unknown seed pantry")
	end)

	t.test("a fix pointing at nothing is caught", function()
		local d = broken()
		d.scopes.bath.fixes[1].target = "b99"
		expect(t, d, "targets nothing: b99")
		d = broken()
		d.scopes.bath.fixes[2].target = "wall_w_nothing_a"
		expect(t, d, "targets nothing")
	end)

	t.test("missing and unknown surfaces are caught", function()
		local d = broken()
		for i, s in d.startSurfaces do
			if s.id == "floor_kitchen" then
				table.remove(d.startSurfaces, i)
				break
			end
		end
		expect(t, d, "no surface for floor patch floor_kitchen")
		d = broken()
		for i, s in d.startSurfaces do
			if s.id == "wall_w_dining_kitchen_a" then
				table.remove(d.startSurfaces, i)
				break
			end
		end
		expect(t, d, "no surface for wall face wall_w_dining_kitchen_a")
		d = broken()
		for i, s in d.startSurfaces do
			if s.id == "wall_ex_n_kitchen" then
				table.remove(d.startSurfaces, i)
				break
			end
		end
		expect(t, d, "no surface for exterior wall wall_ex_n_kitchen")
		d = broken()
		d.startSurfaces[1].id = "floor_nowhere"
		expect(t, d, "matches no patch or wall face")
	end)

	t.test("a door off its run is caught", function()
		local d = broken()
		d.doors[1].at = 99
		expect(t, d, "does not fit its run")
		d = broken()
		d.doors[1].run = "w_nothing"
		expect(t, d, "unknown run")
	end)
end
