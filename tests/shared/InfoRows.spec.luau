--!strict
local T = require("../T")
local Budget = require("../../src/shared/reno/Budget")
local InfoRows = require("../../src/shared/ui/InfoRows")
local Types = require("../../src/shared/Types")
local TestZone = require("../../src/shared/zones/TestZone")

local function startSnap(): Budget.SnapshotLike
	local placements: { Types.Placement } = {}
	for _, s in TestZone.startItems or {} do
		table.insert(placements, table.clone(s))
	end
	local surfaces: { Types.Surface } = {}
	for _, s in TestZone.startSurfaces or {} do
		table.insert(surfaces, { id = s.id, kind = s.kind, ref = s.ref, cond = s.cond, flaw = s.flaw, reno = {} })
	end
	return { placements = placements, surfaces = surfaces }
end

local function withReno(snap: Budget.SnapshotLike, id: string, reno: Types.Reno)
	for _, p in snap.placements do
		if p.id == id then
			p.reno = reno
		end
	end
	for _, s in snap.surfaces do
		if s.id == id then
			s.reno = reno
		end
	end
end

return function(t: T.Api)
	t.test("s3 lists its worn frame and broken door, the door is a required fix", function()
		local m = InfoRows.build("s3", startSnap(), TestZone)
		t.ok(not m.good)
		t.eq(#m.rows, 2)
		t.eq(m.rows[1].part, 1)
		t.eq(m.rows[1].pieceKind, "frame")
		t.eq(m.rows[1].word, "Worn")
		t.ok(not m.rows[1].required)
		t.eq(m.rows[2].part, 2)
		t.eq(m.rows[2].pieceKind, "door")
		t.eq(m.rows[2].word, "Broken")
		t.ok(m.rows[2].required)
	end)
	t.test("an item with no damage is a single Good model", function()
		local m = InfoRows.build("s4", startSnap(), TestZone)
		t.ok(m.good)
		t.eq(#m.rows, 0)
	end)
	t.test("a fixed piece drops out and the fix flag follows the snapshot", function()
		local snap = startSnap()
		withReno(snap, "s3", { front = "shaker" })
		local m = InfoRows.build("s3", snap, TestZone)
		for _, r in m.rows do
			t.ok(not r.required)
			t.ok(r.pieceKind ~= "door")
		end
	end)
	t.test("the stained wall is one damaged wall row and required", function()
		local m = InfoRows.build("wall_K_W", startSnap(), TestZone)
		t.eq(#m.rows, 1)
		t.eq(m.rows[1].pieceKind, "wall")
		t.eq(m.rows[1].word, "Damaged")
		t.ok(m.rows[1].required)
		t.ok(not m.rows[1].paintedOver)
	end)
	t.test("paint over damage keeps the row and sets the painted-over mark", function()
		local snap = startSnap()
		withReno(snap, "wall_K_W", { paint = "white" })
		local m = InfoRows.build("wall_K_W", snap, TestZone)
		t.eq(#m.rows, 1)
		t.ok(m.rows[1].paintedOver)
		t.ok(m.rows[1].required)
	end)
	t.test("refinishing the wall leaves Good", function()
		local snap = startSnap()
		withReno(snap, "wall_K_W", { finish = "wallpaper" })
		t.ok(InfoRows.build("wall_K_W", snap, TestZone).good)
	end)
	t.test("a good surface and an unknown id are Good", function()
		t.ok(InfoRows.build("wall_D_S", startSnap(), TestZone).good)
		t.ok(InfoRows.build("nope", startSnap(), TestZone).good)
	end)
	t.test("floor rows use the floor kind", function()
		local m = InfoRows.build("floor_dining", startSnap(), TestZone)
		t.eq(m.rows[1].pieceKind, "floor")
		t.eq(InfoRows.pieceIcon("floor"), "floor")
		t.eq(InfoRows.pieceIcon("door"), "cabinetDoor")
		t.eq(InfoRows.word("worn"), "Worn")
	end)
	t.test("a fully fixed item is a single Good model", function()
		local snap = startSnap()
		withReno(snap, "s4", { cleaned = true })
		t.ok(InfoRows.build("s4", snap, TestZone).good)
		local s1 = startSnap()
		-- replacing a worn item with fixed pieces: no rows left
		withReno(s1, "s1", { cleaned = true })
		local m = InfoRows.build("s1", s1, TestZone)
		t.ok(m.good)
		t.eq(#m.rows, 0)
	end)
end
