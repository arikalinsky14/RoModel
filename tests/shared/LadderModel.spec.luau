--!strict
local T = require("../T")
local Budget = require("../../src/shared/reno/Budget")
local LadderModel = require("../../src/shared/ui/LadderModel")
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

local function build(id: string, snap: Budget.SnapshotLike?): LadderModel.Model
	return LadderModel.build(id, snap or startSnap(), TestZone)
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
		t.eq(order(build("s1")), { "clean", "repaint", "refinish", "reface", "replace", "remove" })
		t.eq(order(build("wall_K_W")), { "clean", "repaint", "refinish", "replace" })
		t.eq(order(build("floor_dining")), { "clean", "refinish", "replace" })
	end)

	t.test("move and rotate are for items only", function()
		t.eq(build("s1").move, true)
		t.eq(build("s1").rotate, true)
		t.eq(build("wall_K_W").move, false)
		t.eq(build("floor_dining").rotate, false)
		t.eq(#build("nope").buttons, 0)
	end)

	t.test("locks and glyphs match Ladder.check", function()
		local s3 = build("s3")
		t.eq(btn(s3, "clean").locked, false)
		t.eq(btn(s3, "repaint").locked, true)
		t.eq(btn(s3, "repaint").lockIcon, "broken")
		t.eq(btn(s3, "refinish").locked, true)
		t.eq(btn(s3, "refinish").lockIcon, "broken")
		t.eq(btn(s3, "reface").locked, false)
		t.eq(btn(s3, "reface").lockIcon, nil)
		-- nothing to clean on a good cabinet shows the good glyph
		local s4 = build("s4")
		t.eq(btn(s4, "clean").locked, true)
		t.eq(btn(s4, "clean").lockIcon, "good")
		-- a damaged wall cannot be cleaned
		t.eq(btn(build("wall_K_W"), "clean").locked, true)
		t.eq(btn(build("wall_K_W"), "clean").lockIcon, "damaged")
		t.eq(btn(build("wall_D_S"), "clean").lockIcon, "good")
		t.eq(btn(build("s1"), "clean").locked, false)
	end)

	t.test("costs match the worked numbers", function()
		local s1 = build("s1")
		t.eq(btn(s1, "clean").cost, 104)
		t.eq(btn(s1, "repaint").cost, 176)
		t.eq(btn(build("s2"), "reface").cost, 375)
		t.eq(btn(build("s5"), "refinish").cost, 358)
		t.eq(btn(build("wall_K_W"), "refinish").cost, 76)
		t.eq(btn(build("wall_K_W"), "replace").cost, 302)
		t.eq(btn(build("floor_dining"), "refinish").cost, 198)
		-- cheapest floor option is carpet at $30 per square metre
		t.eq(btn(build("floor_dining"), "replace").cost, 529)
		t.eq(btn(build("s2"), "remove").cost, 73)
		t.eq(btn(build("s2"), "replace").cost, nil)
	end)

	t.test("buttons carry no band", function()
		t.eq((btn(build("s1"), "clean") :: any).band, nil)
	end)

	t.test("tool names", function()
		t.eq(LadderModel.toolName("refinish"), "Refinish")
		t.eq(LadderModel.toolName("catalog"), "Catalog")
		t.eq(LadderModel.toolName("nope"), nil)
	end)

	t.test("fits mirrors the unlocked buttons and never arms remove or item replace", function()
		local snap = startSnap()
		for _, id in { "s1", "s2", "wall_K_W", "floor_dining" } do
			for _, b in build(id, snap).buttons do
				if b.tier ~= "remove" and b.tier ~= "keep" and not (id:sub(1, 1) == "s" and b.tier == "replace") then
					t.eq(LadderModel.fits(id, snap, b.tier), not b.locked)
				end
			end
		end
		t.eq(LadderModel.fits("s2", snap, "remove"), false)
		t.eq(LadderModel.fits("s2", snap, "replace"), false)
		t.eq(LadderModel.fits("s1", snap, "keep"), false)
		t.eq(LadderModel.fits("nope", snap, "clean"), false)
		local ids = LadderModel.fitting(snap, "clean")
		t.eq(table.find(ids, "s1") ~= nil, LadderModel.fits("s1", snap, "clean"))
		t.eq(table.find(ids, "nope"), nil)
	end)

	t.test("keep is absent when unchanged and negative when changed", function()
		t.eq(btn(build("s3"), "clean").tier, "clean")
		t.eq(order(build("s3"))[1], "clean")
		local snap = startSnap()
		snap.placements[3].reno = { front = "shaker_bar" }
		local m = build("s3", snap)
		t.eq(order(m)[1], "keep")
		t.eq(btn(m, "keep").cost, -460)
		t.eq(btn(m, "keep").locked, false)
		-- the next tier's cost is a delta on top of what is already spent
		t.eq(btn(m, "clean").cost, Budget.itemCost("cab_base60_oak", { front = "shaker_bar", cleaned = true }) - 460)
		snap.surfaces[3].reno = { finish = "plaster_warm" }
		local w = build("wall_K_W", snap)
		t.eq(btn(w, "keep").cost, -76)
	end)

	t.test("fixes and works: s2", function()
		local s2 = build("s2")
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
		local s3 = build("s3")
		t.eq(btn(s3, "reface").fixes, { 2 })
		t.eq(btn(s3, "reface").works, true)
		t.eq(btn(s3, "clean").fixes, { 1 })
		t.eq(btn(s3, "clean").works, false)
		t.eq(btn(s3, "repaint").fixes, {})
		t.eq(worksList(s3), { "reface" })
	end)

	t.test("fixes and works: s5", function()
		local s5 = build("s5")
		t.eq(btn(s5, "refinish").fixes, { 2, 4 })
		t.eq(btn(s5, "refinish").works, true)
		t.eq(btn(s5, "clean").fixes, { 2 })
		t.eq(btn(s5, "clean").works, false)
		t.eq(btn(s5, "repaint").fixes, { 2 })
		t.eq(btn(s5, "repaint").works, false)
		t.eq(btn(s5, "reface").works, false)
		t.eq(worksList(s5), { "refinish" })
	end)

	t.test("fixes and works: wall_K_W", function()
		local w = build("wall_K_W")
		t.eq(btn(w, "refinish").fixes, { 1 })
		t.eq(btn(w, "replace").fixes, { 1 })
		t.eq(btn(w, "repaint").fixes, {})
		t.eq(btn(w, "clean").fixes, {})
		t.eq(worksList(w), { "refinish", "replace" })
	end)

	t.test("works falls back to every unfixed piece when no required fix remains", function()
		local snap = startSnap()
		-- s1 has three worn pieces and no required fix: clean fixes all three
		local s1 = build("s1", snap)
		t.eq(btn(s1, "clean").fixes, { 1, 2, 3 })
		t.eq(worksList(s1), { "clean", "repaint", "refinish" })
		-- s4 is all good: nothing works
		t.eq(worksList(build("s4", snap)), {})
	end)

	t.test("optionCost is the per-option delta", function()
		local snap = startSnap()
		t.eq(LadderModel.optionCost("s3", snap, TestZone, "reface", "shaker_bar"), 460)
		t.eq(LadderModel.optionCost("s3", snap, TestZone, "reface", "raised_oak"), 375)
		t.eq(LadderModel.optionCost("floor_dining", snap, TestZone, "replace", "tile"), 1058)
		t.eq(LadderModel.optionCost("s3", snap, TestZone, "keep", nil), 0)
		t.eq(LadderModel.optionCost("nope", snap, TestZone, "clean", nil), nil)
	end)
end
