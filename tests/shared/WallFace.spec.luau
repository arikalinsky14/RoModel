--!strict
local T = require("../T")
local WallFace = require("../../src/shared/zones/WallFace")
local Zones = require("../../src/shared/zones/Zones")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local RoomGraph = require("../../src/shared/house/RoomGraph")
local CellMap = require("../../src/shared/house/CellMap")

local house = Zones.house
local runs = WallFace.runSet(house, nil)

return function(t: T.Api)
	t.test("base strips the room part", function()
		t.eq(WallFace.base("wall_w_x_a@bath"), "wall_w_x_a")
		t.eq(WallFace.base("wall_w_x_a"), "wall_w_x_a")
		t.eq(WallFace.base("floor_kitchen@dining"), "floor_kitchen")
	end)

	t.test("run ids with underscores split on the side suffix only", function()
		local p = WallFace.parse("wall_w_dining_kitchen_b@kitchen", runs)
		assert(p, "parsed")
		t.eq(p.run, "w_dining_kitchen")
		t.eq(p.side, "b")
		t.eq(p.room, "kitchen")
		t.eq(p.base, "wall_w_dining_kitchen_b")
		t.eq(p.exterior, false)
		local q = WallFace.parse("wall_w_east_a_a", runs)
		assert(q, "parsed")
		t.eq(q.run, "w_east_a")
		t.eq(q.side, "a")
	end)

	t.test("exterior walls have no side, even when the id ends in a letter side", function()
		local p = WallFace.parse("wall_ex_n_kitchen", runs)
		assert(p, "parsed")
		t.eq(p.run, "ex_n_kitchen")
		t.eq(p.side, nil)
		t.eq(p.exterior, true)
		-- a name that only looks like a face of an unknown run is an exterior id
		local q = WallFace.parse("wall_nowhere_a", runs)
		assert(q, "parsed")
		t.eq(q.exterior, true)
		t.eq(q.run, "nowhere_a")
	end)

	t.test("not a wall id", function()
		t.eq(WallFace.parse("floor_kitchen", runs), nil)
		t.eq(WallFace.parse("wall_", runs), nil)
		t.eq(WallFace.parse("cab_1", runs), nil)
	end)

	t.test("runs added by the player are known", function()
		local edits = CellMap.noEdits()
		table.insert(edits.added, { id = "added_1", a = { x = 40, z = 30 }, b = { x = 40, z = 40 } })
		local set = WallFace.runSet(house, edits)
		local p = WallFace.parse("wall_added_1_b@kitchen", set)
		assert(p, "parsed")
		t.eq(p.run, "added_1")
		t.eq(p.side, "b")
		t.eq(WallFace.parse("wall_added_1_b", runs).run, "added_1_b")
	end)

	t.test("every start wall surface of the house parses to a run face or an exterior wall", function()
		local exterior: { [string]: boolean } = {}
		for _, w in house.exterior do
			exterior[w.id] = true
		end
		local n = 0
		for _, ss in house.startSurfaces do
			if ss.kind == "wall" then
				n += 1
				local p = WallFace.parse(ss.id, runs)
				assert(p, ss.id)
				if p.exterior then
					t.ok(exterior[p.run], ss.id .. " is not an exterior wall")
				else
					t.ok(runs[p.run], ss.id .. " names no run")
					t.ok(p.side == "a" or p.side == "b", ss.id)
				end
			end
		end
		t.ok(n > 20, "house has wall surfaces")
	end)

	t.test("every face piece of the house maps back to its run, side and room", function()
		local geo = HouseGeo.build(house)
		local count = 0
		for id, piece in RoomGraph.allFacePieces(geo.graph) do
			count += 1
			local p = WallFace.parse(id, runs)
			assert(p, id)
			t.eq(p.run, piece.run, id)
			t.eq(p.side, piece.side, id)
			t.eq(p.exterior, false, id)
			if string.find(id, "@", 1, true) then
				t.eq(p.room, piece.room, id)
			end
		end
		t.ok(count > 20)
	end)
end
