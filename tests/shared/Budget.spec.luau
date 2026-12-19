--!strict
local T = require("../T")
local Budget = require("../../src/shared/reno/Budget")
local Types = require("../../src/shared/Types")
local Kitchen = require("../../src/shared/zones/Zones").get("kitchen")
local Surprises = { { id = "mold", target = "wall_w_east_b_a", cost = 1500 } }

type Snap = Budget.SnapshotLike

local function startSnap(): Snap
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

local function item(snap: Snap, id: string): Types.Placement
	for _, p in snap.placements do
		if p.id == id then
			return p
		end
	end
	error("no item " .. id)
end

local function surf(snap: Snap, id: string): Types.Surface
	for _, s in snap.surfaces do
		if s.id == id then
			return s
		end
	end
	error("no surface " .. id)
end

local function remove(snap: Snap, id: string)
	for i, p in snap.placements do
		if p.id == id then
			table.remove(snap.placements, i)
			return
		end
	end
end

local function spent(snap: Snap): number
	return Budget.spent(Kitchen, snap, Surprises)
end

local function allDone(): { Types.FixStatus }
	local out: { Types.FixStatus } = {}
	for _, f in Kitchen.fixes or {} do
		table.insert(out, { id = f.id, done = true })
	end
	return out
end

local function done(snap: Snap, id: string): boolean
	for _, f in Budget.fixStatus(Kitchen, snap) do
		if f.id == id then
			return f.done
		end
	end
	error("no fix " .. id)
end

local function scenario(replaceWall: boolean): Snap
	local snap = startSnap()
	item(snap, "k3").reno = { front = "shaker_bar" }
	item(snap, "k5").reno = { finish = "natural_oak" }
	surf(snap, "floor_dining").reno = { finish = "light_stain" }
	if replaceWall then
		surf(snap, "wall_w_east_b_a").reno = { replaced = "drywall" }
	else
		surf(snap, "wall_w_east_b_a").reno = { finish = "plaster_warm" }
	end
	table.insert(snap.placements, {
		id = "p1",
		itemId = "cab_base60_shaker",
		swatch = 1,
		cellX = 5,
		cellZ = 5,
		rot = 0,
	})
	return snap
end

return function(t: T.Api)
	t.test("worked item costs", function()
		t.eq(Budget.itemCost("cab_base60_oak", { front = "shaker_bar" }), 460)
		t.eq(Budget.itemCost("cab_base60_oak", { front = "raised_oak" }), 375)
		t.eq(Budget.itemCost("cab_base60_oak", { finish = "natural_oak" }), 358)
		t.eq(Budget.itemCost("cab_base90_oak", { paint = "sage" }), 176)
		t.eq(Budget.itemCost("cab_base60_oak", { front = "shaker_bar", paint = "sage" }) - 460, 132)
		t.eq(Budget.itemCost("cab_base90_oak", { cleaned = true }), 104)
		t.eq(Budget.demolition("cab_base60_oak"), 73)
		t.eq(Budget.itemCost("cab_base60_oak", nil), 0)
		t.eq(Budget.itemCost("nope", { cleaned = true }), 0)
	end)

	t.test("worked surface costs", function()
		local snap = startSnap()
		local function cost(id: string, reno: Types.Reno): number
			local s = surf(snap, id)
			s.reno = reno
			return Budget.surfaceCost(Kitchen, s)
		end
		t.eq(cost("floor_dining", { finish = "light_stain" }), 198)
		t.eq(cost("wall_ex_n_kitchen", { paint = "sage" }), 40) -- 5.55 m of north wall, was 5.4
		t.eq(cost("wall_w_east_b_a", { finish = "plaster_warm" }), 76)
		t.eq(cost("wall_w_east_b_a", { replaced = "drywall" }), 302)
		t.eq(cost("floor_dining", { replaced = "tile" }), 1058)
		t.eq(cost("floor_dining", {}), 0)
	end)

	t.test("starting house costs nothing and has all fixes undone", function()
		local snap = startSnap()
		t.eq(spent(snap), 0)
		for _, f in Budget.fixStatus(Kitchen, snap) do
			t.eq(f.done, false, f.id)
		end
	end)

	t.test("scenario A", function()
		local snap = scenario(false)
		t.eq(spent(snap), 2972)
		for _, id in { "door", "top", "floor", "stain" } do
			t.ok(done(snap, id), id)
		end
		t.eq(#Budget.revealed(snap, Surprises), 0)
	end)

	t.test("scenario B reveals the mold", function()
		local snap = scenario(true)
		t.eq(spent(snap), 4698)
		t.ok(done(snap, "stain"))
		local rev = Budget.revealed(snap, Surprises)
		t.eq(rev, { { id = "mold", target = "wall_w_east_b_a", cost = 1500 } })
	end)

	t.test("spend is a diff", function()
		local snap = startSnap()
		local Ladder = require("../../src/shared/reno/Ladder")
		local walnut = Budget.itemCost("cab_base90_oak", { finish = "walnut" })
		local r: Types.Reno = {}
		for _, colour in { "chalk", "greige", "sage", "clay", "navy" } do
			r = Ladder.apply(r, "repaint", colour)
			item(snap, "k1").reno = r
		end
		t.eq(spent(snap), 176)
		-- repaint then refinish costs the refinish only (refinish clears paint)
		r = Ladder.apply(Ladder.apply(nil, "repaint", "sage"), "refinish", "walnut")
		item(snap, "k1").reno = r
		t.eq(spent(snap), walnut)
		-- refinish then repaint costs both
		r = Ladder.apply(Ladder.apply(nil, "refinish", "walnut"), "repaint", "sage")
		item(snap, "k1").reno = r
		t.eq(spent(snap), 176 + walnut)
		-- keep reverts to zero
		item(snap, "k1").reno = Ladder.apply(r, "keep", nil)
		t.eq(spent(snap), 0)
		-- keep after a reface
		item(snap, "k3").reno = Ladder.apply(nil, "reface", "shaker_bar")
		t.eq(spent(snap), 460)
		item(snap, "k3").reno = Ladder.apply(item(snap, "k3").reno, "keep", nil)
		t.eq(spent(snap), 0)
		-- keep after replacing wall_w_east_b_a (mold un-reveals)
		surf(snap, "wall_w_east_b_a").reno = Ladder.apply(nil, "replace", "drywall")
		t.eq(spent(snap), 1802)
		t.eq(#Budget.revealed(snap, Surprises), 1)
		surf(snap, "wall_w_east_b_a").reno = Ladder.apply(surf(snap, "wall_w_east_b_a").reno, "keep", nil)
		t.eq(spent(snap), 0)
		t.eq(#Budget.revealed(snap, Surprises), 0)
	end)

	t.test("removed start item pays demolition, replaced one does not", function()
		local snap = startSnap()
		remove(snap, "k2")
		t.eq(spent(snap), 73)
		table.insert(snap.placements, {
			id = "p1",
			itemId = "cab_base60_shaker",
			swatch = 1,
			cellX = 12,
			cellZ = 26,
			rot = 0,
			replaces = "k2",
		})
		t.eq(spent(snap), 1880)
	end)

	t.test("draft receipt sums and orders unfixed fixes", function()
		local fixes = allDone()
		fixes[4].done = false
		fixes[2].done = false
		local r = Budget.draftReceipt(Kitchen, 9900, 9000, fixes)
		local sum = 0
		for _, l in r.lines do
			sum += l.points
		end
		t.eq(sum, r.final)
		t.eq(r.lines[1].kind, "Design")
		t.eq(r.lines[1].points, 800)
		local ids: { string } = {}
		for _, l in r.lines do
			if l.fixId ~= nil then
				table.insert(ids, l.fixId)
			end
		end
		t.eq(ids, { "top", "stain" })
	end)

	t.test("door fix is done by removing s3", function()
		local snap = startSnap()
		t.eq(done(snap, "door"), false)
		remove(snap, "k3")
		t.ok(done(snap, "door"))
	end)

	t.test("fix status rules", function()
		local snap = startSnap()
		item(snap, "k3").reno = { cleaned = true }
		t.eq(done(snap, "door"), false)
		item(snap, "k3").reno = { front = "raised_oak" }
		t.ok(done(snap, "door"))
		item(snap, "k3").reno = nil
		t.eq(done(snap, "door"), false)
		table.insert(snap.placements, {
			id = "p1",
			itemId = "cab_base60_shaker",
			swatch = 1,
			cellX = 16,
			cellZ = 26,
			rot = 0,
			replaces = "k3",
		})
		t.ok(done(snap, "door"))

		snap = startSnap()
		item(snap, "k5").reno = { paint = "sage" }
		t.eq(done(snap, "top"), false)
		item(snap, "k5").reno = { front = "shaker_bar" }
		t.eq(done(snap, "top"), false)
		item(snap, "k5").reno = { finish = "walnut" }
		t.ok(done(snap, "top"))

		snap = startSnap()
		surf(snap, "wall_w_east_b_a").reno = { paint = "sage" }
		t.eq(done(snap, "stain"), false)
		surf(snap, "wall_w_east_b_a").reno = { finish = "linen" }
		t.ok(done(snap, "stain"))
		surf(snap, "wall_w_east_b_a").reno = { replaced = "drywall" }
		t.ok(done(snap, "stain"))
	end)

	t.test("bands", function()
		t.eq(Budget.band(0), 1)
		t.eq(Budget.band(249), 1)
		t.eq(Budget.band(250), 2)
		t.eq(Budget.band(999), 2)
		t.eq(Budget.band(1000), 3)
		t.eq(Budget.band(2999), 3)
		t.eq(Budget.band(3000), 4)
	end)

	t.test("a good surprise refunds by the replaced share of the target's area", function()
		local zone: any = {
			walls = {},
			rooms = {},
			wallHeight = 2.4,
			surfaceInfo = { ["floor_a@x"] = { room = "x", area = 3 }, ["floor_a@y"] = { room = "y", area = 1 } },
		}
		local function surface(id: string, replaced: boolean): Types.Surface
			return {
				id = id,
				kind = "floor",
				ref = "x",
				cond = "worn",
				reno = if replaced then { replaced = "tile" } else {},
			} :: any
		end
		local drawn = { { id = "good", target = "floor_a", cost = -400 } }
		local function refund(xs: boolean, ys: boolean, z: any): number
			local snap = { placements = {}, surfaces = { surface("floor_a@x", xs), surface("floor_a@y", ys) } }
			local rev = Budget.revealed(snap :: any, drawn, z)
			return if rev[1] then rev[1].cost else 0
		end
		t.eq(refund(false, false, zone), 0)
		t.eq(refund(false, true, zone), -100) -- a quarter of the area
		t.eq(refund(true, false, zone), -300)
		t.eq(refund(true, true, zone), -400)
		t.eq(refund(false, true, nil), -400) -- no zone, no scaling
		-- a cost (positive) is never scaled
		drawn[1].cost = 800
		t.eq(refund(false, true, zone), 800)
	end)
end
