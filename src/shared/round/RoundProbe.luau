--!strict
-- Round probe plan (round autotest decision 7). A short list of steps that touches every kind of
-- house action once: a repaint, a floor refinish, an item tier, a bought item, a ceiling tier, a
-- ceiling light, a wall removal, a doorway, undo then redo, and a removal. The steps are found on a
-- scratch HouseState (BotPlanner.kit), every one returned ok there, in order, so the same steps on a
-- fresh house of that zone all succeed. Wall edits come first (geometry changes can invalidate later
-- cells), then surfaces, items, purchases, undo and redo, and the removal last.
-- A kind the zone cannot do is left out and listed by `missing`. `check` reads a snapshot taken
-- after the steps and says which effects are not visible. Args may hold nil holes: unpack them with
-- `table.unpack(args, 1, 10)`. No Roblox globals, so Lune can test it.

local Types = require("../Types")
local BotPlanner = require("./BotPlanner")
local Zones = require("../zones/Zones")
local Scope = require("../zones/Scope")
local Catalog = require("../furniture/Catalog")
local Palette = require("../reno/Palette")
local Ladder = require("../reno/Ladder")
local Budget = require("../reno/Budget")

export type Op = BotPlanner.Op
export type Kind =
	"paint"
	| "refinishFloor"
	| "itemTier"
	| "place"
	| "ceiling"
	| "ceilingLight"
	| "wallRemove"
	| "door"
	| "undo"
	| "redo"
	| "remove"
export type Step = { kind: Kind, op: Op, args: { any } }

local RoundProbe = {}

-- Every kind, in the order a plan lists them.
RoundProbe.KINDS = table.freeze({
	"door",
	"ceilingLight",
	"wallRemove",
	"paint",
	"refinishFloor",
	"ceiling",
	"itemTier",
	"place",
	"undo",
	"redo",
	"remove",
} :: { Kind })

local TRIES = 24

-- A small seeded generator (Park-Miller), so the same seed always draws the same plan.
local function newRng(seed: number): BotPlanner.Rng
	local s = (math.floor(math.abs(seed)) * 7919 + 12345) % 2147483646 + 1
	local function nx(): number
		s = (s * 48271) % 2147483647
		return s / 2147483647
	end
	return {
		NextNumber = function(_self: any): number
			return nx()
		end,
		NextInteger = function(_self: any, a: number, b: number): number
			return a + math.floor(nx() * (b - a + 1))
		end,
	}
end

local function shuffled<T>(rng: BotPlanner.Rng, list: { T }): { T }
	local out = table.clone(list)
	for i = #out, 2, -1 do
		local j = rng:NextInteger(1, i)
		out[i], out[j] = out[j], out[i]
	end
	return out
end

local function areaOf(zone: Types.ZoneDef, id: string): number
	local info = if zone.surfaceInfo then zone.surfaceInfo[id] else nil
	return if info then info.area else 0
end

function RoundProbe.plan(zoneId: Types.ZoneId, budget: number, seed: number): { Step }
	local zone = Zones.get(zoneId)
	local rng = newRng(seed)
	local kit = BotPlanner.kit(zone, rng, budget)
	local steps: { Step } = {}
	local function push(kind: Kind, raws: { BotPlanner.Raw })
		for _, raw in raws do
			table.insert(steps, { kind = kind, op = raw.op, args = raw.args })
		end
	end
	local function snap(): Types.Snapshot
		return kit.scratch():snapshot()
	end
	local function live(): Types.ZoneDef
		return kit.scratch():zone()
	end

	-- wall edits first
	-- The doorway goes in first: the scope has one run a doorway fits in (the one the removal
	-- opens), and removing a run takes its doorway with it. So the removal comes second.
	for _, spot in shuffled(rng, kit.doorSpots()) do
		local raws = kit.apply({ { op = "editWall", args = { "door", spot.run, spot.at } } })
		if #raws > 0 then
			push("door", raws)
			break
		end
	end
	-- The ceiling light is bought before the removal: a merged room holds two start fixtures,
	-- and the planner's one-fixture-per-room rule would then refuse every swap.
	local replacedStart: string? = nil
	for _ = 1, TRIES do
		local raws = kit.ceilingLight()
		if #raws > 0 then
			push("ceilingLight", raws)
			if raws[1].op == "replace" then
				replacedStart = tostring(raws[1].args[1])
			end
			break
		end
	end

	local runs: { string } = {}
	for _, run in Zones.house.runs do
		table.insert(runs, run.id)
	end
	for _, runId in shuffled(rng, runs) do
		local raws = kit.apply({ { op = "editWall", args = { "remove", runId } } })
		if #raws > 0 then
			push("wallRemove", raws)
			break
		end
	end

	-- surfaces: the smallest ones in scope, so the plan stays cheap
	local function surfacesOf(kind: string): { string }
		local out: { string } = {}
		local z = live()
		for _, s in snap().surfaces do
			if s.kind == kind and Scope.hasSurface(z, s.id) then
				table.insert(out, s.id)
			end
		end
		table.sort(out, function(a, b)
			local aa, ab = areaOf(z, a), areaOf(z, b)
			if aa ~= ab then
				return aa < ab
			end
			return a < b
		end)
		return out
	end
	local function surfaceStep(kind: Kind, surfaceKind: string, tier: string, options: { string })
		if #options == 0 then
			return
		end
		for _, id in surfacesOf(surfaceKind) do
			for _, option in shuffled(rng, options) do
				local raws = kit.apply({ { op = "renovate", args = { id, tier, option } } })
				if #raws > 0 then
					push(kind, raws)
					return
				end
			end
		end
	end
	local paints: { string } = {}
	for _, p in Palette.paints.list do
		table.insert(paints, p.id)
	end
	surfaceStep("paint", "wall", "repaint", paints)
	surfaceStep("refinishFloor", "floor", "refinish", Ladder.options("floor", "refinish"))
	surfaceStep("ceiling", "ceiling", "repaint", paints)

	-- start items in scope that a tier or a removal may use (floor and wall pieces; the ceiling
	-- fixtures are the ceiling light's business)
	local function startItems(): { string }
		local out: { string } = {}
		local z = live()
		for _, pl in snap().placements do
			if pl.start == true and Scope.hasItem(z, pl) then
				local info = Catalog.byId[pl.itemId]
				if info ~= nil and info.mount ~= "ceiling" and info.mount ~= "doorway" then
					table.insert(out, pl.id)
				end
			end
		end
		return out
	end
	local tiered: string? = nil
	for _, id in shuffled(rng, startItems()) do
		local raws = kit.apply({ { op = "renovate", args = { id, "clean", nil } } })
		if #raws > 0 then
			local after: Types.Placement? = nil
			for _, pl in snap().placements do
				if pl.id == id then
					after = pl
				end
			end
			if after ~= nil and after.reno ~= nil and after.reno.cleaned == true then
				push("itemTier", raws)
				tiered = id
				break
			end
			-- a clean that changed nothing recorded no history, so there is nothing to undo
		end
	end

	-- purchases: the cheapest floor items first
	local floorItems: { string } = {}
	for _, item in Catalog.items do
		if item.dated ~= true and (item.mount == nil or item.mount == "floor") then
			table.insert(floorItems, item.id)
		end
	end
	table.sort(floorItems, function(a, b)
		local pa, pb = Budget.itemPrice(a), Budget.itemPrice(b)
		if pa ~= pb then
			return pa < pb
		end
		return a < b
	end)
	local cheap: { string } = {}
	for i = 1, math.min(10, #floorItems) do
		table.insert(cheap, floorItems[i])
	end
	for _, itemId in shuffled(rng, cheap) do
		local raws = kit.placeFloor(itemId)
		if #raws > 0 then
			push("place", raws)
			break
		end
	end
	-- undo then redo of the step just before
	if #steps > 0 then
		local undone = kit.apply({ { op = "undo", args = {} } })
		if #undone > 0 then
			local redone = kit.apply({ { op = "redo", args = {} } })
			if #redone > 0 then
				push("undo", undone)
				push("redo", redone)
			else
				-- never leave the scratch house one step back: the plan has to match it
				kit.apply({ { op = "redo", args = {} } })
			end
		end
	end

	-- the removal goes last
	for _, id in shuffled(rng, startItems()) do
		if id ~= tiered and id ~= replacedStart then
			local raws = kit.apply({ { op = "remove", args = { id } } })
			if #raws > 0 then
				push("remove", raws)
				break
			end
		end
	end
	return steps
end

local missingCache: { [string]: { Kind } } = {}

-- Kinds this zone cannot do. Every kind is searched exhaustively, so the answer depends on the
-- zone alone, not on the seed or the budget.
function RoundProbe.missing(zoneId: Types.ZoneId): { Kind }
	local cached = missingCache[zoneId]
	if cached == nil then
		local zone = Zones.get(zoneId)
		local made: { [string]: boolean } = {}
		for _, step in RoundProbe.plan(zoneId, zone.reference, 1) do
			made[step.kind] = true
		end
		cached = {}
		for _, kind in RoundProbe.KINDS do
			if not made[kind] then
				table.insert(cached, kind)
			end
		end
		missingCache[zoneId] = cached
	end
	return table.clone(cached)
end

local function surfaceOf(snapshot: Types.Snapshot, id: any): Types.Surface?
	for _, s in snapshot.surfaces do
		if s.id == id then
			return s
		end
	end
	return nil
end

local function placementOf(snapshot: Types.Snapshot, id: any): Types.Placement?
	for _, p in snapshot.placements do
		if p.id == id then
			return p
		end
	end
	return nil
end

local TIER_FIELD: { [string]: string } = {
	repaint = "paint",
	refinish = "finish",
	reface = "front",
	replace = "replaced",
}

-- The problems a post-run snapshot shows against the steps, as short strings that start with the
-- kind. An empty list means every effect is visible. Undo and redo leave no mark of their own, so
-- they are checked as a pair: an undo must be followed by its redo, and a redo must follow an undo.
function RoundProbe.check(snapshot: Types.Snapshot, steps: { Step }): { string }
	local problems: { string } = {}
	local function bad(kind: Kind, what: string)
		table.insert(problems, kind .. ": " .. what)
	end
	for i, step in steps do
		local a = step.args
		local kind = step.kind
		if kind == "paint" or kind == "refinishFloor" or kind == "ceiling" then
			local s = surfaceOf(snapshot, a[1])
			local field = TIER_FIELD[tostring(a[2])]
			local reno: { [string]: any } = if s then s.reno :: any else {}
			if s == nil then
				bad(kind, "no surface " .. tostring(a[1]))
			elseif field == nil or reno[field] ~= a[3] then
				bad(kind, tostring(a[1]) .. " lacks " .. tostring(a[3]))
			end
		elseif kind == "itemTier" then
			local p = placementOf(snapshot, a[1])
			local reno: { [string]: any } = if p and p.reno then p.reno :: any else {}
			if p == nil then
				bad(kind, "no item " .. tostring(a[1]))
			elseif a[2] == "clean" then
				if reno.cleaned ~= true then
					bad(kind, tostring(a[1]) .. " not cleaned")
				end
			elseif TIER_FIELD[tostring(a[2])] == nil or reno[TIER_FIELD[tostring(a[2])]] ~= a[3] then
				bad(kind, tostring(a[1]) .. " lacks " .. tostring(a[3]))
			end
		elseif kind == "place" or kind == "ceilingLight" then
			local itemId = if step.op == "replace" then a[2] else a[1]
			local found = false
			for _, p in snapshot.placements do
				if p.itemId == itemId and p.start ~= true then
					found = true
				end
			end
			if not found then
				bad(kind, "no placement of " .. tostring(itemId))
			end
		elseif kind == "wallRemove" then
			if snapshot.walls.removed[a[2]] ~= true then
				bad(kind, "run " .. tostring(a[2]) .. " still stands")
			end
		elseif kind == "door" then
			local found = false
			for _, d in snapshot.walls.doors do
				if d.run == a[2] and d.at == a[3] then
					found = true
				end
			end
			-- removing a run takes its doorways with it, so a later removal of that run excuses it
			for j = i + 1, #steps do
				if steps[j].kind == "wallRemove" and steps[j].args[2] == a[2] then
					found = true
				end
			end
			if not found then
				bad(kind, "no doorway in " .. tostring(a[2]))
			end
		elseif kind == "remove" then
			if placementOf(snapshot, a[1]) ~= nil then
				bad(kind, tostring(a[1]) .. " still placed")
			end
		elseif kind == "undo" then
			local nextStep = steps[i + 1]
			if nextStep == nil or nextStep.kind ~= "redo" then
				bad(kind, "not followed by redo")
			end
		elseif kind == "redo" then
			local prev = steps[i - 1]
			if prev == nil or prev.kind ~= "undo" then
				bad(kind, "not after undo")
			end
		end
	end
	return problems
end

return RoundProbe
