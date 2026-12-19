--!strict
local T = require("../T")
local CellOutline = require("../../src/shared/camera/CellOutline")
local Zones = require("../../src/shared/zones/Zones")
local Scope = require("../../src/shared/zones/Scope")
local Units = require("../../src/shared/Units")

local function cells(rects: { { number } }): CellOutline.Cells
	local c: CellOutline.Cells = {}
	for _, r in rects do
		CellOutline.addRect(c, r[1], r[2], r[3], r[4])
	end
	return c
end

return function(t: T.Api)
	t.test("a single rect is one loop of four segments", function()
		local loops = CellOutline.loops(cells({ { 0, 0, 3, 1 } }))
		t.eq(#loops, 1)
		t.eq(#CellOutline.segments(cells({ { 0, 0, 3, 1 } })), 4)
	end)

	t.test("two rooms with a wall column between them, closed, are one loop", function()
		-- room A x 0..1, wall column x 2 with a doorway at z 1, room B x 3..4, all rows 0..3
		local raw = cells({ { 0, 0, 1, 3 }, { 3, 0, 4, 3 } })
		t.eq(#CellOutline.loops(raw), 2, "open the rooms are two loops")
		-- the doorway cell is part of neither room, same as the wall: both are filled by close
		local closed = CellOutline.close(raw, 1)
		local loops = CellOutline.loops(closed)
		t.eq(#loops, 1)
		t.eq(#loops[1], 4, "one rectangle, collinear corners merged")
		for z = 0, 3 do
			t.ok(CellOutline.has(closed, 2, z), "wall cell " .. z .. " is inside")
		end
	end)

	t.test("close leaves a wider gap and a lone room alone", function()
		local raw = cells({ { 0, 0, 1, 1 }, { 5, 0, 6, 1 } })
		t.eq(#CellOutline.loops(CellOutline.close(raw, 1)), 2)
		t.eq(#CellOutline.loops(CellOutline.close(cells({ { 0, 0, 1, 1 } }), 1)), 1)
	end)

	t.test("an L shape has six segments", function()
		local c = cells({ { 0, 0, 3, 1 }, { 0, 2, 1, 4 } })
		local segs = CellOutline.segments(c)
		t.eq(#segs, 6)
		local len = 0
		for _, s in segs do
			len += math.abs(s.x1 - s.x0) + math.abs(s.z1 - s.z0)
		end
		t.eq(len, 18, "perimeter of the L in cells")
	end)

	t.test("a hole gives a second loop", function()
		local c = cells({ { 0, 0, 4, 4 } })
		c["2,2"] = nil
		local loops = CellOutline.loops(c)
		t.eq(#loops, 2)
		t.eq(#loops[1] + #loops[2], 8)
	end)

	t.test("rows of rooms of different heights keep their steps", function()
		local c = cells({ { 0, 0, 1, 1 }, { 2, 0, 3, 3 } })
		t.eq(#CellOutline.loops(c), 1)
		t.eq(#CellOutline.segments(c), 6)
	end)

	t.test("a free standing wall inside a room draws no extra loop", function()
		-- room 0..9 x 0..5 with a bent wall: row 2 from x 3 to x 6, then column x 6 down to z 4
		local room = cells({ { 0, 0, 9, 5 } })
		local raw = table.clone(room)
		for x = 3, 6 do
			raw[x .. ",2"] = nil
		end
		for z = 3, 4 do
			raw["6," .. z] = nil
		end
		t.eq(#CellOutline.loops(raw), 2, "open the wall is a hole")
		local closed = CellOutline.close(raw, 1)
		t.eq(#CellOutline.loops(closed), 1)
		t.eq(#CellOutline.segments(closed), 4, "just the room")
		-- a wall with a doorway inside is filled the same way
		raw["4,2"] = nil
		t.eq(#CellOutline.loops(CellOutline.close(raw, 1)), 1)
	end)

	t.test("a wall to a room outside the scope is not filled", function()
		-- scope room x 0..1, other room x 3..4 (blocked), wall column x 2
		local scope = cells({ { 0, 0, 1, 3 } })
		local blocked = cells({ { 3, 0, 4, 3 } })
		t.eq(#CellOutline.loops(CellOutline.close(scope, 1, blocked)), 1)
		t.ok(not CellOutline.has(CellOutline.close(scope, 1, blocked), 2, 1))
		-- with the second room in scope the wall is inside
		local both = cells({ { 0, 0, 1, 3 }, { 3, 0, 4, 3 } })
		t.ok(CellOutline.has(CellOutline.close(both, 1, {}), 2, 1))
	end)

	t.test("the living scope outline follows the living and entry cells, not a bounding box", function()
		local zone = Zones.get("living")
		local G = Units.GRID
		local scopeRects = Scope.rooms(zone)
		t.eq(#scopeRects, 2)
		local c = CellOutline.scopeCells(scopeRects, zone.rooms, G)
		-- every cell of the scope rooms is inside, no cell of another room is
		for _, room in zone.rooms do
			local one: CellOutline.Cells = {}
			local x0, z0 = math.floor(room.min.x / G + 0.5), math.floor(room.min.z / G + 0.5)
			local x1 = math.floor((room.min.x + room.size.x) / G + 0.5) - 1
			local z1 = math.floor((room.min.z + room.size.z) / G + 0.5) - 1
			CellOutline.addRect(one, x0, z0, x1, z1)
			for z = z0, z1 do
				for x = x0, x1 do
					t.eq(CellOutline.has(c, x, z), Scope.hasRoom(zone, room.id), room.id .. " cell " .. x .. "," .. z)
				end
			end
		end
		-- every loop vertex sits on the true boundary: a cell of the set and a cell outside meet there
		local loops = CellOutline.loops(c)
		t.ok(#loops >= 1)
		local minX, minZ, maxX, maxZ = math.huge, math.huge, -math.huge, -math.huge
		local count = 0
		for k in c do
			local x, z = string.match(k, "^(-?%d+),(-?%d+)$")
			local cx, cz = tonumber(x) :: number, tonumber(z) :: number
			minX, minZ, maxX, maxZ = math.min(minX, cx), math.min(minZ, cz), math.max(maxX, cx), math.max(maxZ, cz)
			count += 1
		end
		for _, loop in loops do
			for _, v in loop do
				local around = {
					CellOutline.has(c, v.x - 1, v.z - 1),
					CellOutline.has(c, v.x, v.z - 1),
					CellOutline.has(c, v.x - 1, v.z),
					CellOutline.has(c, v.x, v.z),
				}
				local inside = 0
				for _, a in around do
					if a then
						inside += 1
					end
				end
				t.ok(inside >= 1 and inside <= 3, "vertex " .. v.x .. "," .. v.z .. " lies on the boundary")
			end
		end
		-- the outline cells are the room cells plus filler only between scope rooms: never more than the box
		local box = (maxX - minX + 1) * (maxZ - minZ + 1)
		t.ok(count <= box)
		local roomCells = 0
		for _, r in scopeRects do
			roomCells += math.floor(r.size.x / G + 0.5) * math.floor(r.size.z / G + 0.5)
		end
		t.ok(count >= roomCells, "all room cells are inside")
	end)
end
