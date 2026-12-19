--!strict
local T = require("../T")
local Budget = require("../../src/shared/reno/Budget")
local LadderModel = require("../../src/shared/ui/LadderModel")
local Types = require("../../src/shared/Types")
local Kitchen = require("../../src/shared/zones/Zones").get("kitchen")

local function startSnap(): Budget.SnapshotLike
	local placements: { Types.Placement } = {}
	for _, s in Kitchen.startItems or {} do
		table.insert(placements, table.clone(s))
	end
	local surfaces: { Types.Surface } = {}
	for _, s in Kitchen.startSurfaces or {} do
		table.insert(surfaces, { id = s.id, kind = s.kind, ref = s.ref, cond = s.cond, flaw = s.flaw, reno = {} })
	end
	return { placements = placements, surfaces = surfaces }
end

local function build(id: string, snap: Budget.SnapshotLike?): LadderModel.Model
	return LadderModel.build(id, snap or startSnap(), Kitchen)
end

local function order(m: LadderModel.Model): { string }
	local out: { string } = {}
	for _, b in m.buttons do
		table.insert(out, b.tier)
	end
	return out
end

local function btn(m: LadderModel.Model, tier: string): LadderModel.Button
	for _, b in m.buttons do
		if b.tier == tier then
			return b
		end
	end
	error("no button " .. tier)
end

local function worksList(m: LadderModel.Model): { string }
	local out: { string } = {}
	for _, b in m.buttons do
		if b.works then
			table.insert(out, b.tier)
		end
	end
	return out
end

return function(t: T.Api)
	t.test("button order per target kind", function()
		t.eq(order(build("k1")), { "clean", "repaint", "refinish", "reface", "replace", "remove" })
		t.eq(order(build("wall_w_east_b_a")), { "clean", "repaint", "refinish", "replace" })
		t.eq(order(build("floor_dining")), { "clean", "refinish", "replace" })
	end)

	t.test("move and rotate are for items only", function()
		t.eq(build("k1").move, true)
		t.eq(build("k1").rotate, true)
		t.eq(build("wall_w_east_b_a").move, false)
		t.eq(build("floor_dining").rotate, false)
		t.eq(#build("nope").buttons, 0)
	end)

	t.test("locks and glyphs match Ladder.check", function()
		local s3 = build("k3")
		t.eq(btn(s3, "clean").locked, false)
		t.eq(btn(s3, "repaint").locked, true)
		t.eq(btn(s3, "repaint").lockIcon, "broken")
		t.eq(btn(s3, "refinish").locked, true)
		t.eq(btn(s3, "refinish").lockIcon, "broken")
		t.eq(btn(s3, "reface").locked, false)
		t.eq(btn(s3, "reface").lockIcon, nil)
		-- nothing to clean on a good cabinet shows the good glyph
		local s4 = build("k4")
		t.eq(btn(s4, "clean").locked, true)
		t.eq(btn(s4, "clean").lockIcon, "good")
		-- a damaged wall cannot be cleaned
		t.eq(btn(build("wall_w_east_b_a"), "clean").locked, true)
		t.eq(btn(build("wall_w_east_b_a"), "clean").lockIcon, "damaged")
		t.eq(btn(build("wall_w_ridge_dl_b"), "clean").lockIcon, "good")
		t.eq(btn(build("k1"), "clean").locked, false)
	end)

	t.test("costs match the worked numbers", function()
		local s1 = build("k1")
		t.eq(btn(s1, "clean").cost, 104)
		t.eq(btn(s1, "repaint").cost, 176)
		t.eq(btn(build("k2"), "reface").cost, 375)
		t.eq(btn(build("k5"), "refinish").cost, 358)
		t.eq(btn(build("wall_w_east_b_a"), "refinish").cost, 76)
		t.eq(btn(build("wall_w_east_b_a"), "replace").cost, 302)
		t.eq(btn(build("floor_dining"), "refinish").cost, 198)
		-- cheapest floor option is carpet at $30 per square metre
		t.eq(btn(build("floor_dining"), "replace").cost, 529)
		t.eq(btn(build("k2"), "remove").cost, 73)
		t.eq(btn(build("k2"), "replace").cost, nil)
	end)

	t.test("buttons carry no band", function()
		t.eq((btn(build("k1"), "clean") :: any).band, nil)
	end)

	t.test("tool names", function()
		t.eq(LadderModel.toolName("refinish"), "Refinish")
		t.eq(LadderModel.toolName("catalog"), "Catalog")
		t.eq(LadderModel.toolName("wall"), "Wall")
		t.eq(LadderModel.toolName("cutDoor"), "Cut door")
		t.eq(LadderModel.toolName("closeDoor"), "Close door")
		t.eq(LadderModel.toolName("nope"), nil)
	end)

	t.test("fits mirrors the unlocked buttons and never arms remove or item replace", function()
		local snap = startSnap()
		for _, id in { "k1", "k2", "wall_w_east_b_a", "floor_dining" } do
			for _, b in build(id, snap).buttons do
				if b.tier ~= "remove" and b.tier ~= "keep" and not (id:sub(1, 1) == "k" and b.tier == "replace") then
					t.eq(LadderModel.fits(id, snap, b.tier), not b.locked)
				end
			end
		end
		t.eq(LadderModel.fits("k2", snap, "remove"), false)
		t.eq(LadderModel.fits("k2", snap, "replace"), false)
		t.eq(LadderModel.fits("k1", snap, "keep"), false)
		t.eq(LadderModel.fits("nope", snap, "clean"), false)
		local ids = LadderModel.fitting(snap, "clean")
		t.eq(table.find(ids, "k1") ~= nil, LadderModel.fits("k1", snap, "clean"))
		t.eq(table.find(ids, "nope"), nil)
	end)

	t.test("keep is absent when unchanged and negative when changed", function()
		t.eq(btn(build("k3"), "clean").tier, "clean")
		t.eq(order(build("k3"))[1], "clean")
		local snap = startSnap()
		snap.placements[3].reno = { front = "shaker_bar" }
		local m = build("k3", snap)
		t.eq(order(m)[1], "keep")
		t.eq(btn(m, "keep").cost, -460)
		t.eq(btn(m, "keep").locked, false)
		-- the next tier's cost is a delta on top of what is already spent
		t.eq(btn(m, "clean").cost, Budget.itemCost("cab_base60_oak", { front = "shaker_bar", cleaned = true }) - 460)
		for _, surface in snap.surfaces do
			if surface.id == "wall_w_east_b_a" then
				surface.reno = { finish = "plaster_warm" }
			end
		end
		local w = build("wall_w_east_b_a", snap)
		t.eq(btn(w, "keep").cost, -76)
	end)

	t.test("fixes and works: s2", function()
		local s2 = build("k2")
		-- cab_base60_oak parts: 1 frame, 2 door, 3 knob, 4 top
		t.eq(btn(s2, "reface").fixes, { 2, 3 })
		t.eq(btn(s2, "reface").works, true)
		t.eq(btn(s2, "clean").fixes, { 2 })
		t.eq(btn(s2, "clean").works, false)
		t.eq(btn(s2, "repaint").locked, false)
		t.eq(btn(s2, "repaint").fixes, { 2 })
		t.eq(btn(s2, "repaint").works, false)
		t.eq(worksList(s2), { "reface" })
	end)

	t.test("fixes and works: s3", function()
		local s3 = build("k3")
		t.eq(btn(s3, "reface").fixes, { 2 })
		t.eq(btn(s3, "reface").works, true)
		t.eq(btn(s3, "clean").fixes, { 1 })
		t.eq(btn(s3, "clean").works, false)
		t.eq(btn(s3, "repaint").fixes, {})
		t.eq(worksList(s3), { "reface" })
	end)

	t.test("fixes and works: s5", function()
		local s5 = build("k5")
		t.eq(btn(s5, "refinish").fixes, { 2, 4 })
		t.eq(btn(s5, "refinish").works, true)
		t.eq(btn(s5, "clean").fixes, { 2 })
		t.eq(btn(s5, "clean").works, false)
		t.eq(btn(s5, "repaint").fixes, { 2 })
		t.eq(btn(s5, "repaint").works, false)
		t.eq(btn(s5, "reface").works, false)
		t.eq(worksList(s5), { "refinish" })
	end)

	t.test("fixes and works: wall_w_east_b_a", function()
		local w = build("wall_w_east_b_a")
		t.eq(btn(w, "refinish").fixes, { 1 })
		t.eq(btn(w, "replace").fixes, { 1 })
		t.eq(btn(w, "repaint").fixes, {})
		t.eq(btn(w, "clean").fixes, {})
		t.eq(worksList(w), { "refinish", "replace" })
	end)

	t.test("works falls back to every unfixed piece when no required fix remains", function()
		local snap = startSnap()
		-- s1 has three worn pieces and no required fix: clean fixes all three
		local s1 = build("k1", snap)
		t.eq(btn(s1, "clean").fixes, { 1, 2, 3 })
		t.eq(worksList(s1), { "clean", "repaint", "refinish" })
		-- s4 is all good: nothing works
		t.eq(worksList(build("k4", snap)), {})
	end)

	t.test("optionCost is the per-option delta", function()
		local snap = startSnap()
		t.eq(LadderModel.optionCost("k3", snap, Kitchen, "reface", "shaker_bar"), 460)
		t.eq(LadderModel.optionCost("k3", snap, Kitchen, "reface", "raised_oak"), 375)
		t.eq(LadderModel.optionCost("floor_dining", snap, Kitchen, "replace", "tile"), 1058)
		t.eq(LadderModel.optionCost("k3", snap, Kitchen, "keep", nil), 0)
		t.eq(LadderModel.optionCost("nope", snap, Kitchen, "clean", nil), nil)
	end)

	t.test("a required fix on a base id also fires on its face pieces (@room suffix)", function()
		local zone = table.clone(Kitchen)
		zone.fixes = { { id = "stain", target = "wall_w_east_b_a", icon = "stain" } }
		local snap: Budget.SnapshotLike = {
			placements = {},
			surfaces = {
				{ id = "wall_w_east_b_a@kitchen", kind = "wall", ref = "w_east_b", cond = "worn", reno = {} },
			},
		}
		local m = LadderModel.build("wall_w_east_b_a@kitchen", snap, zone)
		t.ok(btn(m, "clean").works, "the fix is on the base id, the piece carries a suffix")
		t.eq(Budget.baseId("wall_w_east_b_a@kitchen"), "wall_w_east_b_a")
		t.eq(Budget.baseId("floor_dining"), "floor_dining")
	end)

	t.test("a floor strip prices free in the preview once the room's other floors are replaced", function()
		local Zones = require("../../src/shared/zones/Zones")
		local HouseState = require("../../src/shared/house/HouseState")
		local Ladder = require("../../src/shared/reno/Ladder")
		local tile = (Ladder.options("floor", "replace"))[1]
		local zone = Zones.get("kitchen")
		local s = HouseState.new(zone, zone, nil, Zones.house)
		s:unlock()
		t.eq(s:editWall("remove", "w_dining_kitchen").reason, "ok")
		local live = s:zone()
		local strip = "floor_strip_w_dining_kitchen"
		-- other floors of the room still bare: patching the strip costs 4.2 m x $40
		t.eq(LadderModel.optionCost(strip, s:snapshot(), live, "replace", tile), 168)
		t.eq(btn(LadderModel.build(strip, s:snapshot(), live), "replace").cost, 168)
		s:renovate("floor_kitchen", "replace", tile)
		s:renovate("floor_dining", "replace", tile)
		t.eq(LadderModel.optionCost(strip, s:snapshot(), live, "replace", tile), 0, "free: the room is fully replaced")
		t.eq(btn(LadderModel.build(strip, s:snapshot(), live), "replace").cost, 0)
	end)
	t.test("many: commonKind needs surfaces of one kind", function()
		local snap = startSnap()
		t.eq(LadderModel.commonKind({ "floor_kitchen", "floor_dining" }, snap), "floor")
		t.eq(LadderModel.commonKind({ "wall_ex_n_kitchen", "wall_w_east_b_a" }, snap), "wall")
		t.eq(LadderModel.commonKind({ "floor_kitchen", "wall_ex_n_kitchen" }, snap), nil)
		t.eq(LadderModel.commonKind({ "k1", "wall_ex_n_kitchen" }, snap), nil)
		t.eq(LadderModel.commonKind({}, snap), nil)
	end)

	t.test("many: the deck floor and indoor floors never share a belt", function()
		local snap = startSnap()
		t.eq(LadderModel.commonKind({ "floor_deck" }, snap), "floor")
		t.eq(LadderModel.commonKind({ "floor_kitchen", "floor_deck" }, snap), nil)
		t.eq(LadderModel.commonKind({ "floor_deck", "floor_dining" }, snap), nil)
		t.eq(LadderModel.isDeckTargets({ "floor_deck" }, snap), true)
		t.eq(LadderModel.isDeckTargets({ "floor_kitchen" }, snap), false)
		t.eq(LadderModel.isDeckTargets({}, snap), false)
		-- the many belt of the deck offers deck finishes (a replace price exists), and its single belt matches
		local one = LadderModel.buildMany({ "floor_deck", "floor_deck" }, snap, Kitchen)
		local replace = nil
		for _, b in one.buttons do
			if b.tier == "replace" then
				replace = b
			end
		end
		t.ok(replace ~= nil and replace.cost ~= nil, "the deck replace button is priced from deck boards")
	end)

	t.test("many: one target equals the single belt and cost", function()
		local snap = startSnap()
		local one = LadderModel.buildMany({ "wall_ex_n_kitchen" }, snap, Kitchen)
		t.eq(order(one), order(build("wall_ex_n_kitchen")))
		t.eq(
			LadderModel.optionCostMany({ "floor_kitchen" }, snap, Kitchen, "refinish", "dark_stain"),
			LadderModel.optionCost("floor_kitchen", snap, Kitchen, "refinish", "dark_stain")
		)
	end)

	t.test("many: the cost is the sum and the belt follows the surfaces", function()
		local snap = startSnap()
		local a = LadderModel.optionCost("floor_kitchen", snap, Kitchen, "refinish", "dark_stain") or 0
		local b = LadderModel.optionCost("floor_dining", snap, Kitchen, "refinish", "dark_stain") or 0
		local both =
			LadderModel.optionCostMany({ "floor_kitchen", "floor_dining" }, snap, Kitchen, "refinish", "dark_stain")
		t.eq(both, a + b)
		local m = LadderModel.buildMany({ "floor_kitchen", "floor_dining" }, snap, Kitchen)
		t.eq(btn(m, "refinish").locked, false)
		t.eq(m.move, false)
		t.eq(LadderModel.fitsAll({ "floor_kitchen", "floor_dining" }, snap, "refinish"), true)
		t.eq(LadderModel.fitsAll({ "floor_kitchen", "floor_dining" }, snap, "repaint"), false)
		t.eq(#LadderModel.buildMany({ "floor_kitchen", "wall_ex_n_kitchen" }, snap, Kitchen).buttons, 0)
	end)
	t.test("a tap on the armed tier previews again after a confirm, and disarms in a preview", function()
		t.eq(LadderModel.armedTierTap("repaint", "repaint", "selected", false), "proceed")
		t.eq(LadderModel.armedTierTap("repaint", "repaint", "previewing", false), "disarm")
		t.eq(LadderModel.armedTierTap("clean", "clean", "selected", true), "disarm")
		t.eq(LadderModel.armedTierTap(nil, "repaint", "selected", false), "proceed")
		t.eq(LadderModel.armedTierTap("clean", "repaint", "previewing", false), "proceed")
	end)
end
