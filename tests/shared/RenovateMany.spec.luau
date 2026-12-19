--!strict
-- Phase 5 task 16e: RenovateMany. HouseState applies one tier to several targets all or nothing,
-- as one undo step, with the scope and tier rules of single Renovate; ArgCheck gates the shape.
local T = require("../T")
local ArgCheck = require("../../src/shared/house/ArgCheck")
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

local function house(): HouseState.State
	local s = HouseState.new(Kitchen, CONTENT, {}, Zones.house)
	s:unlock()
	return s
end

local function surfaceOf(s: HouseState.State, id: string): Types.Surface
	for _, sf in s:snapshot().surfaces do
		if sf.id == id then
			return sf
		end
	end
	error("no surface " .. id)
end

-- A surface outside the kitchen scope.
local function foreign(): string
	for _, id in { "floor_bedroom2", "floor_bath" } do
		for _, sf in house():snapshot().surfaces do
			if sf.id == id then
				return id
			end
		end
	end
	error("no foreign surface")
end

return function(t: T.Api)
	local nan, inf = 0 / 0, math.huge

	t.test("one tier on several surfaces, one undo step", function()
		local s = house()
		local before = s:snapshot().spent
		local r = s:renovateMany({ "wall_ex_n_kitchen", "floor_kitchen", "floor_dining" }, "refinish", "dark_stain")
		-- floors take floor finishes, walls take wall finishes: a mixed batch is refused whole
		t.eq(r.ok, false)
		t.eq(s:snapshot().spent, before)
		local ok = s:renovateMany({ "floor_kitchen", "floor_dining" }, "refinish", "dark_stain")
		t.eq(ok.ok, true)
		t.eq(surfaceOf(s, "floor_kitchen").reno.finish, "dark_stain")
		t.eq(surfaceOf(s, "floor_dining").reno.finish, "dark_stain")
		t.eq(s:undo().ok, true)
		t.eq(surfaceOf(s, "floor_kitchen").reno.finish, nil)
		t.eq(surfaceOf(s, "floor_dining").reno.finish, nil)
		t.eq(s:snapshot().spent, before)
		t.eq(s:redo().ok, true)
		t.eq(surfaceOf(s, "floor_dining").reno.finish, "dark_stain")
	end)

	t.test("all or nothing: one refused target changes nothing", function()
		local s = house()
		local before = s:snapshot().spent
		-- a floor cannot be repainted (locked), so the batch fails after a valid first target
		local r = s:renovateMany({ "wall_ex_n_kitchen", "floor_kitchen" }, "repaint", "sage")
		t.eq(r.ok, false)
		t.eq(s:snapshot().canUndo, false)
		t.eq(s:snapshot().spent, before)
		t.eq(surfaceOf(s, "wall_ex_n_kitchen").reno.paint, nil)
	end)

	t.test("a batch of one behaves as Renovate", function()
		local a, b = house(), house()
		t.eq(a:renovate("wall_ex_n_kitchen", "repaint", "clay").ok, true)
		t.eq(b:renovateMany({ "wall_ex_n_kitchen" }, "repaint", "clay").ok, true)
		t.eq(surfaceOf(a, "wall_ex_n_kitchen").reno, surfaceOf(b, "wall_ex_n_kitchen").reno)
		t.eq(a:snapshot().spent, b:snapshot().spent)
	end)

	t.test("a batch that changes nothing records no undo step", function()
		local s = house()
		t.eq(s:renovateMany({ "wall_ex_n_kitchen" }, "keep", nil).ok, true)
		t.eq(s:snapshot().canUndo, false)
	end)

	t.test("scope: a surface outside the scope refuses the whole batch", function()
		local s = house()
		local before = s:snapshot().spent
		local r = s:renovateMany({ "floor_kitchen", foreign() }, "refinish", "dark_stain")
		t.eq(r.ok, false)
		t.eq(r.reason, "out_of_scope")
		t.eq(surfaceOf(s, "floor_kitchen").reno.finish, nil)
		t.eq(s:snapshot().spent, before)
	end)

	t.test("unknown ids, duplicates and bad shapes are refused", function()
		local s = house()
		t.eq(s:renovateMany({ "floor_kitchen", "nope" }, "refinish", "dark_stain").reason, "not_found")
		t.eq(s:renovateMany({ "floor_kitchen", "floor_kitchen" }, "refinish", "dark_stain").reason, "bad_args")
		t.eq(s:renovateMany({}, "refinish", "dark_stain").reason, "bad_args")
		t.eq(s:renovateMany("floor_kitchen", "refinish", "dark_stain").reason, "bad_args")
		t.eq(s:renovateMany({ 5 }, "refinish", "dark_stain").reason, "bad_args")
		t.eq(s:renovateMany({ [2] = "floor_kitchen" }, "refinish", "dark_stain").reason, "bad_args")
		t.eq(s:snapshot().canUndo, false)
	end)

	t.test("more than 32 targets are refused", function()
		local s = house()
		local many: { string } = {}
		for i = 1, 33 do
			table.insert(many, "floor_kitchen_" .. i)
		end
		t.eq(s:renovateMany(many, "refinish", "dark_stain").reason, "bad_args")
	end)

	t.test("a locked house refuses a batch", function()
		local s = house()
		s:lock()
		t.eq(s:renovateMany({ "floor_kitchen" }, "refinish", "dark_stain").ok, false)
	end)

	t.test("ArgCheck.renovateMany", function()
		t.eq(ArgCheck.renovateMany({ "a", "b" }, "repaint", "sage"), true)
		t.eq(ArgCheck.renovateMany({ "a" }, "clean", nil), true)
		t.eq(ArgCheck.renovateMany({}, "clean", nil), false)
		t.eq(ArgCheck.renovateMany(nil, "clean", nil), false)
		t.eq(ArgCheck.renovateMany("a", "clean", nil), false)
		t.eq(ArgCheck.renovateMany({ "a", "a" }, "clean", nil), false)
		t.eq(ArgCheck.renovateMany({ "a", 5 }, "clean", nil), false)
		t.eq(ArgCheck.renovateMany({ "a", nan }, "clean", nil), false)
		t.eq(ArgCheck.renovateMany({ "a", inf }, "clean", nil), false)
		t.eq(ArgCheck.renovateMany({ "a", "" }, "clean", nil), false)
		t.eq(ArgCheck.renovateMany({ [2] = "a" }, "clean", nil), false)
		t.eq(ArgCheck.renovateMany({ x = "a" }, "clean", nil), false)
		t.eq(ArgCheck.renovateMany({ "a" }, "paint", nil), false)
		t.eq(ArgCheck.renovateMany({ "a" }, "clean", 3), false)
		t.eq(ArgCheck.renovateMany({ "a" }, nan, nil), false)
		local ok32: { string } = {}
		for i = 1, 32 do
			table.insert(ok32, "t" .. i)
		end
		t.eq(ArgCheck.renovateMany(ok32, "clean", nil), true)
		table.insert(ok32, "t33")
		t.eq(ArgCheck.renovateMany(ok32, "clean", nil), false)
	end)
end
