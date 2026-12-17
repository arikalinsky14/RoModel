--!strict
-- Pure spend math (phase 2 decisions 11 to 15). Spend is a diff between the current house and
-- the starting house, so the order and number of actions never matter. Each cost is
-- math.floor(basis * percent / 100 + 0.5) in whole dollars, rounded per tier (one tier cost
-- per Reno field), then summed.

local Types = require("../Types")
local Catalog = require("../furniture/Catalog")
local Pieces = require("../furniture/Pieces")
local Recipe = require("../furniture/Recipe")
local Ladder = require("./Ladder")
local Palette = require("./Palette")
local Scoring = require("../Scoring")

type ZoneDef = Types.ZoneDef
type Surface = Types.Surface
type Placement = Types.Placement
type Reno = Types.Reno
type FixStatus = Types.FixStatus
type Revealed = Types.Revealed

export type SnapshotLike = { placements: { Placement }, surfaces: { Surface } }
export type Surprise = { id: string, target: string, cost: number }

local Tuning = table.freeze({
	cleanPct = 5,
	repaintPct = 10,
	refinishPct = 25,
	removePct = 5,
	wallRate = 30,
	floorRate = 45,
	bandBounds = table.freeze({ 250, 1000, 3000 }),
})

local Budget = {}
Budget.Tuning = Tuning
Budget.PREVIEW_STARS = 4.0

local function pct(basis: number, percent: number): number
	return math.floor(basis * percent / 100 + 0.5)
end

local function pieceSum(item: Types.CatalogItem, tier: Types.Tier?): number
	local sum = 0
	for _, part in item.parts do
		local def = Pieces.byId[part.piece]
		if def ~= nil and (tier == nil or Ladder.covers(tier, Ladder.coverKind(def))) then
			sum += def.price
		end
	end
	return sum
end

-- Catalog price of an item: the sum of its pieces.
function Budget.itemPrice(itemId: string): number
	local item = Catalog.byId[itemId]
	if item == nil then
		return 0
	end
	return pieceSum(item, nil)
end

-- Cost of every tier set in the Reno, on the item's current pieces (after any reface).
function Budget.itemCost(itemId: string, reno: Reno?): number
	local base = Catalog.byId[itemId]
	if base == nil or reno == nil then
		return 0
	end
	local item = base
	local total = 0
	if reno.front ~= nil then
		local fronted = Recipe.applyFront(base, reno.front)
		if fronted ~= nil then
			item = fronted
			total += pieceSum(item, "reface")
		elseif Ladder.upholstered(base) and tonumber(reno.front) ~= nil then
			-- reupholster: the cushions and arms are new fabric
			total += pieceSum(item, "reface")
		end
	end
	if reno.cleaned then
		total += pct(pieceSum(item, "clean"), Tuning.cleanPct)
	end
	if reno.paint ~= nil then
		total += pct(pieceSum(item, "repaint"), Tuning.repaintPct)
	end
	if reno.finish ~= nil then
		total += pct(pieceSum(item, "refinish"), Tuning.refinishPct)
	end
	return total
end

function Budget.demolition(itemId: string): number
	return pct(Budget.itemPrice(itemId), Tuning.removePct)
end

local function surfaceArea(zone: ZoneDef, surface: Surface): number
	if surface.kind == "wall" then
		for _, w in zone.walls do
			if w.id == surface.ref then
				local len = math.sqrt((w.b.x - w.a.x) ^ 2 + (w.b.z - w.a.z) ^ 2)
				return len * zone.wallHeight
			end
		end
		return 0
	end
	for _, r in zone.rooms do
		if r.id == surface.ref then
			return r.size.x * r.size.z
		end
	end
	return 0
end

-- Area times rate: walls use length x wall height at wallRate, floors the room area at floorRate.
function Budget.surfaceBasis(zone: ZoneDef, surface: Surface): number
	return surfaceArea(zone, surface) * (if surface.kind == "wall" then Tuning.wallRate else Tuning.floorRate)
end

function Budget.surfaceCost(zone: ZoneDef, surface: Surface): number
	local reno = surface.reno
	if reno == nil then
		return 0
	end
	local basis = Budget.surfaceBasis(zone, surface)
	local total = 0
	if reno.replaced ~= nil then
		local list = if surface.kind == "wall" then Palette.surfaceReplace.wall else Palette.surfaceReplace.floor
		local option = list.byId[reno.replaced]
		if option ~= nil then
			total += pct(surfaceArea(zone, surface) * option.rate, 100)
		end
	end
	if reno.cleaned then
		total += pct(basis, Tuning.cleanPct)
	end
	if reno.paint ~= nil and surface.kind == "wall" then
		total += pct(basis, Tuning.repaintPct)
	end
	if reno.finish ~= nil then
		total += pct(basis, Tuning.refinishPct)
	end
	return total
end

function Budget.revealed(snapshotLike: SnapshotLike, surprises: { Surprise }): { Revealed }
	local out: { Revealed } = {}
	for _, s in surprises do
		for _, surface in snapshotLike.surfaces do
			if surface.id == s.target and surface.reno ~= nil and surface.reno.replaced ~= nil then
				table.insert(out, { id = s.id, target = s.target, cost = s.cost })
				break
			end
		end
	end
	return out
end

function Budget.spent(zone: ZoneDef, snapshotLike: SnapshotLike, surprises: { Surprise }): number
	local total = 0
	local present: { [string]: boolean } = {}
	local replacedIds: { [string]: boolean } = {}
	for _, p in snapshotLike.placements do
		present[p.id] = true
		if p.replaces ~= nil then
			replacedIds[p.replaces] = true
		end
		if p.start ~= true then
			total += Budget.itemPrice(p.itemId)
		end
		total += Budget.itemCost(p.itemId, p.reno)
	end
	for _, s in zone.startItems or {} do
		if not present[s.id] and not replacedIds[s.id] then
			total += Budget.demolition(s.itemId)
		end
	end
	for _, surface in snapshotLike.surfaces do
		total += Budget.surfaceCost(zone, surface)
	end
	for _, r in Budget.revealed(snapshotLike, surprises) do
		total += r.cost
	end
	return total
end

function Budget.fixStatus(zone: ZoneDef, snapshotLike: SnapshotLike): { FixStatus }
	local out: { FixStatus } = {}
	for _, fix in zone.fixes or {} do
		local done = false
		if fix.part ~= nil then
			local found: Placement? = nil
			local replaced = false
			for _, p in snapshotLike.placements do
				if p.id == fix.target then
					found = p
				end
				if p.replaces == fix.target then
					replaced = true
				end
			end
			if replaced or found == nil then
				done = true
			else
				local parts = Ladder.effective(found.itemId, found.damage, found.reno)
				local state = parts[fix.part]
				done = state ~= nil and state.cond == "good"
			end
		else
			for _, surface in snapshotLike.surfaces do
				if surface.id == fix.target then
					done = Ladder.surfaceEffective(surface.cond, surface.reno) == "good"
				end
			end
		end
		table.insert(out, { id = fix.id, done = done })
	end
	return out
end

-- Unfixed fix ids in the zone's fixes order. Only fixes listed as not done count.
local function unfixedIds(zone: ZoneDef, fixes: { FixStatus }): { string }
	local notDone: { [string]: boolean } = {}
	for _, f in fixes do
		if not f.done then
			notDone[f.id] = true
		end
	end
	local ids: { string } = {}
	for _, def in zone.fixes or {} do
		if notDone[def.id] then
			table.insert(ids, def.id)
		end
	end
	return ids
end

function Budget.draftReceipt(zone: ZoneDef, spent: number, budget: number, fixes: { FixStatus }): Scoring.Receipt
	return Scoring.buildReceipt(Budget.PREVIEW_STARS, spent, budget, unfixedIds(zone, fixes))
end

-- Receipt final minus design points: what the house would lose at results at 4 stars.
function Budget.previewPoints(zone: ZoneDef, spent: number, budget: number, fixes: { FixStatus }): number
	local receipt = Budget.draftReceipt(zone, spent, budget, fixes)
	return receipt.final - receipt.lines[1].points
end

-- 1 to 4: under $250, under $1,000, under $3,000, otherwise.
function Budget.band(cost: number): number
	for i, bound in Tuning.bandBounds do
		if cost < bound then
			return i
		end
	end
	return 4
end

return Budget
