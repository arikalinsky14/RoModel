--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local Units = require("../../src/shared/Units")
local CellMap = require("../../src/shared/house/CellMap")
local RoomGraph = require("../../src/shared/house/RoomGraph")

local function cell(x: number, z: number): Types.Cell
	return { x = x, z = z }
end

-- 20 x 12 grid. Upper half (z 0..5): kitchen x 0..7, dining x 9..19, split by run kd (x = 8).
-- Run hw (z = 6) separates them from the hall below (z 7..11). Two start doorways in hw.
local layout: CellMap.Layout = {
	cells = cell(20, 12),
	runs = {
		{ id = "kd", a = cell(8, 0), b = cell(8, 5), loadBearing = true },
		{ id = "hw", a = cell(0, 6), b = cell(19, 6) },
	},
	doors = {
		{ id = "d_k", run = "hw", at = 1, width = 4 },
		{ id = "d_d", run = "hw", at = 12, width = 4 },
	},
	seeds = {
		{ id = "kitchen", name = "Kitchen", cell = cell(2, 2) },
		{ id = "dining", name = "Dining", cell = cell(14, 2) },
		{ id = "hall", name = "Hall", cell = cell(5, 9) },
	},
}

local function edits(): Types.WallEdits
	return { removed = {}, added = {}, doors = {}, closed = {} }
end

local function roomById(g: RoomGraph.Graph, id: string): Types.RoomInfo?
	for _, r in g.rooms do
		if r.id == id then
			return r
		end
	end
	return nil
end

local function patchById(g: RoomGraph.Graph, id: string): RoomGraph.PatchInfo?
	for _, p in g.patches do
		if p.id == id then
			return p
		end
	end
	return nil
end

local function rectKeys(rects: { Types.CellRect }, out: { [number]: number })
	for _, r in rects do
		for z = r.z0, r.z1 do
			for x = r.x0, r.x1 do
				local k = Units.cellKey(x, z)
				out[k] = (out[k] or 0) + 1
			end
		end
	end
end

-- Cells covered by rects exactly once and nothing else.
local function coverExact(t: T.Api, cells: { number }, rects: { Types.CellRect }, label: string)
	local cover: { [number]: number } = {}
	rectKeys(rects, cover)
	local n = 0
	for _, k in cells do
		t.eq(cover[k], 1, label .. " cell " .. k)
		n += 1
	end
	local m = 0
	for _ in cover do
		m += 1
	end
	t.eq(m, n, label .. " no extra cells")
end

local function checkInvariants(t: T.Api, g: RoomGraph.Graph)
	local map = g.map
	for _, p in g.patches do
		t.ok(p.id ~= "floor_unknown", "no floor_unknown patch")
	end
	-- every floor cell in exactly one room
	local seen: { [number]: string } = {}
	local ids: { [string]: boolean } = {}
	for _, room in g.rooms do
		t.ok(not ids[room.id], "unique room id " .. room.id)
		ids[room.id] = true
		if room.seeds[1] ~= nil then
			t.eq(room.id, room.seeds[1], "seeded room carries its first seed id")
		end
		local pieces = g.floorPieces[room.id]
		t.ok(pieces ~= nil, "floor pieces exist")
		local pieceCells: { [number]: number } = {}
		for _, piece in pieces do
			rectKeys(piece.rects, pieceCells)
		end
		coverExact(
			t,
			room.cells,
			(function()
				local all: { Types.CellRect } = {}
				for _, piece in pieces do
					for _, r in piece.rects do
						table.insert(all, r)
					end
				end
				return all
			end)(),
			"pieces of " .. room.id
		)
		for _, k in room.cells do
			t.ok(seen[k] == nil, "cell in one room")
			seen[k] = room.id
		end
		coverExact(t, room.cells, room.rects, "room " .. room.id)
	end
	local floors, doors = 0, 0
	for z = 0, map.h - 1 do
		for x = 0, map.w - 1 do
			local kind = CellMap.kindAt(map, x, z)
			local k = Units.cellKey(x, z)
			if kind == "floor" then
				floors += 1
				t.ok(seen[k] ~= nil, "floor cell has a room")
				t.ok(g.patchOf[k] ~= nil, "floor cell has a patch")
			else
				t.ok(seen[k] == nil, "non floor cell has no room")
				if kind == "door" then
					doors += 1
					t.ok(g.patchOf[k] ~= nil, "door cell has a patch")
				else
					t.ok(g.patchOf[k] == nil, "wall cell has no patch")
				end
			end
		end
	end
	local roomCells = 0
	for _, room in g.rooms do
		roomCells += #room.cells
	end
	t.eq(roomCells, floors, "rooms hold all floor cells")
	-- patches
	local pSeen: { [number]: boolean } = {}
	local pTotal = 0
	for _, p in g.patches do
		for _, k in p.cells do
			t.ok(not pSeen[k], "cell in one patch")
			pSeen[k] = true
			pTotal += 1
		end
		coverExact(t, p.cells, p.rects, "patch " .. p.id)
	end
	t.eq(pTotal, floors + doors, "patches hold floor and door cells")
	-- faces
	for _, run in map.runs do
		for _, side in { "a", "b" } do
			local face = g.faces["wall_" .. run.id .. "_" .. side]
			t.ok(face ~= nil, "face exists")
			if face ~= nil then
				local prev = -1
				for _, span in face.spans do
					t.ok(span.from > prev and span.to >= span.from, "spans ordered")
					prev = span.to
					for i = span.from, span.to do
						local x = if run.horizontal then run.x0 + i else run.x0
						local z = if run.horizontal then run.z0 else run.z0 + i
						local nx, nz = x, z
						if run.horizontal then
							nz = if side == "a" then z - 1 else z + 1
						else
							nx = if side == "a" then x - 1 else x + 1
						end
						t.eq(RoomGraph.roomAt(g, nx, nz), span.room, "face room matches neighbour")
					end
				end
			end
		end
	end
end

return function(t: T.Api)
	t.test("start layout: three rooms, seeds name them", function()
		local g = RoomGraph.build(layout, edits())
		t.eq(#g.rooms, 3)
		t.ok(roomById(g, "kitchen") ~= nil)
		t.ok(roomById(g, "dining") ~= nil)
		t.ok(roomById(g, "hall") ~= nil)
		t.eq(#(roomById(g, "kitchen") :: Types.RoomInfo).cells, 8 * 6)
		t.eq(#(roomById(g, "hall") :: Types.RoomInfo).cells, 20 * 5)
		t.eq(RoomGraph.roomAt(g, 2, 2), "kitchen")
		checkInvariants(t, g)
	end)

	t.test("door cells join nothing", function()
		local g = RoomGraph.build(layout, edits())
		t.eq(CellMap.kindAt(g.map, 2, 6), "door")
		t.eq(CellMap.kindAt(g.map, 0, 6), "wall")
		t.eq(RoomGraph.roomAt(g, 2, 6), nil)
		t.eq(RoomGraph.roomAt(g, 2, 5), "kitchen")
		t.eq(RoomGraph.roomAt(g, 2, 7), "hall")
		t.eq(RoomGraph.patchAt(g, 2, 6), "floor_door_d_k")
		local p = patchById(g, "floor_door_d_k") :: RoomGraph.PatchInfo
		t.eq(#p.cells, 4)
	end)

	t.test("a cut doorway between kitchen and dining still keeps two rooms", function()
		local e = edits()
		table.insert(e.doors, { id = "cut1", run = "kd", at = 1, width = 4 })
		local g = RoomGraph.build(layout, e)
		t.eq(#g.rooms, 3)
		t.eq(CellMap.kindAt(g.map, 8, 2), "door")
		t.eq(RoomGraph.patchAt(g, 8, 2), "floor_door_cut1")
		checkInvariants(t, g)
	end)

	t.test("removing the run between kitchen and dining keeps id kitchen", function()
		local e = edits()
		e.removed["kd"] = true
		local g = RoomGraph.build(layout, e)
		t.eq(#g.rooms, 2)
		t.ok(roomById(g, "dining") == nil)
		local k = roomById(g, "kitchen") :: Types.RoomInfo
		t.eq(#k.cells, 8 * 6 + 11 * 6 + 6)
		t.eq(k.seeds[1], "kitchen")
		t.eq(k.seeds[2], "dining")
		t.eq(RoomGraph.roomAt(g, 14, 2), "kitchen")
		checkInvariants(t, g)
	end)

	t.test("strip patch appears on start run removal, old patches stay", function()
		local e = edits()
		e.removed["kd"] = true
		local g = RoomGraph.build(layout, e)
		local strip = patchById(g, "floor_strip_kd") :: RoomGraph.PatchInfo
		t.eq(#strip.cells, 6)
		t.eq(RoomGraph.patchAt(g, 8, 3), "floor_strip_kd")
		t.eq(RoomGraph.patchAt(g, 2, 2), "floor_kitchen")
		t.eq(RoomGraph.patchAt(g, 14, 2), "floor_dining")
		t.eq(#strip.rects, 1)
		-- a door on a removed run vanishes
		local e2 = edits()
		e2.removed["kd"] = true
		table.insert(e2.doors, { id = "gone", run = "kd", at = 1, width = 4 })
		local g2 = RoomGraph.build(layout, e2)
		t.ok(patchById(g2, "floor_door_gone") == nil)
		t.eq(#(patchById(g2, "floor_strip_kd") :: RoomGraph.PatchInfo).cells, 6)
		-- removing hw takes its start doors and gives a strip with their cells
		local e3 = edits()
		e3.removed["hw"] = true
		local g3 = RoomGraph.build(layout, e3)
		t.eq(#(patchById(g3, "floor_strip_hw") :: RoomGraph.PatchInfo).cells, 20)
		t.ok(patchById(g3, "floor_door_d_k") == nil)
		t.eq(#g3.rooms, 1)
		checkInvariants(t, g3)
	end)

	t.test("a new wall splits a room, the new part gets room_<n>", function()
		local e = edits()
		table.insert(e.added, { id = "n1", a = cell(15, 0), b = cell(15, 5) })
		local g = RoomGraph.build(layout, e)
		t.eq(#g.rooms, 4)
		t.eq(RoomGraph.roomAt(g, 12, 2), "dining")
		t.eq(RoomGraph.roomAt(g, 17, 2), "room_16")
		t.eq(#(roomById(g, "room_16") :: Types.RoomInfo).cells, 4 * 6)
		t.eq((roomById(g, "room_16") :: Types.RoomInfo).seeds[1], nil)
		-- patches are untouched by an added wall
		t.eq(RoomGraph.patchAt(g, 17, 2), "floor_dining")
		t.eq(RoomGraph.patchAt(g, 12, 2), "floor_dining")
		t.eq(RoomGraph.patchAt(g, 15, 2), nil)
		checkInvariants(t, g)
		-- the faces list both sides
		t.eq(RoomGraph.roomsBorderingRun(g, "n1")[1], "dining")
		t.eq(RoomGraph.roomsBorderingRun(g, "n1")[2], "room_16")
	end)

	t.test("a wall with a gap of one cell or more does not split a room", function()
		-- dining is x 9..19, z 0..5: a wall across row 3 that stops one cell short of the west edge
		local e = edits()
		table.insert(e.added, { id = "n1", a = cell(10, 3), b = cell(19, 3) })
		local g = RoomGraph.build(layout, e)
		t.eq(#g.rooms, 3, "still three rooms")
		t.eq(RoomGraph.roomAt(g, 12, 1), "dining")
		t.eq(RoomGraph.roomAt(g, 12, 5), "dining", "both sides of the wall are one room")
		t.eq(#roomById(g, "dining").cells, 11 * 6 - 10)
		-- a free standing wall with a gap at both ends
		local e2 = edits()
		table.insert(e2.added, { id = "n2", a = cell(11, 3), b = cell(17, 3) })
		local g2 = RoomGraph.build(layout, e2)
		t.eq(#g2.rooms, 3)
		t.eq(RoomGraph.roomAt(g2, 14, 1), RoomGraph.roomAt(g2, 14, 5))
		-- closing the gap splits it
		local e3 = edits()
		table.insert(e3.added, { id = "n3", a = cell(9, 3), b = cell(19, 3) })
		t.eq(#RoomGraph.build(layout, e3).rooms, 4)
	end)

	t.test("a closed loop of walls with a doorway makes its own room", function()
		local e = edits()
		table.insert(e.added, { id = "n1", a = cell(11, 1), b = cell(15, 1) })
		table.insert(e.added, { id = "n2", a = cell(11, 4), b = cell(15, 4) })
		table.insert(e.added, { id = "n3", a = cell(11, 2), b = cell(11, 3) })
		table.insert(e.added, { id = "n4", a = cell(15, 2), b = cell(15, 3) })
		table.insert(e.doors, { id = "dn", run = "n2", at = 1, width = 3 })
		local g = RoomGraph.build(layout, e)
		t.eq(#g.rooms, 4)
		t.ok(RoomGraph.roomAt(g, 13, 2) ~= nil)
		t.ok(RoomGraph.roomAt(g, 13, 2) ~= RoomGraph.roomAt(g, 17, 2), "inside is its own room")
		t.ok(RoomGraph.roomAt(g, 17, 2) == RoomGraph.roomAt(g, 10, 5), "the rest of the dining room is one room")
		-- open one corner (a wall with a gap) and the loop no longer closes
		local open = edits()
		table.insert(open.added, { id = "n1", a = cell(11, 1), b = cell(15, 1) })
		table.insert(open.added, { id = "n3", a = cell(11, 2), b = cell(11, 3) })
		table.insert(open.added, { id = "n4", a = cell(15, 2), b = cell(15, 3) })
		t.eq(#RoomGraph.build(layout, open).rooms, 3)
	end)

	t.test("removing an added run returns the old patch", function()
		local e = edits()
		table.insert(e.added, { id = "n1", a = cell(15, 0), b = cell(15, 5) })
		e.removed["n1"] = true
		local g = RoomGraph.build(layout, e)
		t.eq(#g.rooms, 3)
		t.eq(RoomGraph.patchAt(g, 15, 2), "floor_dining")
		t.ok(patchById(g, "floor_strip_n1") == nil)
		checkInvariants(t, g)
	end)

	t.test("closing a door makes the run whole again", function()
		local e = edits()
		e.closed["d_k"] = true
		local g = RoomGraph.build(layout, e)
		for x = 1, 4 do
			t.eq(CellMap.kindAt(g.map, x, 6), "wall")
		end
		t.ok(patchById(g, "floor_door_d_k") == nil)
		t.eq(RoomGraph.patchAt(g, 2, 6), nil)
		t.eq(CellMap.kindAt(g.map, 12, 6), "door")
		checkInvariants(t, g)
		-- a cut door can be closed too
		local e2 = edits()
		table.insert(e2.doors, { id = "cut1", run = "kd", at = 1, width = 4 })
		e2.closed["cut1"] = true
		local g2 = RoomGraph.build(layout, e2)
		t.eq(CellMap.kindAt(g2.map, 8, 2), "wall")
	end)

	t.test("faces: sides, rooms and spans", function()
		local g = RoomGraph.build(layout, edits())
		local a = g.faces["wall_kd_a"]
		local b = g.faces["wall_kd_b"]
		t.eq(a.rooms[1], "kitchen")
		t.eq(b.rooms[1], "dining")
		t.eq(a.spans[1].from, 0)
		t.eq(a.spans[1].to, 5)
		local hwA = g.faces["wall_hw_a"]
		t.eq(hwA.rooms[1], "kitchen")
		t.eq(hwA.rooms[2], "dining")
		t.eq(hwA.spans[1].to, 7)
		t.eq(hwA.spans[2].from, 9)
		local hwB = g.faces["wall_hw_b"]
		t.eq(hwB.rooms[1], "hall")
		t.eq(#hwB.spans, 1)
		t.eq(#RoomGraph.roomsBorderingRun(g, "hw"), 3)
		local both = RoomGraph.roomsBorderingRun(g, "kd")
		t.eq(both[1], "dining")
		t.eq(both[2], "kitchen")
		-- a removed run has no faces
		local e = edits()
		e.removed["kd"] = true
		local g2 = RoomGraph.build(layout, e)
		t.eq(g2.faces["wall_kd_a"], nil)
		t.eq(#RoomGraph.roomsBorderingRun(g2, "kd"), 0)
	end)

	t.test("rectangles cover an L shaped room exactly once", function()
		local e = edits()
		e.removed["kd"] = true
		table.insert(e.added, { id = "n1", a = cell(10, 0), b = cell(10, 3) })
		local g = RoomGraph.build(layout, e)
		local k = roomById(g, "kitchen") :: Types.RoomInfo
		coverExact(t, k.cells, k.rects, "kitchen")
		t.ok(#k.rects >= 2)
		checkInvariants(t, g)
	end)

	t.test("50 random edit sequences keep invariants", function()
		local seed = 12345
		local function rnd(n: number): number
			seed = (seed * 1103515245 + 12345) % 2147483648
			return (seed // 65536) % n
		end
		for _ = 1, 50 do
			local e = edits()
			local nid = 0
			for _ = 1, 12 do
				local action = rnd(5)
				if action == 0 then
					nid += 1
					local horizontal = rnd(2) == 0
					local x, z = rnd(20), rnd(12)
					local len = 2 + rnd(10)
					local b = if horizontal then cell(math.min(19, x + len), z) else cell(x, math.min(11, z + len))
					table.insert(e.added, { id = "n" .. nid, a = cell(x, z), b = b })
				elseif action == 1 then
					local pool = { "kd", "hw" }
					for _, r in e.added do
						table.insert(pool, r.id)
					end
					e.removed[pool[1 + rnd(#pool)]] = true
				elseif action == 2 then
					nid += 1
					local pool = { "kd", "hw" }
					for _, r in e.added do
						table.insert(pool, r.id)
					end
					table.insert(
						e.doors,
						{ id = "c" .. nid, run = pool[1 + rnd(#pool)], at = rnd(8), width = 1 + rnd(6) }
					)
				elseif action == 3 then
					local all = { "d_k", "d_d" }
					for _, d in e.doors do
						table.insert(all, d.id)
					end
					e.closed[all[1 + rnd(#all)]] = true
				else
					e.removed["kd"] = nil
				end
			end
			checkInvariants(t, RoomGraph.build(layout, e))
		end
	end)

	t.test("big grid builds", function()
		local big: CellMap.Layout = { cells = cell(150, 100), runs = {}, doors = {}, seeds = {} }
		for i = 0, 9 do
			table.insert(big.runs, { id = "v" .. i, a = cell(10 + i * 12, 0), b = cell(10 + i * 12, 99) })
			table.insert(big.runs, { id = "h" .. i, a = cell(0, 5 + i * 9), b = cell(149, 5 + i * 9) })
		end
		for i = 0, 9 do
			table.insert(big.doors, { id = "bd" .. i, run = "h" .. i, at = 20 + i, width = 3 })
		end
		table.insert(big.seeds, { id = "s1", name = "S1", cell = cell(3, 2) })
		table.insert(big.seeds, { id = "s2", name = "S2", cell = cell(140, 90) })
		local t0 = os.clock()
		local g = RoomGraph.build(big, edits())
		t.ok(os.clock() - t0 < 0.05, "big grid under 50 ms")
		t.eq(#g.rooms, 11 * 11)
		for _, room in g.rooms do
			t.ok(string.sub(room.id, 1, 5) == "room_" or room.id == "s1" or room.id == "s2")
		end
	end)

	t.test("origins: splitting the kitchen keeps both halves in scope", function()
		local e = edits()
		table.insert(e.added, { id = "n1", a = cell(4, 0), b = cell(4, 5) })
		local g = RoomGraph.build(layout, e)
		local left = roomById(g, "kitchen") :: Types.RoomInfo
		local right = roomById(g, RoomGraph.roomAt(g, 6, 2) :: string) :: Types.RoomInfo
		t.ok(left.id ~= right.id)
		for _, r in { left, right } do
			t.eq(#r.origins, 1)
			t.eq(r.origins[1], "kitchen")
			t.ok(RoomGraph.inScope(r, { "kitchen", "dining" }))
			t.ok(not RoomGraph.inScope(r, { "dining" }))
		end
		t.ok(not RoomGraph.inScope({ id = "x", seeds = {}, origins = {}, cells = {}, rects = {} }, { "kitchen" }))
		checkInvariants(t, g)
	end)

	t.test("origins: merging kitchen and dining, strip has both", function()
		local e = edits()
		e.removed["kd"] = true
		local g = RoomGraph.build(layout, e)
		local k = roomById(g, "kitchen") :: Types.RoomInfo
		t.eq(#k.origins, 2)
		t.eq(k.origins[1], "dining")
		t.eq(k.origins[2], "kitchen")
		t.ok(not RoomGraph.inScope(k, { "kitchen" }))
		t.ok(RoomGraph.inScope(k, { "kitchen", "dining" }))
		local strip = patchById(g, "floor_strip_kd") :: RoomGraph.PatchInfo
		t.eq(#strip.origins, 2)
		-- a strip alone: remove kd and wall off the strip's neighbours
		local e2 = edits()
		e2.removed["kd"] = true
		table.insert(e2.added, { id = "p1", a = cell(7, 0), b = cell(7, 5) })
		table.insert(e2.added, { id = "p2", a = cell(9, 0), b = cell(9, 5) })
		local g2 = RoomGraph.build(layout, e2)
		local sr = roomById(g2, RoomGraph.roomAt(g2, 8, 2) :: string) :: Types.RoomInfo
		t.eq(#sr.origins, 2)
		t.eq(sr.origins[1], "dining")
		t.eq(sr.origins[2], "kitchen")
	end)

	t.test("origins: seedless start room merged with the kitchen is out of scope", function()
		local l: CellMap.Layout = {
			cells = cell(12, 6),
			runs = { { id = "m", a = cell(6, 0), b = cell(6, 5) } },
			doors = {},
			seeds = { { id = "kitchen", name = "Kitchen", cell = cell(2, 2) } },
		}
		local e = edits()
		e.removed["m"] = true
		local g = RoomGraph.build(l, e)
		t.eq(#g.rooms, 1)
		local r = g.rooms[1]
		t.ok(not RoomGraph.inScope(r, { "kitchen" }))
		local g0 = RoomGraph.build(l, edits())
		for _, room in g0.rooms do
			t.ok(#room.origins == 1)
		end
		t.ok(not RoomGraph.inScope(roomById(g0, RoomGraph.roomAt(g0, 9, 2) :: string) :: Types.RoomInfo, { "kitchen" }))
	end)

	t.test("origins: a door next to a strip takes the strip origins", function()
		local e = edits()
		e.removed["kd"] = true
		table.insert(e.added, { id = "p1", a = cell(7, 0), b = cell(7, 5) })
		table.insert(e.added, { id = "p2", a = cell(9, 0), b = cell(9, 5) })
		table.insert(e.doors, { id = "dp", run = "p1", at = 1, width = 2 })
		local g = RoomGraph.build(layout, e)
		local dp = patchById(g, "floor_door_dp") :: RoomGraph.PatchInfo
		t.eq(#dp.origins, 2)
		t.eq(dp.origins[1], "dining")
		t.eq(dp.origins[2], "kitchen")
	end)

	t.test("split patch gives floor_dining@room_<n> pieces", function()
		local e = edits()
		table.insert(e.added, { id = "n1", a = cell(15, 0), b = cell(15, 5) })
		local g = RoomGraph.build(layout, e)
		local dp = g.floorPieces["dining"]
		t.eq(#dp, 1)
		t.eq(dp[1].patch, "floor_dining")
		t.eq(dp[1].id, "floor_dining@dining")
		local rp = g.floorPieces["room_16"]
		t.eq(rp[1].id, "floor_dining@room_16")
		-- a patch wholly in its room keeps its plain id
		t.eq(g.floorPieces["kitchen"][1].id, "floor_kitchen")
		t.eq(g.floorPieces["hall"][1].id, "floor_hall")
	end)

	t.test("a door across a crossing run stays wall where the other wall wins", function()
		local lay: CellMap.Layout = {
			cells = cell(10, 10),
			runs = { { id = "h", a = cell(0, 5), b = cell(9, 5) }, { id = "v", a = cell(5, 0), b = cell(5, 9) } },
			doors = { { id = "d", run = "h", at = 3, width = 5 } },
			seeds = {},
		}
		local g = RoomGraph.build(lay, edits())
		t.eq(CellMap.kindAt(g.map, 4, 5), "door")
		t.eq(CellMap.kindAt(g.map, 5, 5), "wall")
		t.eq(CellMap.kindAt(g.map, 7, 5), "door")
		t.eq(#g.rooms, 4)
		checkInvariants(t, g)
	end)

	t.test("runs on grid edges", function()
		local lay: CellMap.Layout = {
			cells = cell(6, 4),
			runs = {
				{ id = "top", a = cell(0, 0), b = cell(5, 0) },
				{ id = "left", a = cell(0, 0), b = cell(0, 3) },
				{ id = "right", a = cell(5, 0), b = cell(5, 3) },
			},
			doors = {},
			seeds = {},
		}
		local g = RoomGraph.build(lay, edits())
		t.eq(#g.rooms, 1)
		t.eq(#g.rooms[1].cells, 4 * 3)
		t.eq(#g.faces["wall_top_a"].spans, 0)
		t.eq(#g.faces["wall_top_b"].spans, 1)
		t.eq(#g.faces["wall_left_a"].spans, 0)
		checkInvariants(t, g)
	end)

	t.test("T junction faces", function()
		local lay: CellMap.Layout = {
			cells = cell(10, 8),
			runs = { { id = "h", a = cell(0, 4), b = cell(9, 4) }, { id = "v", a = cell(5, 0), b = cell(5, 3) } },
			doors = {},
			seeds = {},
		}
		local g = RoomGraph.build(lay, edits())
		t.eq(#g.rooms, 3)
		local hA = g.faces["wall_h_a"]
		t.eq(#hA.spans, 2)
		t.eq(hA.spans[1].to, 4)
		t.eq(hA.spans[2].from, 6)
		local hB = g.faces["wall_h_b"]
		t.eq(#hB.spans, 1)
		t.eq(hB.spans[1].to, 9)
		checkInvariants(t, g)
	end)

	t.test("a wall over a seed cell keeps the room named by another seed or room_<n>", function()
		local e = edits()
		table.insert(e.added, { id = "n1", a = cell(2, 0), b = cell(2, 5) })
		local g = RoomGraph.build(layout, e)
		t.eq(CellMap.kindAt(g.map, 2, 2), "wall")
		t.eq(RoomGraph.roomAt(g, 0, 2), "room_0")
		t.eq(RoomGraph.roomAt(g, 4, 2), "room_3")
		for _, id in { "room_0", "room_3" } do
			local r = roomById(g, id) :: Types.RoomInfo
			t.eq(r.origins[1], "kitchen")
			t.ok(RoomGraph.inScope(r, { "kitchen" }))
		end
		t.ok(roomById(g, "kitchen") == nil)
		checkInvariants(t, g)
	end)
end
