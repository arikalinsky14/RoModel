--!strict
local T = require("../T")
local EditsCodec = require("../../src/shared/house/EditsCodec")
local ZoneView = require("../../src/shared/zones/ZoneView")
local Zones = require("../../src/shared/zones/Zones")
local CellMap = require("../../src/shared/house/CellMap")
local Types = require("../../src/shared/Types")

local function sample(): Types.WallEdits
	local e = CellMap.noEdits()
	e.removed["w_dining_kitchen"] = true
	e.removed["w_a@x"] = true
	e.closed["d_dining_kitchen"] = true
	table.insert(e.added, { id = "w_add_1", a = { x = 3, z = 4 }, b = { x = 3, z = 20 } })
	table.insert(e.added, { id = "w_add_2", a = { x = 0, z = 9 }, b = { x = 12, z = 9 }, loadBearing = true })
	table.insert(e.doors, { id = "d_cut_1", run = "w_add_1", at = 2, width = 6 })
	return e
end

return function(t: T.Api)
	t.test("no edits encode to an empty string and back", function()
		t.eq(EditsCodec.encode(CellMap.noEdits()), "")
		local back = EditsCodec.decode("") :: Types.WallEdits
		t.eq(ZoneView.key(back), ZoneView.key(CellMap.noEdits()))
	end)

	t.test("edits survive an encode and decode round trip", function()
		local e = sample()
		local text = EditsCodec.encode(e)
		local back = EditsCodec.decode(text) :: Types.WallEdits
		t.ok(back ~= nil)
		t.eq(ZoneView.key(back), ZoneView.key(e))
		t.eq(back.added[2].loadBearing, true)
		t.eq(back.added[1].loadBearing, nil)
		t.eq(EditsCodec.encode(back), text)
	end)

	t.test("the text names no player", function()
		t.eq(string.find(EditsCodec.encode(sample()), "Player", 1, true), nil)
	end)

	t.test("malformed text decodes to nil", function()
		t.eq(EditsCodec.decode(nil), nil)
		t.eq(EditsCodec.decode(5), nil)
		t.eq(EditsCodec.decode("x:1"), nil)
		t.eq(EditsCodec.decode("a:w:1,2,3"), nil)
		t.eq(EditsCodec.decode("a:w:1,2,3,q"), nil)
		t.eq(EditsCodec.decode("d:id:run:1"), nil)
		t.eq(EditsCodec.decode("r:bad id"), nil)
	end)

	t.test("forEncoded builds the toured plot's own rooms", function()
		local start = Zones.get("kitchen")
		t.eq(ZoneView.forEncoded("kitchen", nil), start)
		t.eq(ZoneView.forEncoded("kitchen", "garbage:"), start)
		t.eq(ZoneView.forEncoded("kitchen", ""), start)
		local e = CellMap.noEdits()
		e.removed["w_dining_kitchen"] = true
		local view = ZoneView.forEncoded("kitchen", EditsCodec.encode(e))
		t.ok(view ~= start)
		t.ok(#view.rooms ~= #start.rooms or view.rooms ~= start.rooms)
		local direct = ZoneView.build("kitchen", e) :: Types.ZoneDef
		t.eq(#view.rooms, #direct.rooms)
		t.eq(#view.walls, #direct.walls)
	end)
end
