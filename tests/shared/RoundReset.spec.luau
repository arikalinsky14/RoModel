--!strict
-- Phase 5 task 7: every round starts every plot from the start house (a fresh HouseState with empty
-- wall edits and an empty history), and the round's surprises are one draw shared by every player.
local T = require("../T")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local HouseState = require("../../src/shared/house/HouseState")
local Palette = require("../../src/shared/reno/Palette")
local TodoModel = require("../../src/shared/ui/TodoModel")
local CellMap = require("../../src/shared/house/CellMap")
local ZoneSurprises = require("../../src/server/zones/ZoneSurprises")

local ITEM = "cab_base60_shaker"

-- Same construction as HouseService.newState: a locked state on the scope view of the one house.
local function newState(scope: Types.ZoneId, budget: number?, surprises: { ZoneSurprises.Drawn }?): HouseState.State
	local zone = Zones.get(scope)
	local content: HouseState.Content = {
		budget = budget or zone.reference,
		startItems = zone.startItems,
		startSurfaces = zone.startSurfaces,
		fixes = zone.fixes,
	}
	local s = HouseState.new(zone, content, surprises or {}, Zones.house)
	s:lock()
	return s
end

local function seeded(seed: number)
	local x = (seed * 7919 + 13) % 2147483647
	return {
		NextNumber = function(_self: any): number
			x = (x * 48271) % 2147483647
			return x / 2147483647
		end,
	}
end

local function key(list: { ZoneSurprises.Drawn }): string
	local out = ""
	for _, d in list do
		out ..= d.id .. ":" .. d.target .. ":" .. d.cost .. ","
	end
	return out
end

return function(t: T.Api)
	t.test("a reset house is the start house again after wall edits, items and paint", function()
		local before = newState("kitchen", 9000):snapshot()
		local s = newState("kitchen", 9000)
		s:unlock()
		t.eq(s:editWall("remove", "w_dining_kitchen").reason, "ok")
		t.eq(s:place(ITEM, 1, 75, 44, 0).reason, "ok")
		t.eq(s:renovate("floor_kitchen", "clean", nil).reason, "ok")
		local dirty = s:snapshot()
		t.ok(dirty.walls.removed["w_dining_kitchen"] == true)
		t.ok(dirty.spent > 0)
		t.eq(dirty.canUndo, true)
		-- the round resets: a new state replaces the old one
		s = newState("kitchen", 9000)
		local after = s:snapshot()
		t.eq(after.walls, CellMap.noEdits())
		t.eq(after.walls, before.walls)
		t.eq(after.placements, before.placements)
		t.eq(after.surfaces, before.surfaces)
		t.eq(after.spent, before.spent)
		t.eq(after.canUndo, false, "undo history is cleared")
		t.eq(after.canRedo, false)
		s:unlock()
		t.eq(s:undo().reason, "nothing_to_undo")
		t.eq(s:redo().reason, "nothing_to_redo")
	end)

	t.test("a state built for another scope shows the same house with the new scope's rooms", function()
		local k = newState("kitchen")
		local l = newState("living")
		t.eq(k:snapshot().walls, l:snapshot().walls)
		t.eq(#k:snapshot().placements, #l:snapshot().placements, "same furnished house, no shell swap")
		t.ok(table.find(k:zone().scopeRooms :: { string }, "kitchen") ~= nil)
		t.ok(table.find(l:zone().scopeRooms :: { string }, "kitchen") == nil)
		t.ok(table.find(l:zone().scopeRooms :: { string }, "living") ~= nil)
	end)

	t.test("topIsWalls reports a wall step on top of either stack", function()
		local s = newState("kitchen")
		s:unlock()
		t.eq(s:topIsWalls(false), false)
		t.eq(s:place(ITEM, 1, 75, 44, 0).reason, "ok")
		t.eq(s:topIsWalls(false), false)
		t.eq(s:editWall("remove", "w_dining_kitchen").reason, "ok")
		t.eq(s:topIsWalls(false), true)
		t.eq(s:topIsWalls(true), false)
		t.eq(s:undo().reason, "ok")
		t.eq(s:topIsWalls(false), false, "the item step is next")
		t.eq(s:topIsWalls(true), true, "the wall step waits in redo")
		t.eq(s:redo().reason, "ok")
		t.eq(s:topIsWalls(false), true)
	end)

	t.test("one draw per round is shared: every player's house reveals the same surprises", function()
		for _, scope in Zones.available() do
			local drawn = ZoneSurprises.draw(scope, seeded(11))
			local a = newState(scope, 9000, drawn)
			local b = newState(scope, 9000, drawn)
			for _, s in { a, b } do
				s:unlock()
				for _, d in drawn do
					local list = if d.target:sub(1, 5) == "floor"
						then Palette.surfaceReplace.floor
						else Palette.surfaceReplace.wall
					t.eq(s:renovate(d.target, "replace", list.list[1].id).reason, "ok", scope .. " " .. d.target)
				end
			end
			t.eq(#a:snapshot().revealed, #drawn, scope)
			t.eq(a:snapshot().revealed, b:snapshot().revealed)
			t.eq(a:snapshot().spent, b:snapshot().spent)
		end
	end)

	t.test("surprise draws: identical for the same round seed, different across rounds", function()
		for _, scope in Zones.available() do
			t.eq(key(ZoneSurprises.draw(scope, seeded(7))), key(ZoneSurprises.draw(scope, seeded(7))))
			-- consecutive rounds share one server rng, so successive draws differ
			local rng = seeded(99)
			local seen: { [string]: boolean } = {}
			local distinct = 0
			for _ = 1, 20 do
				local k = key(ZoneSurprises.draw(scope, rng))
				if not seen[k] then
					seen[k] = true
					distinct += 1
				end
			end
			t.ok(distinct >= 8, scope .. " distinct rounds " .. distinct)
		end
	end)

	t.test("every drawn target reveals by base id on the scope's whole-house surface list", function()
		for _, scope in Zones.available() do
			local s = newState(scope)
			local ids: { [string]: boolean } = {}
			for _, sf in s:snapshot().surfaces do
				ids[(sf.id:gsub("@.*$", ""))] = true
			end
			for _, e in ZoneSurprises.pool(scope) do
				local base = e.target:gsub("@.*$", "")
				t.ok(ids[base] == true, scope .. " " .. e.id .. " " .. base)
			end
		end
	end)

	t.test("each scope's to-do rows are its own fixes on the whole-house snapshot", function()
		for _, scope in Zones.available() do
			local zone = Zones.get(scope)
			local snap = newState(scope, zone.reference):snapshot()
			t.eq(#snap.fixes, #(zone.fixes or {}), scope)
			for i, def in zone.fixes or {} do
				t.eq(snap.fixes[i].id, def.id)
				t.eq(snap.fixes[i].done, false, scope .. " " .. def.id .. " starts undone")
			end
			local model = TodoModel.build(zone, snap.spent, snap.budget, snap.fixes)
			t.eq(#model.rows, #(zone.fixes or {}), scope)
		end
	end)
end
