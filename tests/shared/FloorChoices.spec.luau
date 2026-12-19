--!strict
-- Phase 5 task 16d: floor replace options, the match option, and hidden hardwood that shows only
-- on a wood pick.
local T = require("../T")
local Budget = require("../../src/shared/reno/Budget")
local Ladder = require("../../src/shared/reno/Ladder")
local Look = require("../../src/shared/reno/Look")
local Materials = require("../../src/shared/reno/Materials")
local Palette = require("../../src/shared/reno/Palette")
local HouseState = require("../../src/shared/house/HouseState")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")

local Kitchen = Zones.get("kitchen")
local CONTENT: HouseState.Content = {
	budget = Kitchen.reference,
	startItems = Kitchen.startItems,
	startSurfaces = Kitchen.startSurfaces,
	fixes = Kitchen.fixes,
}
local FLOOR = "floor_kitchen"

local function house(withHardwood: boolean): HouseState.State
	local surprises = if withHardwood then { { id = "hardwood", target = FLOOR, cost = -500 } } else {}
	local s = HouseState.new(Kitchen, CONTENT, surprises, Zones.house)
	s:unlock()
	return s
end

local function floorOf(s: HouseState.State, id: string?): Types.Surface
	for _, sf in s:snapshot().surfaces do
		if sf.id == (id or FLOOR) then
			return sf
		end
	end
	error("no surface")
end

local function startOf(id: string): Types.StartSurface
	for _, sf in Kitchen.startSurfaces or {} do
		if sf.id == id then
			return sf
		end
	end
	error("no start surface")
end

local function nonHidden(): { Palette.SurfaceOption }
	local out: { Palette.SurfaceOption } = {}
	for _, o in Palette.surfaceReplace.floor.list do
		if not o.hidden then
			table.insert(out, o)
		end
	end
	return out
end

return function(t: T.Api)
	t.test("about eight floor options, every one prices and has a real material", function()
		local list = nonHidden()
		t.ok(#list >= 9, "eight families plus match")
		local zone = Kitchen
		for _, o in list do
			local surface = { id = FLOOR, kind = "floor", ref = "kitchen", cond = "good", reno = { replaced = o.id } }
			t.ok(Budget.surfaceCost(zone, surface :: any) > 0, o.id)
			t.ok(o.materialId == nil or Materials.byId[o.materialId] ~= nil, o.id)
		end
	end)

	t.test("match is priced as the cheapest option and is not offered as a wood", function()
		local cheapest = math.huge
		for _, o in nonHidden() do
			if not o.match then
				cheapest = math.min(cheapest, o.rate)
			end
		end
		t.eq(Palette.surfaceReplace.floor.byId.match.rate, cheapest)
		t.eq(Palette.surfaceReplace.floor.byId.match.wood, nil)
	end)

	t.test("match keeps each patch's own start finish", function()
		for _, sf in Kitchen.startSurfaces or {} do
			if sf.kind == "floor" then
				local look = Look.surface({
					kind = "floor",
					cond = sf.cond,
					flaw = nil,
					reno = { replaced = "match" },
					color = sf.color,
					material = sf.material,
				})
				t.eq(look.color, sf.color, sf.id)
				t.eq(look.material, sf.material, sf.id)
				t.eq(look.materialId, nil)
			end
		end
	end)

	t.test("bad option ids are refused, hidden ones included", function()
		local s = house(true)
		for _, bad in { "nope", "found_oak", "", "Carpet" } do
			t.eq(s:renovate(FLOOR, "replace", bad).ok, false, bad)
		end
		t.eq(s:renovateMany({ FLOOR }, "replace", "found_oak").ok, false)
		t.eq(s:renovateMany({ FLOOR }, "replace", 5 :: any).ok, false)
		t.eq(#s:snapshot().revealed, 0)
		t.eq(floorOf(s).reno.replaced, nil)
	end)

	t.test("hardwood reveals only on wood picks", function()
		for _, o in nonHidden() do
			local s = house(true)
			t.eq(s:renovate(FLOOR, "replace", o.id).ok, true, o.id)
			local snap = s:snapshot()
			t.eq(#snap.revealed, if o.wood == true then 1 else 0, o.id)
			t.eq(floorOf(s).reno.replaced, if o.wood == true then "found_oak" else o.id, o.id)
		end
	end)

	t.test("a wood pick without hidden hardwood builds as chosen", function()
		local s = house(false)
		t.eq(s:renovate(FLOOR, "replace", "laminate").ok, true)
		t.eq(floorOf(s).reno.replaced, "laminate")
		t.eq(#s:snapshot().revealed, 0)
	end)

	t.test("revealed hardwood shows the oak look and costs a third of the oak price", function()
		local s = house(true)
		s:renovate(FLOOR, "replace", "laminate")
		local snap = s:snapshot()
		local sf = floorOf(s)
		local look = Look.surface({
			kind = "floor",
			cond = sf.cond,
			flaw = sf.flaw,
			reno = sf.reno,
			color = startOf(FLOOR).color,
			material = startOf(FLOOR).material,
		})
		t.eq(look.materialId, "plank_oak")
		local info = (Kitchen.surfaceInfo or {})[FLOOR]
		local area = if info then info.area else 0
		local oak = Palette.surfaceReplace.floor.byId.plank.rate
		local target = area * oak / 3
		t.ok(math.abs(snap.spent - target) <= 2, string.format("spent %d vs third %f", snap.spent, target))
		t.ok(snap.revealed[1].cost < 0)
	end)

	t.test("the charge is the picked option, the net a third of oak, the notice the real saving", function()
		local area = ((Kitchen.surfaceInfo or {})[FLOOR] :: any).area
		local oak = Palette.surfaceReplace.floor.byId.plank.rate
		for _, id in { "laminate", "plank" } do
			local rate = Palette.surfaceReplace.floor.byId[id].rate
			-- the preview price of the pick, with no hardwood under it
			local plain = house(false)
			plain:renovate(FLOOR, "replace", id)
			local previewPrice = plain:snapshot().spent
			local s = house(true)
			s:renovate(FLOOR, "replace", id)
			local snap = s:snapshot()
			local net = snap.spent
			t.ok(math.abs(net - area * oak / 3) <= 2, string.format("%s net %d vs %f", id, net, area * oak / 3))
			-- the notice is what the player really saves against the preview
			t.ok(math.abs(-snap.revealed[1].cost - (previewPrice - net)) <= 2, id .. " notice")
			t.ok(math.abs(previewPrice - area * rate) <= 2, id .. " preview price")
			-- the stored look is found_oak, and the picked id never leaves the server
			t.eq(floorOf(s).reno.replaced, "found_oak")
			t.eq(floorOf(s).reno.pick, nil)
		end
	end)

	t.test("undo and a later pick restore the picked charge", function()
		local s = house(true)
		s:renovate(FLOOR, "replace", "laminate")
		local first = s:snapshot().spent
		s:renovate(FLOOR, "replace", "plank")
		s:undo()
		t.eq(s:snapshot().spent, first)
		s:undo()
		t.eq(s:snapshot().spent, 0)
		s:redo()
		t.eq(s:snapshot().spent, first)
	end)

	t.test("same result for the same pick in every house of a round", function()
		local a, b = house(true), house(true)
		a:renovate(FLOOR, "replace", "plank")
		b:renovate(FLOOR, "replace", "plank")
		t.eq(a:snapshot().spent, b:snapshot().spent)
		t.eq(#a:snapshot().revealed, 1)
		t.eq(#b:snapshot().revealed, 1)
	end)

	t.test("undo hides the reveal and a later non-wood pick never shows it", function()
		local s = house(true)
		s:renovate(FLOOR, "replace", "plank")
		s:undo()
		t.eq(#s:snapshot().revealed, 0)
		s:renovate(FLOOR, "replace", "tile")
		t.eq(#s:snapshot().revealed, 0)
		s:renovate(FLOOR, "replace", "laminate")
		t.eq(#s:snapshot().revealed, 1)
		s:renovate(FLOOR, "replace", "carpet")
		t.eq(#s:snapshot().revealed, 0)
	end)

	t.test("RenovateMany reveals through a wood pick and match applies to each target", function()
		local s = house(true)
		local ids: { string } = {}
		for _, id in { "floor_kitchen", "floor_dining" } do
			table.insert(ids, id)
		end
		t.eq(s:renovateMany(ids, "replace", "match").ok, true)
		t.eq(#s:snapshot().revealed, 0)
		for _, id in ids do
			t.eq(floorOf(s, id).reno.replaced, "match")
		end
		t.eq(s:renovateMany(ids, "replace", "plank").ok, true)
		t.eq(#s:snapshot().revealed, 1)
		t.eq(floorOf(s).reno.replaced, "found_oak")
	end)

	t.test("missed hardwood is listed only once locked and never when revealed", function()
		local s = house(true)
		t.eq(s:snapshot().missed, nil)
		local fresh =
			HouseState.new(Kitchen, CONTENT, { { id = "hardwood", target = FLOOR, cost = -500 } }, Zones.house)
		fresh:lock()
		t.eq(fresh:snapshot().missed, nil, "locked but never unlocked: nothing leaks")
		s:lock()
		t.eq(s:snapshot().missed, { "hardwood" })
		local r = house(true)
		r:renovate(FLOOR, "replace", "plank")
		r:unlock()
		r:lock()
		t.eq(r:snapshot().missed, {})
		local none = house(false)
		none:unlock()
		none:lock()
		t.eq(none:snapshot().missed, {})
	end)

	t.test("found oak is never in the option list", function()
		for _, id in Ladder.options("floor", "replace") do
			t.ok(id ~= "found_oak")
		end
	end)
end
