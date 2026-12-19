--!strict
-- Pure model of the tool belt (phase 2 task 16): one button per ladder tier for a target, with
-- cost, lock and which tiers would fix what. The React belt only renders this.

local Types = require("../Types")
local Budget = require("../reno/Budget")
local Catalog = require("../furniture/Catalog")
local Ladder = require("../reno/Ladder")
local Recipe = require("../furniture/Recipe")

type Tier = Types.Tier
type Reno = Types.Reno
type Condition = Types.Condition

export type Button = {
	tier: Tier,
	-- delta against the current state; nil when it depends on a later choice (item replace)
	cost: number?,
	locked: boolean,
	lockIcon: Condition?,
	-- tier fixes every unfixed piece it is meant to (see LadderModel.build)
	works: boolean,
	-- part indices the tier would make good (empty when locked)
	fixes: { number },
}
export type Model = { buttons: { Button }, move: boolean, rotate: boolean }

local LadderModel = {}

local function unchanged(reno: Reno?): boolean
	if reno == nil then
		return true
	end
	return not reno.cleaned and reno.paint == nil and reno.finish == nil and reno.front == nil and reno.replaced == nil
end

local function fixedParts(before: { Ladder.PartState }, after: { Ladder.PartState }): { number }
	local out: { number } = {}
	for i, b in before do
		local a = after[i]
		if b.cond ~= "good" and a ~= nil and a.cond == "good" then
			table.insert(out, b.part)
		end
	end
	return out
end

local function contains(list: { number }, n: number): boolean
	return table.find(list, n) ~= nil
end

-- Parts the belt tries to fix: required fixes of this target that are still undone, else every
-- piece that is not good.
local function neededParts(
	zone: Types.ZoneDef,
	snapshot: Budget.SnapshotLike,
	targetId: string,
	before: { Ladder.PartState }
): { number }
	local status: { [string]: boolean } = {}
	for _, s in Budget.fixStatus(zone, snapshot) do
		status[s.id] = s.done
	end
	local required: { number } = {}
	for _, fix in zone.fixes or {} do
		if Budget.baseId(fix.target) == Budget.baseId(targetId) and status[fix.id] == false then
			table.insert(required, fix.part or 1)
		end
	end
	if #required > 0 then
		return required
	end
	local out: { number } = {}
	for _, b in before do
		if b.cond ~= "good" then
			table.insert(out, b.part)
		end
	end
	return out
end

-- What a surface costs with `reno` on it, counting the other surfaces of the house: a floor strip
-- is free once every other floor piece of its room is replaced (the free rule of decision 4).
local function surfaceCostWith(zone: Types.ZoneDef, snapshot: Budget.SnapshotLike, s: Types.Surface, reno: Reno): number
	local copy = table.clone(s)
	copy.reno = reno
	local all: { Types.Surface } = {}
	for _, o in snapshot.surfaces do
		table.insert(all, if o.id == s.id then copy else o)
	end
	return Budget.surfaceCost(zone, copy, all)
end

-- The finish id a ceiling surface shows now (its zone start look counts), nil for other surfaces.
local function ceilingCurrent(zone: Types.ZoneDef, s: Types.Surface): string?
	if s.kind ~= "ceiling" then
		return nil
	end
	for _, st in zone.startSurfaces or {} do
		if st.id == s.id then
			return Ladder.ceilingFinish(s.reno, st.material, st.materialId)
		end
	end
	return Ladder.ceilingFinish(s.reno, nil, nil)
end

-- Build the belt for a target id (an item id such as "s3", or "wall_K_W" / "floor_dining").
-- Order: keep (only when changed), the tiers of Ladder.tiers, remove last for items. Cost is the
-- cheapest option's delta against the current state; keep is the (negative) refund. `works`
-- marks unlocked tiers whose fixes cover every needed part (decision 9).
function LadderModel.build(targetId: string, snapshot: Budget.SnapshotLike, zone: Types.ZoneDef): Model
	local empty: Model = { buttons = {}, move = false, rotate = false }
	local placement: Types.Placement? = nil
	local surface: Types.Surface? = nil
	for _, p in snapshot.placements do
		if p.id == targetId then
			placement = p
		end
	end
	if placement == nil then
		for _, s in snapshot.surfaces do
			if s.id == targetId then
				surface = s
			end
		end
	end
	local kind: "item" | "wall" | "floor" | "ceiling"
	local reno: Reno?
	local ladderTarget: Ladder.Target = {}
	local hasFronts = false
	local itemId: string? = nil
	local before: { Ladder.PartState }
	if placement ~= nil then
		kind = "item"
		reno = placement.reno
		ladderTarget = { itemId = placement.itemId, damage = placement.damage, reno = placement.reno } :: Ladder.Target
		itemId = placement.itemId
		local base = Catalog.byId[placement.itemId]
		if base == nil then
			return empty
		end
		hasFronts = Recipe.hasFronts(base) or Ladder.upholstered(base)
		before = Ladder.effective(placement.itemId, placement.damage, placement.reno)
	elseif surface ~= nil then
		kind = surface.kind
		reno = surface.reno
		ladderTarget = {
			kind = surface.kind,
			cond = surface.cond,
			reno = surface.reno,
			deck = if Ladder.isDeck(surface.id) then true else nil,
		} :: Ladder.Target
		local cond = Ladder.surfaceEffective(surface.cond, surface.reno)
		before = { { part = 1, cond = cond, paintedOver = false, flaw = surface.flaw } }
	else
		return empty
	end

	local function costOf(newReno: Reno?): number
		if placement ~= nil then
			return Budget.itemCost(placement.itemId, newReno)
		end
		local s = surface :: Types.Surface
		return surfaceCostWith(zone, snapshot, s, newReno or {})
	end
	local current = costOf(reno)
	local needed = neededParts(zone, snapshot, targetId, before)

	local function afterParts(newReno: Reno): { Ladder.PartState }
		if placement ~= nil then
			return Ladder.effective(placement.itemId, placement.damage, newReno)
		end
		local s = surface :: Types.Surface
		local cond, over = Ladder.surfaceEffective(s.cond, newReno)
		return { { part = 1, cond = cond, paintedOver = over, flaw = s.flaw } }
	end

	local buttons: { Button } = {}
	for _, tier in Ladder.tiers(kind, hasFronts) do
		-- No Keep button (Ari 2026-12-19): Undo resets a change and leaving a target alone needs no
		-- button. The server still accepts the "keep" tier.
		if tier == "keep" then
			continue
		end
		local isDeck = ladderTarget.deck == true
		local reason, lockIcon = Ladder.check(ladderTarget, tier, (Ladder.options(kind, tier, itemId, nil, isDeck))[1])
		local locked = reason == "locked"
		local cost: number? = nil
		local fixes: { number } = {}
		local touchesPlacements = placement ~= nil and (tier == "remove" or tier == "replace")
		if tier == "keep" then
			cost = -current
		elseif tier == "remove" then
			local p = placement :: Types.Placement
			local price = Budget.itemPrice(p.itemId)
			if p.start == true then
				cost = Budget.demolition(p.itemId) - current
			else
				cost = -(price + current)
			end
		elseif touchesPlacements then
			cost = nil
		else
			local options = Ladder.options(
				kind,
				tier,
				itemId,
				if tier == "refinish" and surface ~= nil then ceilingCurrent(zone, surface) else nil,
				isDeck
			)
			local candidates: { any } = if #options > 0 then options else { false }
			for _, raw in candidates do
				local option: string? = if raw == false then nil else raw
				local c = costOf(Ladder.apply(reno, tier, option)) - current
				if cost == nil or c < cost then
					cost = c
				end
			end
			if not locked then
				fixes = fixedParts(
					before,
					afterParts(Ladder.apply(reno, tier, if candidates[1] == false then nil else candidates[1]))
				)
			end
		end
		local works = false
		if not locked and tier ~= "keep" and not touchesPlacements and #needed > 0 then
			works = true
			for _, part in needed do
				if not contains(fixes, part) then
					works = false
				end
			end
		end
		table.insert(buttons, {
			tier = tier,
			cost = cost,
			locked = locked,
			lockIcon = if locked then lockIcon else nil,
			works = works,
			fixes = fixes,
		})
	end
	return { buttons = buttons, move = placement ~= nil, rotate = placement ~= nil }
end

local TOOL_NAMES: { [string]: string } = {
	move = "Move",
	rotate = "Rotate",
	keep = "Keep",
	clean = "Clean",
	repaint = "Repaint",
	refinish = "Refinish",
	reface = "Reface",
	replace = "Replace",
	remove = "Remove",
	catalog = "Catalog",
	wall = "Wall",
	cutDoor = "Cut door",
	closeDoor = "Close door",
}

-- Name shown in the tag over a belt button; nil for an unknown tool.
function LadderModel.toolName(tool: string): string?
	return TOOL_NAMES[tool]
end

-- True when `tier` can be armed on this target: it is offered, unlocked and would change
-- something. Item remove and replace are never sticky (they leave the target or open the catalog).
function LadderModel.fits(targetId: string, snapshot: Budget.SnapshotLike, tier: Tier): boolean
	if tier == "remove" then
		return false
	end
	for _, p in snapshot.placements do
		if p.id == targetId then
			if tier == "replace" or (tier == "keep" and unchanged(p.reno)) then
				return false
			end
			local target = { itemId = p.itemId, damage = p.damage, reno = p.reno } :: Ladder.Target
			return (Ladder.check(target, tier, (Ladder.options("item", tier, p.itemId))[1])) == "ok"
		end
	end
	for _, s in snapshot.surfaces do
		if s.id == targetId then
			if tier == "keep" and unchanged(s.reno) then
				return false
			end
			local deck = Ladder.isDeck(s.id)
			local target =
				{ kind = s.kind, cond = s.cond, reno = s.reno, deck = if deck then true else nil } :: Ladder.Target
			return (Ladder.check(target, tier, (Ladder.options(s.kind, tier, nil, nil, deck))[1])) == "ok"
		end
	end
	return false
end

-- Ids of every target `tier` fits, items first then surfaces.
function LadderModel.fitting(snapshot: Budget.SnapshotLike, tier: Tier): { string }
	local out: { string } = {}
	for _, p in snapshot.placements do
		if LadderModel.fits(p.id, snapshot, tier) then
			table.insert(out, p.id)
		end
	end
	for _, s in snapshot.surfaces do
		if LadderModel.fits(s.id, snapshot, tier) then
			table.insert(out, s.id)
		end
	end
	return out
end

-- Cost delta of one option of a tier against the current state of the target (the number the
-- picker shows and the budget bar lands on). Nil when the target or option is unknown.
function LadderModel.optionCost(
	targetId: string,
	snapshot: Budget.SnapshotLike,
	zone: Types.ZoneDef,
	tier: Tier,
	option: string?
): number?
	for _, p in snapshot.placements do
		if p.id == targetId then
			return Budget.itemCost(p.itemId, Ladder.apply(p.reno, tier, option)) - Budget.itemCost(p.itemId, p.reno)
		end
	end
	for _, s in snapshot.surfaces do
		if s.id == targetId then
			return surfaceCostWith(zone, snapshot, s, Ladder.apply(s.reno, tier, option))
				- Budget.surfaceCost(zone, s, snapshot.surfaces)
		end
	end
	return nil
end

-- What a tap on a tier button does when `tier` is the armed one: "disarm" puts it down (a live
-- preview, or a tier that is now locked), "proceed" treats it as a fresh pick. After a confirm the
-- tier stays armed with no preview up, and a tap on it must preview again (task 16e), not disarm.
function LadderModel.armedTierTap(armed: Tier?, tier: Tier, mode: string, locked: boolean): "disarm" | "proceed"
	if armed == tier and (mode == "previewing" or locked) then
		return "disarm"
	end
	return "proceed"
end

-- Several targets at once (multi-select) ----------------------------------------------------------

-- The surface of an id, nil for items and unknown ids.
local function surfaceById(snapshot: Budget.SnapshotLike, id: string): Types.Surface?
	for _, s in snapshot.surfaces do
		if s.id == id then
			return s
		end
	end
	return nil
end

-- The kind shared by every target ("wall", "floor" or "ceiling"), nil when the list is empty, holds an item or
-- an unknown id, or mixes kinds. Multi-select is for surfaces of one kind only; the deck floor and indoor
-- floors do not mix either (their ladders differ, the server refuses the mix).
function LadderModel.commonKind(targets: { string }, snapshot: Budget.SnapshotLike): ("wall" | "floor" | "ceiling")?
	local kind: ("wall" | "floor" | "ceiling")? = nil
	local deck: boolean? = nil
	for _, id in targets do
		local s = surfaceById(snapshot, id)
		if s == nil or (kind ~= nil and kind ~= s.kind) then
			return nil
		end
		local isDeck = s.kind == "floor" and Ladder.isDeck(s.id)
		if deck ~= nil and deck ~= isDeck then
			return nil
		end
		deck = isDeck
		kind = s.kind :: "wall" | "floor" | "ceiling"
	end
	return kind
end

-- True when every target is the deck floor (commonKind already refuses a mix of deck and indoor floors).
function LadderModel.isDeckTargets(targets: { string }, snapshot: Budget.SnapshotLike): boolean
	if #targets == 0 then
		return false
	end
	for _, id in targets do
		local s = surfaceById(snapshot, id)
		if s == nil or s.kind ~= "floor" or not Ladder.isDeck(s.id) then
			return false
		end
	end
	return true
end

-- The ceiling finish every target shows now, or nil when they differ or any is not a ceiling. The
-- picker leaves it out (a refinish to it would charge for no change). startOf gives a surface's
-- start look.
function LadderModel.currentCeilingFinish(
	targets: { string },
	snapshot: Budget.SnapshotLike,
	startOf: (string) -> Types.StartSurface?
): string?
	local common: string? = nil
	for _, id in targets do
		local s = surfaceById(snapshot, id)
		if s == nil or s.kind ~= "ceiling" then
			return nil
		end
		local st = startOf(id)
		local f = Ladder.ceilingFinish(s.reno, if st then st.material else nil, if st then st.materialId else nil)
		if common == nil then
			common = f
		elseif common ~= f then
			return nil
		end
	end
	return common
end

-- The sum of the options' deltas over all targets, counted together: the floor free rule sees every
-- target changed at once. For one target it equals optionCost. Nil when a target is unknown.
function LadderModel.optionCostMany(
	targets: { string },
	snapshot: Budget.SnapshotLike,
	zone: Types.ZoneDef,
	tier: Tier,
	option: string?
): number?
	if #targets == 1 then
		return LadderModel.optionCost(targets[1], snapshot, zone, tier, option)
	end
	local changed: { [string]: Types.Surface } = {}
	for _, id in targets do
		local s = surfaceById(snapshot, id)
		if s == nil then
			return nil
		end
		-- a ceiling already at the option is skipped, as the server's batch does: no charge
		if not (tier == "refinish" and option ~= nil and ceilingCurrent(zone, s) == option) then
			local copy = table.clone(s)
			copy.reno = Ladder.apply(s.reno, tier, option)
			changed[id] = copy
		end
	end
	local after: { Types.Surface } = {}
	for _, o in snapshot.surfaces do
		table.insert(after, changed[o.id] or o)
	end
	local total = 0
	for id, copy in changed do
		total += Budget.surfaceCost(zone, copy, after) - Budget.surfaceCost(
			zone,
			surfaceById(snapshot, id) :: Types.Surface,
			snapshot.surfaces
		)
	end
	return total
end

-- True when `tier` fits every target.
function LadderModel.fitsAll(targets: { string }, snapshot: Budget.SnapshotLike, tier: Tier): boolean
	if #targets == 0 then
		return false
	end
	for _, id in targets do
		if not LadderModel.fits(id, snapshot, tier) then
			return false
		end
	end
	return true
end

-- The belt for several surfaces of one kind: the tiers every target offers, locked when any target
-- is locked for it, works only when it works for all, cost the sum over all (cheapest option).
-- Empty when the targets are not surfaces of one kind. One target gives exactly build().
function LadderModel.buildMany(targets: { string }, snapshot: Budget.SnapshotLike, zone: Types.ZoneDef): Model
	local empty: Model = { buttons = {}, move = false, rotate = false }
	if #targets == 0 then
		return empty
	end
	if #targets == 1 then
		return LadderModel.build(targets[1], snapshot, zone)
	end
	local kind = LadderModel.commonKind(targets, snapshot)
	if kind == nil then
		return empty
	end
	local models: { Model } = {}
	for _, id in targets do
		table.insert(models, LadderModel.build(id, snapshot, zone))
	end
	local buttons: { Button } = {}
	for _, first in models[1].buttons do
		local all: { Button } = {}
		for _, m in models do
			for _, b in m.buttons do
				if b.tier == first.tier then
					table.insert(all, b)
				end
			end
		end
		if #all ~= #models then
			continue -- a tier some target does not list (keep on an untouched surface)
		end
		local locked, lockIcon, works = false, nil :: Condition?, true
		for _, b in all do
			if b.locked and not locked then
				locked, lockIcon = true, b.lockIcon
			end
			works = works and b.works
		end
		local cost: number? = nil
		local options = Ladder.options(kind, first.tier, nil, nil, LadderModel.isDeckTargets(targets, snapshot))
		local candidates: { any } = if #options > 0 then options else { false }
		for _, raw in candidates do
			local c = LadderModel.optionCostMany(targets, snapshot, zone, first.tier, if raw == false then nil else raw)
			if c ~= nil and (cost == nil or c < cost) then
				cost = c
			end
		end
		table.insert(buttons, {
			tier = first.tier,
			cost = cost,
			locked = locked,
			lockIcon = lockIcon,
			works = works and not locked,
			fixes = {} :: { number },
		})
	end
	return { buttons = buttons, move = false, rotate = false }
end

return LadderModel
