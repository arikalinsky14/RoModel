--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local House = require("../../src/shared/house/House1994")
local HouseCheck = require("../../src/shared/house/HouseCheck")
local RoomGraph = require("../../src/shared/house/RoomGraph")
local CellMap = require("../../src/shared/house/CellMap")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local Catalog = require("../../src/shared/furniture/Catalog")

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

	t.test("run and exterior wall ids are at most 32 characters", function()
		local def = broken()
		def.runs[1].id = string.rep("r", 33)
		expect(t, def, "is longer than 32")
		local def2 = broken()
		def2.exterior[1].id = string.rep("e", 33)
		expect(t, def2, "is longer than 32")
		for _, r in House.runs do
			t.ok(#r.id <= 32, r.id)
		end
		for _, e in House.exterior do
			t.ok(#e.id <= 32, e.id)
		end
	end)

	t.test("scopes: seeds, fixes, references", function()
		t.eq(House.scopes.kitchen.seeds, { "kitchen", "dining", "deck" })
		t.eq(House.scopes.living.seeds, { "living", "entry" })
		t.eq(House.scopes.bath.seeds, { "bath", "hall" })
		t.eq(#House.scopes.kitchen.fixes, 5)
		t.eq(#House.scopes.living.fixes, 4)
		t.eq(#House.scopes.bath.fixes, 3)
		t.eq(House.scopes.kitchen.reference, 10000) -- 9000 plus the deck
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
		t.eq(by["wall_w_baths_bed3_a@bath"].flaw, "water")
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
		item(d, "l1").face = "b"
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
		table.remove(d.seeds, #d.seeds - 1) -- not the outdoor deck seed, which is last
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
		expect(t, d, "no surface for floor piece floor_kitchen")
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
		-- a face that borders two rooms needs a piece per room (decision 7a)
		d = broken()
		for i, s in d.startSurfaces do
			if s.id == "wall_w_wing_b_b@dining" then
				table.remove(d.startSurfaces, i)
				break
			end
		end
		expect(t, d, "no surface for wall face wall_w_wing_b_b@dining")
		d = broken()
		for _, s in d.startSurfaces do
			if s.id == "wall_w_wing_b_b@dining" then
				s.id = "wall_w_wing_b_b"
			end
		end
		expect(t, d, "matches no patch or wall face")
	end)

	-- decision 7a: faces that border more than one room split per room, with that room's finish
	t.test("split faces carry one surface per room with the right finish", function()
		local by: { [string]: Types.StartSurface } = {}
		for _, s in House.startSurfaces do
			by[s.id] = s
		end
		local split: { [string]: { string } } = {
			wall_w_wing_b_b = { "living", "dining" },
			wall_w_baths_bed3_a = { "bath", "hall" },
			wall_w_bed2_baths_b = { "bath", "hall" },
			wall_w_hall_south_a = { "laundry", "closet_main", "ensuite" },
			wall_w_entry_laundry_b = { "laundry", "hall_main" },
		}
		local count = 0
		for _, s in House.startSurfaces do
			if string.find(s.id, "@", 1, true) then
				count += 1
			end
		end
		local expected = 0
		for face, list in split do
			expected += #list
			t.eq(by[face], nil, face .. " itself is not a surface")
			for _, room in list do
				t.ok(by[face .. "@" .. room] ~= nil, face .. "@" .. room)
			end
		end
		t.eq(count, expected, "no other face splits")
		t.eq(by["wall_w_wing_b_b@living"].color, "#D9C9A3")
		t.eq(by["wall_w_wing_b_b@dining"].color, "#CDBF9A")
		t.eq(by["wall_w_baths_bed3_a@bath"].flaw, "water")
		t.eq(by["wall_w_baths_bed3_a@hall"].cond, "good")
		t.eq(by["wall_w_bed2_baths_b@bath"].color, "#C9A29B")
		t.eq(by["wall_w_bed2_baths_b@hall"].color, "#D9C9A3")
		t.eq(by["wall_w_hall_south_a@ensuite"].color, "#C9A29B")
		t.eq(by["wall_w_hall_south_a@laundry"].color, "#D9C9A3")
		t.eq(by["wall_w_hall_south_a@closet_main"].color, "#D9C9A3")
	end)

	t.test("doorway thresholds are not surfaces and follow the larger room", function()
		for _, s in House.startSurfaces do
			t.ok(string.sub(s.id, 1, 11) ~= "floor_door_", s.id)
		end
		local geo = HouseGeo.build(House)
		-- bath (3.0 x 2.1) is larger than the hall (1.2 x 2.1); the living room is larger than the hall
		t.eq(RoomGraph.thresholdPiece(geo.graph, "d_bath_hall"), "floor_bath")
		t.eq(RoomGraph.thresholdPiece(geo.graph, "d_hall_living"), "floor_living")
		t.eq(RoomGraph.thresholdPiece(geo.graph, "d_dining_kitchen"), "floor_kitchen")
		t.eq(RoomGraph.thresholdPiece(geo.graph, "nope"), nil)
	end)

	t.test("every interior doorway keeps 0.8 m clear on both sides", function()
		local geo = HouseGeo.build(House)
		t.eq(#geo.zone.clearances :: { any }, #House.doors * 2)
		for _, c in geo.zone.clearances :: { Types.Clearance } do
			local lo, hi = math.huge, -math.huge
			for _, p in c.poly do
				lo, hi = math.min(lo, p.x), math.max(hi, p.x)
			end
			local zlo, zhi = math.huge, -math.huge
			for _, p in c.poly do
				zlo, zhi = math.min(zlo, p.z), math.max(zhi, p.z)
			end
			-- one extent is the 0.8 m depth, the other the doorway width
			t.ok(math.abs((hi - lo) - 0.8) < 1e-9 or math.abs((zhi - zlo) - 0.8) < 1e-9, c.id)
		end
	end)

	t.test("a door off its run is caught", function()
		local d = broken()
		d.doors[1].at = 99
		expect(t, d, "does not fit its run")
		d = broken()
		d.doors[1].run = "w_nothing"
		expect(t, d, "unknown run")
	end)

	local function ext(def: Types.HouseDef, id: string): Types.Wall
		for _, w in def.exterior do
			if w.id == id then
				return w
			end
		end
		error("no exterior wall " .. id)
	end

	local function door(def: Types.HouseDef, id: string): Types.DoorDef
		for _, d in def.doors do
			if d.id == id then
				return d
			end
		end
		error("no door " .. id)
	end

	t.test("exterior walls: gaps, overlaps, bad normals and wrong rooms are caught", function()
		local d = broken()
		ext(d, "ex_s_living").b.x -= 0.3
		expect(t, d, "has a gap before wall ex_s_entry")
		d = broken()
		ext(d, "ex_s_living").b.x += 0.3
		expect(t, d, "overlapping the wall before it")
		d = broken()
		ext(d, "ex_n_dining").a.x += 0.3
		expect(t, d, "gap")
		d = broken()
		ext(d, "ex_w_bed_3").b.z -= 0.3
		expect(t, d, "has a gap at its end")
		d = broken()
		ext(d, "ex_s_living").normal = { x = 0, z = 1 }
		expect(t, d, "is not on a grid edge facing outward")
		d = broken()
		ext(d, "ex_s_living").room = "kitchen"
		expect(t, d, "exterior wall ex_s_living names room kitchen")
		d = broken()
		ext(d, "ex_s_living").a.x += 0.01
		expect(t, d, "does not end on cell boundaries")
	end)

	t.test("exterior openings: each opening rule is caught", function()
		local d = broken()
		ext(d, "ex_s_living").openings[1].kind = "hatch" :: any
		expect(t, d, "unknown kind")
		d = broken()
		ext(d, "ex_s_living").openings[1].width = 0
		expect(t, d, "bad size")
		d = broken()
		ext(d, "ex_s_entry").openings[1].sill = 0.1
		expect(t, d, "is a door with a sill")
		d = broken()
		ext(d, "ex_s_living").openings[1].along = 0.1
		expect(t, d, "runs past the wall ends")
		d = broken()
		ext(d, "ex_s_living").openings[1].along = 1.07
		expect(t, d, "leaves too little wall beside it")
		d = broken()
		ext(d, "ex_s_living").openings[1].height = 2
		expect(t, d, "is taller than the wall")
		d = broken()
		local dining = ext(d, "ex_n_dining")
		dining.openings[2].along = dining.openings[1].along + 0.2
		expect(t, d, "overlaps the opening before it")
		d = broken()
		local close = ext(d, "ex_n_dining")
		close.openings[2].along = close.openings[1].along + 0.6 + 0.9 + 0.01
		expect(t, d, "leaves too little wall beside it")
	end)

	t.test("doors: overlap, run end gap, id clashes and one room sides are caught", function()
		local d = broken()
		door(d, "d_hall_main_closet").at = door(d, "d_hall_main_laundry").at + 2
		expect(t, d, "overlaps another door")
		d = broken()
		door(d, "d_bath_hall").at = 0
		expect(t, d, "within one cell of the run end")
		d = broken()
		local dh = door(d, "d_living_dining")
		dh.at = 23
		expect(t, d, "within one cell of the run end")
		d = broken()
		door(d, "d_bath_hall").id = "w_bath_hall"
		expect(t, d, "shares its id with a wall")
		d = broken()
		door(d, "d_bath_hall").id = "ex_s_living"
		expect(t, d, "shares its id with a wall")
		d = broken()
		-- cell (95, 19) has the east run's wall below it, so this doorway has no room on one side
		d.doors[1] = { id = "d_x", run = "w_hall_south", at = 13, width = 2 }
		expect(t, d, "door d_x does not join two distinct rooms")
		d = broken()
		-- cells 93-97: the first cells sit under one pair of rooms, but w_east_a ends at cell 95
		table.insert(d.doors, { id = "d_t", run = "w_hall_south", at = 11, width = 5 })
		expect(t, d, "door d_t does not join two distinct rooms")
	end)

	t.test("fixes: item and surface targets must sit in the scope, parts must be damaged", function()
		local d = broken()
		d.scopes.kitchen.fixes[1].target = "b2"
		expect(t, d, "targets an item outside the scope: b2")
		d = broken()
		d.scopes.bath.fixes[2].target = "wall_ex_s_living"
		expect(t, d, "targets a surface outside the scope: wall_ex_s_living")
		d = broken()
		d.scopes.kitchen.fixes[3].target = "floor_bath"
		expect(t, d, "targets a surface outside the scope: floor_bath")
		d = broken()
		d.scopes.kitchen.fixes[1].part = 6
		expect(t, d, "that is not damaged on k3")
		d = broken()
		d.scopes.kitchen.fixes[4].part = 1
		expect(t, d, "names a part of a surface")
	end)

	t.test("lot driveway is at least 6 m", function()
		local garage = House.lot.garage
		t.ok(garage ~= nil)
		t.ok(House.lot.frontYard + garage.z >= 6, "driveway length")
	end)

	t.test("every doorway has a hollow core start door except the cased opening", function()
		local byWall: { [string]: Types.Placement } = {}
		for _, p in House.startItems do
			if p.wall ~= nil and string.sub(p.id, 1, 3) == "dr_" then
				t.ok(byWall[p.wall] == nil, "two doors in " .. p.wall)
				byWall[p.wall] = p
			end
		end
		for _, d in House.doors do
			local p = byWall[d.id]
			if d.id == "d_living_entry" then
				t.eq(p, nil, "the cased opening stays open")
			else
				t.ok(p ~= nil, "no door in " .. d.id)
				t.eq((p :: Types.Placement).itemId, if d.width == 6 then "door_hollow_09" else "door_hollow_075", d.id)
				t.eq((p :: Types.Placement).start, true)
			end
		end
	end)

	t.test("bedrooms, laundry and closet carry their dated start furniture", function()
		local geo = HouseGeo.build(House)
		local inRoom: { [string]: { [string]: number } } = {}
		for _, p in House.startItems do
			local ci = Catalog.byId[p.itemId]
			if ci ~= nil and (ci.category == "bedroom" or ci.category == "laundry" or ci.category == "closet") then
				local room = (HouseGeo.localise(geo, p))
				local rooms = inRoom[ci.category] or {}
				inRoom[ci.category] = rooms
				rooms[p.itemId] = (rooms[p.itemId] or 0) + 1
				t.eq(ci.dated, true, p.itemId)
				t.ok(room ~= nil, p.id)
			end
		end
		local bedroom = inRoom.bedroom
		t.eq(bedroom.bed_queen_oak, 1, "main bedroom bed")
		t.eq(bedroom.bed_twin_oak, 2, "bedrooms 2 and 3")
		t.eq(bedroom.dresser_6_oak, 3)
		t.eq(bedroom.nightstand_oak, 6)
		t.eq(inRoom.laundry, { washer_almond = 1, dryer_almond = 1 })
		t.eq(inRoom.closet, { closet_shelf_rod = 1 })
	end)
end
