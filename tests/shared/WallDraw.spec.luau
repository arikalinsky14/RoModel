--!strict
-- Phase 5 task 9: the wall tool maths on the real 1994 house. Drag to run snapping, doorway
-- snapping against WallEdit, and which actions a selected wall offers.
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local CellMap = require("../../src/shared/house/CellMap")
local WallDraw = require("../../src/shared/house/WallDraw")
local WallEdit = require("../../src/shared/house/WallEdit")
local WallModel = require("../../src/shared/ui/WallModel")

local house = Zones.house
local W, H = house.cells.x, house.cells.z

local function ctxFor(scope: Types.ZoneId, edits: Types.WallEdits?, placements: { Types.Placement }?): WallEdit.Context
	local ctx = WallDraw.context(house, scope, edits or CellMap.noEdits(), placements or {})
	assert(ctx ~= nil, "context")
	return ctx
end

return function(t: T.Api)
	t.test("a drag follows its dominant axis from the start cell", function()
		t.eq(WallDraw.snapRun(40, 30, 50, 32, W, H), { ax = 40, az = 30, bx = 50, bz = 30 })
		t.eq(WallDraw.snapRun(40, 30, 38, 44, W, H), { ax = 40, az = 30, bx = 40, bz = 44 })
		-- backwards: the run is stored a <= b
		t.eq(WallDraw.snapRun(40, 30, 31, 30, W, H), { ax = 31, az = 30, bx = 40, bz = 30 })
		t.eq(WallDraw.snapRun(40, 30, 40, 20, W, H), { ax = 40, az = 20, bx = 40, bz = 30 })
		-- equal movement runs along x
		t.eq(WallDraw.snapRun(40, 30, 45, 35, W, H), { ax = 40, az = 30, bx = 45, bz = 30 })
	end)

	t.test("a run is at most 60 cells and stays inside the grid", function()
		local r = WallDraw.snapRun(0, 5, 100, 5, W, H)
		t.eq(WallDraw.runLength(r), WallEdit.MAX_LENGTH)
		t.eq(r.ax, 0)
		local back = WallDraw.snapRun(100, 5, 0, 5, W, H)
		t.eq(WallDraw.runLength(back), WallEdit.MAX_LENGTH)
		t.eq(back.bx, 100)
		local edge = WallDraw.snapRun(5, 5, -30, 5, W, H)
		t.eq(edge.ax, 0)
		local off = WallDraw.snapRun(-4, 99, 10, 99, W, H)
		t.ok(off.ax >= 0 and off.az <= H - 1 and off.bx <= W - 1)
		t.eq(WallDraw.runLength(WallDraw.snapRun(40, 30, 40, 30, W, H)), 1)
	end)

	t.test("a point becomes a cell inside the grid", function()
		t.eq({ WallDraw.cellOf(0.16, 0.31, W, H) }, { 1, 2 })
		t.eq({ WallDraw.cellOf(-3, 99, W, H) }, { 0, H - 1 })
	end)

	t.test("the drawn run's validity and cost are WallEdit's", function()
		local ctx = ctxFor("kitchen")
		-- a short wall in the kitchen: $220 per metre, 10 cells is 1.5 m
		local run = WallDraw.snapRun(70, 36, 79, 36, W, H)
		local out = WallEdit.apply(ctx, { kind = "add", ax = run.ax, az = run.az, bx = run.bx, bz = run.bz } :: any)
		t.eq(out.reason, "ok")
		t.eq(out.cost, 330)
		-- a one cell run is refused
		local one = WallDraw.snapRun(62, 40, 62, 40, W, H)
		t.eq(
			WallEdit.apply(ctx, { kind = "add", ax = one.ax, az = one.az, bx = one.bx, bz = one.bz } :: any).reason,
			"bad_args"
		)
		-- over a wall it is refused
		local over = WallDraw.snapRun(50, 35, 65, 35, W, H)
		t.eq(
			WallEdit.apply(ctx, { kind = "add", ax = over.ax, az = over.az, bx = over.bx, bz = over.bz } :: any).reason,
			"overlap"
		)
	end)

	t.test("the context is cached per edits and rebuilt when they change", function()
		local a = ctxFor("kitchen")
		local b = ctxFor("kitchen")
		t.ok(a.geo == b.geo, "same edits, same geometry")
		local edits = CellMap.noEdits()
		edits.removed["w_dining_kitchen"] = true
		local c = ctxFor("kitchen", edits)
		t.ok(c.geo ~= a.geo, "other edits, new geometry")
		t.ok(ctxFor("kitchen", edits).geo == c.geo)
		t.eq(WallDraw.context(house, "nope" :: any, CellMap.noEdits(), {}), nil)
	end)

	t.test("doorway spots agree with WallEdit for every offset of several runs", function()
		for _, scope in { "kitchen", "living", "bath" } :: { Types.ZoneId } do
			local ctx = ctxFor(scope)
			for _, run in ctx.geo.graph.map.runs do
				local spots = WallDraw.doorSpots(ctx, run.id)
				local set: { [number]: boolean } = {}
				for _, at in spots do
					set[at] = true
				end
				local len = CellMap.runLength(run)
				for at = -1, len + 1 do
					local out = WallEdit.apply(ctx, { kind = "door", runId = run.id, at = at } :: any)
					-- spots cover the cell rules; WallEdit also checks scope, items and sealing
					local cellOk = out.reason ~= "bad_args" and out.reason ~= "overlap" and out.reason ~= "out_of_scope"
					if out.reason ~= "out_of_scope" then
						t.eq(set[at] == true, cellOk, ("%s %s at %d: %s"):format(scope, run.id, at, out.reason))
					end
				end
			end
		end
	end)

	t.test("a tap snaps to the nearest legal doorway spot and clamps to the run", function()
		local ctx = ctxFor("kitchen")
		-- w_dining_kitchen is 28 cells with a start doorway at cells 11 to 16
		local spots = WallDraw.doorSpots(ctx, "w_dining_kitchen")
		t.ok(table.find(spots, 4) ~= nil and table.find(spots, 10) == nil)
		t.eq(WallDraw.snapDoor(spots, 2), 2)
		t.eq(WallDraw.snapDoor(spots, 8), 4, "tap on the doorway side: the nearest end that fits")
		t.eq(WallDraw.snapDoor(spots, 99), spots[#spots], "past the end clamps to the last spot")
		t.eq(WallDraw.snapDoor(spots, -9), spots[1], "before the start clamps to the first")
		t.eq(WallDraw.snapDoor({}, 3), nil)
		local near = WallDraw.doorSpotsNear(spots, 20)
		t.eq(near[1], 20)
		t.eq(#near, #spots)
		local run = WallDraw.effRun(ctx, "w_dining_kitchen") :: CellMap.EffRun
		-- a tap 10.5 cells along centres the doorway at 8 (cells 8 to 13, then clamped)
		t.eq(WallDraw.desiredAt(10.5), 8)
		t.near(WallDraw.along(run, 8.7, (run.z0 + 10.5) * 0.15), 10.5)
	end)

	t.test("every legal spot is accepted by WallEdit unless an item or sealing stops it", function()
		local ctx = ctxFor("kitchen")
		for _, at in WallDraw.doorSpots(ctx, "w_dining_kitchen") do
			local out = WallEdit.apply(ctx, { kind = "door", runId = "w_dining_kitchen", at = at } :: any)
			t.ok(out.ok or out.reason == "occupied", ("at %d: %s"):format(at, out.reason))
		end
	end)

	t.test("a selected load bearing wall offers remove with the beam in the cost, move, door", function()
		local a = WallDraw.actions(ctxFor("kitchen"), "w_dining_kitchen", nil)
		t.eq(a.remove.show, true)
		t.eq(a.remove.refused, false)
		-- 28 cells is 4.2 m at $120 plus the $1,800 beam
		t.eq(a.remove.cost, 2304)
		t.eq(a.move.show, true)
		t.eq(a.move.cost, nil)
		t.eq(a.door.show, true)
		t.eq(a.door.cost, 450)
		t.eq(a.close.show, false, "close needs a selected doorway")
	end)

	t.test("close door shows only for a selected doorway", function()
		local ctx = ctxFor("kitchen")
		local a = WallDraw.actions(ctx, "w_dining_kitchen", "d_dining_kitchen")
		t.eq(a.close.show, true)
		t.eq(a.close.cost, 380)
		local doorDef = WallDraw.doorAtCell(ctx, 58, 29 + 11)
		t.ok(doorDef ~= nil and (doorDef :: Types.DoorDef).id == "d_dining_kitchen")
		t.eq(WallDraw.doorAtCell(ctx, 58, 29 + 5), nil, "a wall cell is no doorway")
		t.eq(WallDraw.doorAtCell(ctx, -1, 3), nil)
		local run = WallDraw.effRun(ctx, "w_dining_kitchen") :: CellMap.EffRun
		local def = WallDraw.doorDef(ctx, "d_dining_kitchen") :: Types.DoorDef
		t.eq(WallDraw.doorCells(run, def), { ax = 58, az = 40, bx = 58, bz = 45 })
	end)

	t.test("a wall the rules never allow shows nothing", function()
		local ctx = ctxFor("kitchen")
		-- exterior wall
		local ex = WallDraw.actions(ctx, "ex_s_kitchen", nil)
		t.eq({ ex.remove.show, ex.move.show, ex.door.show, ex.close.show }, { false, false, false, false })
		-- a run out of scope for the kitchen
		local out = WallDraw.actions(ctx, "w_bath_hall", nil)
		t.eq({ out.remove.show, out.move.show, out.door.show }, { false, false, false })
		local nothing = WallDraw.actions(ctx, "w_nope", nil)
		t.eq(nothing.remove.show, false)
	end)

	t.test("a refusal that is about now, not about the wall, keeps the button shown", function()
		-- the bath's only way in is its doorway: closing it is sealed (shown, refused)
		local a = WallDraw.actions(ctxFor("bath"), "w_bath_hall", "d_bath_hall")
		t.eq(a.close.show, true)
		t.eq(a.close.refused, true)
		t.eq(a.close.reason, "sealed")
	end)

	t.test("the wall belt follows the actions in the design order", function()
		local a = WallDraw.actions(ctxFor("kitchen"), "w_dining_kitchen", "d_dining_kitchen")
		local m = WallModel.build("selected", a)
		local tools: { string } = {}
		for _, b in m.buttons do
			table.insert(tools, b.tool)
		end
		t.eq(tools, { "remove", "cutDoor", "closeDoor", "move" })
		local plain = WallModel.build("selected", WallDraw.actions(ctxFor("kitchen"), "w_dining_kitchen", nil))
		t.eq(#plain.buttons, 3)
		t.eq(#WallModel.build("tool", nil).buttons, 0)
		t.eq(#WallModel.build("drawing", a).buttons, 0, "no buttons while drawing")
		t.ok(WallModel.same(m, WallModel.build("selected", a)))
		t.ok(not WallModel.same(m, plain))
		t.ok(not WallModel.same(m, nil))
	end)
end
