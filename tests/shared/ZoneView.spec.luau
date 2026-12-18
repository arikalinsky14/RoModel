--!strict
local T = require("../T")
local ZoneView = require("../../src/shared/zones/ZoneView")
local Zones = require("../../src/shared/zones/Zones")
local Scope = require("../../src/shared/zones/Scope")
local CellMap = require("../../src/shared/house/CellMap")
local Types = require("../../src/shared/Types")
local Recipe = require("../../src/shared/furniture/Recipe")

local house = Zones.house

local function removed(id: string): Types.WallEdits
	local e = CellMap.noEdits()
	e.removed[id] = true
	return e
end

local function roomIds(zone: Types.ZoneDef): { [string]: number }
	local out: { [string]: number } = {}
	for _, r in zone.rooms do
		out[r.id] = (out[r.id] or 0) + 1
	end
	return out
end

local function has(list: { string }?, id: string): boolean
	return list ~= nil and table.find(list, id) ~= nil
end

return function(t: T.Api)
	t.test("key ignores order and tells edits apart", function()
		local a = CellMap.noEdits()
		a.removed.x, a.removed.y = true, true
		local b = CellMap.noEdits()
		b.removed.y, b.removed.x = true, true
		t.eq(ZoneView.key(a), ZoneView.key(b))
		t.eq(ZoneView.key(CellMap.noEdits()), "")
		local c = CellMap.noEdits()
		table.insert(c.added, { id = "n1", a = { x = 1, z = 2 }, b = { x = 1, z = 9 } })
		t.ok(ZoneView.key(c) ~= ZoneView.key(a))
		local d = CellMap.noEdits()
		d.closed.d_dining_kitchen = true
		t.ok(ZoneView.key(d) ~= ZoneView.key(CellMap.noEdits()))
	end)

	t.test("no edits give the start rooms of the scope", function()
		for _, id in Zones.ids do
			local base = Zones.get(id)
			local view = ZoneView.build(id, CellMap.noEdits())
			assert(view, id)
			t.eq(#view.rooms, #base.rooms, id)
			t.eq(#view.walls, #base.walls, id)
			t.eq(view.scopeRooms, base.scopeRooms, id)
			t.eq(view.zoneId, id)
			t.eq(view.fixes, base.fixes, id)
		end
	end)

	t.test("removing the wall between kitchen and dining merges them, in the kitchen scope", function()
		local before = Zones.get("kitchen")
		t.ok(has(before.scopeRooms, "dining") and has(before.scopeRooms, "kitchen"))
		local view = ZoneView.build("kitchen", removed("w_dining_kitchen"))
		assert(view, "view")
		local ids = roomIds(view)
		t.eq(ids.dining, nil, "dining is gone")
		t.ok((ids.kitchen or 0) >= 1, "the merged room keeps the id kitchen")
		t.ok(has(view.scopeRooms, "kitchen"), "merged room is in scope (both origins are)")
		t.ok(not has(view.scopeRooms, "bed_2"))
		-- the view is new data, the registry's view is untouched
		t.ok(view.rooms ~= before.rooms and view.walls ~= before.walls)
		t.ok(roomIds(Zones.get("kitchen")).dining ~= nil)
		-- the merged room covers the dining room's old cells
		local kitchenRect = nil
		for _, r in view.rooms do
			if r.id == "kitchen" and r.min.x < 8.7 then
				kitchenRect = r
			end
		end
		t.ok(kitchenRect ~= nil, "a kitchen rect lies where the dining room was")
	end)

	t.test("the same merge is out of scope in another scope", function()
		-- origins kitchen and dining are not in the living scope's seeds
		local view = ZoneView.build("living", removed("w_dining_kitchen"))
		assert(view, "view")
		t.ok(not has(view.scopeRooms, "kitchen"))
		t.ok(has(view.scopeRooms, "living"))
	end)

	t.test("a new geometry reaches ghost checks: items stand in rooms, rooms are in scope or not", function()
		for _, id in Zones.ids do
			local view = ZoneView.build(id, CellMap.noEdits())
			assert(view, id)
			local inScope, outScope = 0, 0
			for _, p in house.startItems do
				local room = Scope.itemRoom(view, p)
				if room ~= nil then
					local want = has(view.scopeRooms, room)
					t.eq(Scope.hasItem(view, p), want, id .. " " .. p.id)
					if want then
						inScope += 1
					else
						outScope += 1
					end
				end
			end
			t.ok(inScope > 0 and outScope > 0, id .. " has items in and out of scope")
		end
	end)

	t.test("a start item moved into a room that a wall edit merged stays in scope", function()
		local view = ZoneView.build("kitchen", removed("w_dining_kitchen"))
		assert(view, "view")
		for _, p in house.startItems do
			local before = Scope.itemRoom(Zones.get("kitchen"), p)
			-- a door item goes with its doorway when the wall does, so only furniture is followed
			local info = Recipe.mountInfo(p.itemId)
			if before == "dining" and info ~= nil and info.mount ~= "doorway" then
				t.eq(Scope.itemRoom(view, p), "kitchen", p.id)
				t.ok(Scope.hasItem(view, p), p.id)
			end
		end
	end)

	t.test("malformed edits and unknown scopes build nothing", function()
		t.eq(ZoneView.build("kitchen", {} :: any), nil)
		t.eq(ZoneView.build("nowhere" :: any, CellMap.noEdits()), nil)
		-- a diagonal run cannot be built
		local bad = CellMap.noEdits()
		table.insert(bad.added, { id = "diag", a = { x = 1, z = 1 }, b = { x = 5, z = 9 } })
		t.eq(ZoneView.build("kitchen", bad), nil)
	end)
end
