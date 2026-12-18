--!strict
local T = require("../T")
local CounterJoin = require("../../src/shared/furniture/CounterJoin")
local Types = require("../../src/shared/Types")

local zone: Types.ZoneDef = {
	id = "r",
	zoneId = "kitchen",
	reference = 0,
	icon = "",
	size = { x = 5.4, z = 4.2 },
	rooms = { { id = "r", name = "R", min = { x = 0, z = 0 }, size = { x = 5.4, z = 4.2 } } },
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	walls = {
		{ id = "S", a = { x = 0, z = 4.2 }, b = { x = 5.4, z = 4.2 }, normal = { x = 0, z = 1 }, room = "r" },
		{ id = "N", a = { x = 0, z = 0 }, b = { x = 5.4, z = 0 }, normal = { x = 0, z = -1 }, room = "r" },
	},
}

-- Item data for the spec: the join math never touches the catalog.
local items: { [string]: CounterJoin.ItemInfo } = {
	c60 = { footprint = { x = 0.6, z = 0.6 }, mount = "floor", top = { width = 0.6, y = 0.9 } },
	c60wide = { footprint = { x = 0.602, z = 0.6 }, mount = "floor", top = { width = 0.602, y = 0.9 } },
	c60slim = { footprint = { x = 0.598, z = 0.6 }, mount = "floor", top = { width = 0.598, y = 0.9 } },
	c60high = { footprint = { x = 0.6, z = 0.6 }, mount = "floor", top = { width = 0.6, y = 0.95 } },
	c60near = { footprint = { x = 0.6, z = 0.6 }, mount = "floor", top = { width = 0.6, y = 0.905 } },
	c60deep = { footprint = { x = 0.6, z = 0.65 }, mount = "floor", top = { width = 0.6, y = 0.9 } },
	c60deepnear = { footprint = { x = 0.6, z = 0.605 }, mount = "floor", top = { width = 0.6, y = 0.9 } },
	table = { footprint = { x = 0.6, z = 0.6 }, mount = "floor", top = nil },
	narrow = { footprint = { x = 0.1, z = 0.4 }, mount = "floor", top = nil },
	hang = { footprint = { x = 0.6, z = 0.3 }, mount = "wall", top = nil },
}

local function infoOf(id: string): CounterJoin.ItemInfo?
	return items[id]
end

local function pl(id: string, item: string, cx: number, rot: number?, wall: string?): Types.Placement
	return {
		id = id,
		itemId = item,
		swatch = 1,
		cellX = cx,
		cellZ = if wall == "N" then 2 else 26,
		rot = rot or if wall == "N" then 12 else 0,
		wall = if wall == nil then "S" else wall,
	}
end

local function run(list: { Types.Placement }): { [string]: CounterJoin.Extension }
	return CounterJoin.compute(zone, list, infoOf)
end

return function(t: T.Api)
	-- cells are 0.15 m, so 0.6 m cabinets sit 0, 0.15, 0.3 ... apart edge to edge
	t.test("touching counters join with no extension", function()
		local r = run({ pl("a", "c60", 4), pl("b", "c60", 8) })
		t.ok(r.a ~= nil and r.b ~= nil, "both reported")
		t.ok(r.a.joinedRight and r.b.joinedLeft, "joined")
		t.near(r.a.right, 0)
		t.near(r.b.left, 0)
		t.ok(not r.a.joinedLeft and not r.b.joinedRight, "outer sides free")
	end)

	t.test("gap 0.15 joins and each top covers half", function()
		local r = run({ pl("a", "c60", 4), pl("b", "c60", 9) })
		t.near(r.a.right, 0.075, 1e-6)
		t.near(r.b.left, 0.075, 1e-6)
		t.near(r.a.left, 0)
		t.near(r.b.right, 0)
	end)

	t.test("gap 0.149 joins, 0.151 does not", function()
		-- a 0.602 wide first cabinet leaves 0.149 to a cabinet at cell 9, 0.598 leaves 0.151
		local inside = run({ pl("a", "c60wide", 4), pl("b", "c60", 9) })
		t.ok(inside.a ~= nil and inside.a.joinedRight, "0.149 joined")
		t.near(inside.a.right, 0.0745, 1e-6)
		local outside = run({ pl("a", "c60slim", 4), pl("b", "c60", 9) })
		t.eq(next(outside), nil, "0.151 not joined")
	end)

	t.test("gap 0.30 does not join", function()
		t.eq(next(run({ pl("a", "c60", 4), pl("b", "c60", 10) })), nil)
	end)

	t.test("overlapping bodies do not join", function()
		t.eq(next(run({ pl("a", "c60", 4), pl("b", "c60", 7) })), nil)
	end)

	t.test("different walls do not join", function()
		local list = { pl("a", "c60", 4), pl("b", "c60", 8, nil, "N") }
		t.eq(next(run(list)), nil)
	end)

	t.test("different rotation does not join", function()
		t.eq(next(run({ pl("a", "c60", 4, 0), pl("b", "c60", 8, 12) })), nil)
	end)

	t.test("different top height does not join, 5 mm does", function()
		t.eq(next(run({ pl("a", "c60", 4), pl("b", "c60high", 8) })), nil)
		t.ok(run({ pl("a", "c60", 4), pl("b", "c60near", 8) }).a ~= nil, "within 1 cm")
	end)

	t.test("different depth does not join, 5 mm does", function()
		t.eq(next(run({ pl("a", "c60", 4), pl("b", "c60deep", 8) })), nil)
		t.ok(run({ pl("a", "c60", 4), pl("b", "c60deepnear", 8) }).a ~= nil, "within 1 cm")
	end)

	t.test("items without a counter top never join", function()
		t.eq(next(run({ pl("a", "c60", 4), pl("b", "table", 8) })), nil)
		t.eq(next(run({ pl("a", "table", 4), pl("b", "table", 8) })), nil)
	end)

	t.test("a floor item in the gap blocks the join, a wall cabinet does not", function()
		local gapItem = pl("x", "narrow", 6.5) -- unreachable cell
		gapItem.cellX = 6
		local blockers = run({ pl("a", "c60", 4), pl("b", "c60", 9), gapItem })
		t.eq(blockers.a, nil, "blocked")
		local hanging = pl("h", "hang", 6)
		local ok = run({ pl("a", "c60", 4), pl("b", "c60", 9), hanging })
		t.ok(ok.a ~= nil and ok.a.joinedRight, "wall item over the gap")
	end)

	t.test("three in a row: the middle one stretches both ways", function()
		local r = run({ pl("a", "c60", 4), pl("b", "c60", 9), pl("c", "c60", 14) })
		t.near(r.a.right, 0.075, 1e-6)
		t.near(r.b.left, 0.075, 1e-6)
		t.near(r.b.right, 0.075, 1e-6)
		t.near(r.c.left, 0.075, 1e-6)
		t.ok(r.b.joinedLeft and r.b.joinedRight)
	end)

	t.test("input order does not matter", function()
		local r = run({ pl("c", "c60", 14), pl("a", "c60", 4), pl("b", "c60", 9) })
		t.near(r.b.left, 0.075, 1e-6)
		t.near(r.b.right, 0.075, 1e-6)
	end)

	t.test("removing the middle one un-joins the outer two when the gap is too wide", function()
		local r = run({ pl("a", "c60", 4), pl("c", "c60", 14) })
		t.eq(next(r), nil)
	end)

	t.test("removing an end leaves the other pair joined", function()
		local r = run({ pl("b", "c60", 9), pl("c", "c60", 14) })
		t.eq(r.a, nil)
		t.ok(r.b.joinedRight and not r.b.joinedLeft)
	end)

	t.test("key ignores zero extensions", function()
		t.eq(CounterJoin.key(nil), "")
		t.eq(CounterJoin.key({ left = 0, right = 0, joinedLeft = true, joinedRight = true }), "")
		t.ok(CounterJoin.key({ left = 0.075, right = 0, joinedLeft = true, joinedRight = false }) ~= "")
	end)

	-- a run split in two stretches by a one cell perpendicular wall (T junction): two rooms
	local split: Types.ZoneDef = {
		id = "r",
		zoneId = "kitchen",
		reference = 0,
		icon = "",
		size = { x = 5.4, z = 4.2 },
		rooms = { { id = "r", name = "R", min = { x = 0, z = 0 }, size = { x = 5.4, z = 4.2 } } },
		wallHeight = 2.4,
		wallThickness = 0.12,
		interiorThickness = 0.15,
		stubHeight = 0.45,
		walls = {
			{
				id = "R/a/r1/0",
				a = { x = 0, z = 4.2 },
				b = { x = 2.4, z = 4.2 },
				normal = { x = 0, z = 1 },
				room = "r",
				run = "R",
				face = "a",
			},
			{
				id = "R/a/r2/17",
				a = { x = 2.55, z = 4.2 },
				b = { x = 5.4, z = 4.2 },
				normal = { x = 0, z = 1 },
				room = "r",
				run = "R",
				face = "a",
			},
		},
	}

	local function onRun(id: string, cx: number, virtual: string?): Types.Placement
		local p = pl(id, "c60", cx)
		p.wall = virtual or "R"
		p.face = if virtual then nil else "a"
		return p
	end

	t.test("counters either side of a T junction wall on one run face do not join", function()
		-- 1.8 to 2.4 m and 2.55 to 3.15 m: a 0.15 m gap, inside MAX_GAP, but across the wall
		local r = CounterJoin.compute(split, { onRun("a", 14), onRun("b", 19) }, infoOf)
		t.eq(r.a, nil)
		t.eq(r.b, nil)
		-- the same two counters in one stretch do join (0.15 m gap, half each)
		local one = CounterJoin.compute(split, { onRun("a", 4), onRun("b", 9) }, infoOf)
		t.ok(one.a ~= nil and one.a.joinedRight)
	end)

	t.test("a ghost (virtual wall id) and stored items (run and face) give the same extension", function()
		local stored = CounterJoin.compute(split, { onRun("a", 4), onRun("b", 9) }, infoOf)
		local ghost = CounterJoin.compute(split, { onRun("a", 4), onRun("b", 9, "R/a/r1/0") }, infoOf)
		local both = CounterJoin.compute(split, { onRun("a", 4, "R/a/r1/0"), onRun("b", 9, "R/a/r1/0") }, infoOf)
		t.ok(stored.a ~= nil)
		t.eq(CounterJoin.key(ghost.a), CounterJoin.key(stored.a))
		t.eq(CounterJoin.key(ghost.b), CounterJoin.key(stored.b))
		t.eq(CounterJoin.key(both.a), CounterJoin.key(stored.a))
	end)

	t.test("catalog: base cabinets, sinks, dishwashers and vanities count, tables and wall cabinets do not", function()
		for _, id in { "cab_base60_shaker", "cab_sink90_shaker", "dishwasher_steel", "vanity90_shaker" } do
			local info = CounterJoin.itemInfo(id)
			t.ok(info ~= nil and info.top ~= nil, id .. " has a counter top")
		end
		for _, id in { "cab_wall60_shaker", "range_glass", "vanity60_float" } do
			local info = CounterJoin.itemInfo(id)
			t.ok(info == nil or info.top == nil, id .. " has no counter top")
		end
	end)
end
