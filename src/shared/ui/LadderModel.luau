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
	local kind: "item" | "wall" | "floor"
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
		ladderTarget = { kind = surface.kind, cond = surface.cond, reno = surface.reno } :: Ladder.Target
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
		if tier == "keep" and unchanged(reno) then
			continue
		end
		local reason, lockIcon = Ladder.check(ladderTarget, tier, (Ladder.options(kind, tier, itemId))[1])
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
			local options = Ladder.options(kind, tier, itemId)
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
			local target = { kind = s.kind, cond = s.cond, reno = s.reno } :: Ladder.Target
			return (Ladder.check(target, tier, (Ladder.options(s.kind, tier))[1])) == "ok"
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

return LadderModel
