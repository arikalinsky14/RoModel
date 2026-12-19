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
local Units = require("../Units")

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
	-- phase 5 decision 10: wall edits (placeholders, tuned at Gate B)
	demolishPerMetre = 120,
	beam = 1800,
	newWallPerMetre = 220,
	doorwayCut = 450,
	doorwayClose = 380,
	stripPerMetre = 40,
	-- refinishing the hardwood found under a floor costs this share of the oak price of the area
	foundShare = 1 / 3,
})

local Budget = {}
Budget.Tuning = Tuning
Budget.PREVIEW_STARS = 4.0

-- The surprise id of hidden hardwood and the replace option id the server stores for it.
Budget.HARDWOOD = "hardwood"
Budget.FOUND_OAK = "found_oak"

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
	-- a house scope view knows the area of every start surface (face pieces, floor pieces)
	local known = if zone.surfaceInfo then zone.surfaceInfo[surface.id] else nil
	if known ~= nil then
		return known.area
	end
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

-- Area times rate: walls use length x wall height at wallRate, floors the room area at floorRate,
-- ceilings the piece area at wallRate (used for clean only; other tiers have per m2 ceiling rates).
function Budget.surfaceBasis(zone: ZoneDef, surface: Surface): number
	local rate = if surface.kind == "floor" then Tuning.floorRate else Tuning.wallRate -- a ceiling cleans like a wall
	return surfaceArea(zone, surface) * rate
end

local STRIP_PREFIX = "floor_strip_"

local function isStrip(id: string): boolean
	return string.sub(id, 1, #STRIP_PREFIX) == STRIP_PREFIX
end

-- A strip patch (the floor left by a removed wall) is patched at a flat rate per metre of strip,
-- whatever the fix, and costs nothing when every other floor piece of its room is replaced.
local function stripCost(zone: ZoneDef, surface: Surface, all: { Surface }?): number
	local reno = surface.reno
	if reno == nil or not (reno.cleaned or reno.finish ~= nil or reno.replaced ~= nil or reno.paint ~= nil) then
		return 0
	end
	local info = if zone.surfaceInfo then zone.surfaceInfo[surface.id] else nil
	if info == nil then
		return 0
	end
	if all ~= nil then
		local others, replaced = 0, 0
		for _, o in all do
			local oi = if zone.surfaceInfo then zone.surfaceInfo[o.id] else nil
			if o.kind == "floor" and not isStrip(o.id) and oi ~= nil and oi.room == info.room then
				others += 1
				if o.reno ~= nil and o.reno.replaced ~= nil then
					replaced += 1
				end
			end
		end
		if others > 0 and replaced == others then
			return 0
		end
	end
	return pct(info.area / Units.GRID * Tuning.stripPerMetre, 100)
end

function Budget.surfaceCost(zone: ZoneDef, surface: Surface, all: { Surface }?): number
	local reno = surface.reno
	if reno == nil then
		return 0
	end
	if surface.kind == "floor" and isStrip(surface.id) then
		return stripCost(zone, surface, all)
	end
	local basis = Budget.surfaceBasis(zone, surface)
	local total = 0
	if reno.replaced ~= nil then
		local replace = Palette.surfaceReplace
		local list = if surface.kind == "wall"
			then replace.wall
			elseif surface.kind == "ceiling" then replace.ceiling
			else replace.floor
		-- hardwood found under the floor charges the option the player picked (reno.pick)
		local option = list.byId[(reno.pick and reno.replaced == Budget.FOUND_OAK and reno.pick) or reno.replaced]
		if option == nil and surface.kind == "floor" and Ladder.isDeck(surface.id) then
			option = replace.deck.byId[reno.replaced] -- the deck's boards (phase 7)
		end
		if option ~= nil then
			total += pct(surfaceArea(zone, surface) * option.rate, 100)
		end
	end
	if reno.cleaned then
		total += pct(basis, Tuning.cleanPct)
	end
	if surface.kind == "ceiling" then
		-- ceilings are priced per m2 (phase 6 decision 2): repaint at one rate, refinish at the
		-- texture's rate
		local area = surfaceArea(zone, surface)
		if reno.paint ~= nil then
			total += pct(area * Palette.ceilingRepaintRate, 100)
		end
		local finish = if reno.finish ~= nil then Palette.ceilingFinishes.byId[reno.finish] else nil
		if finish ~= nil and finish.rate ~= nil then
			total += pct(area * finish.rate, 100)
		end
		return total
	end
	if reno.paint ~= nil and surface.kind == "wall" then
		total += pct(basis, Tuning.repaintPct)
	end
	if reno.finish ~= nil then
		total += pct(basis, Tuning.refinishPct)
	end
	return total
end

-- The id of a surface patch or face without its room suffix: text before `@`.
function Budget.baseId(id: string): string
	local at = string.find(id, "@", 1, true)
	return if at then string.sub(id, 1, at - 1) else id
end
local baseId = Budget.baseId

-- The start run a face piece id (`wall_<run>_<a|b>[@room]`) belongs to, nil for other ids.
local function runOfFace(id: string): string?
	local base = baseId(id)
	if string.sub(base, 1, 5) ~= "wall_" or string.sub(base, -2, -2) ~= "_" then
		return nil
	end
	return string.sub(base, 6, -3)
end

-- A surprise shows once any piece of its target is replaced. A good one (negative cost) is a refund
-- sized for the whole target, so with `zone` it is scaled by the replaced pieces' share of the
-- target's area: a wall edit that splits the target cannot earn the full refund by replacing a
-- sliver. A refund rounds down to whole dollars; costs are never scaled.
function Budget.revealed(snapshotLike: SnapshotLike, surprises: { Surprise }, zone: ZoneDef?): { Revealed }
	local out: { Revealed } = {}
	for _, s in surprises do
		local base = baseId(s.target)
		if s.id == Budget.HARDWOOD then
			-- hidden hardwood shows only on pieces the player replaced with a wood option (the server
			-- stored them as found_oak, with the picked option in reno.pick). Those were charged the picked
			-- option's price, so the reveal refunds all but a third of the oak price. The drawn cost is not used.
			local refund = 0
			local found = false
			for _, surface in snapshotLike.surfaces do
				if baseId(surface.id) == base and surface.reno ~= nil and surface.reno.replaced == Budget.FOUND_OAK then
					found = true
					local option = Palette.surfaceReplace.floor.byId[Budget.FOUND_OAK]
					local area = if zone then surfaceArea(zone, surface) else 1
					-- the player was charged the picked option (the oak price without a pick), so the
					-- refund leaves exactly a third of the oak price for the area
					local pickedOption = if surface.reno.pick
						then Palette.surfaceReplace.floor.byId[surface.reno.pick]
						else nil
					local paid = if pickedOption then pickedOption.rate else option.rate
					refund += math.max(0, math.floor(area * (paid - option.rate * Tuning.foundShare)))
				end
			end
			if found then
				table.insert(out, { id = s.id, target = s.target, cost = -refund })
			end
			continue
		end
		local total, replaced, found = 0, 0, false
		for _, surface in snapshotLike.surfaces do
			if baseId(surface.id) == base then
				local area = if zone then surfaceArea(zone, surface) else 1
				total += area
				if surface.reno ~= nil and surface.reno.replaced ~= nil then
					replaced += area
					found = true
				end
			end
		end
		if found then
			local cost = s.cost
			if zone ~= nil and cost < 0 and total > 0 and replaced < total then
				cost = -math.floor(-cost * replaced / total)
			end
			table.insert(out, { id = s.id, target = s.target, cost = cost })
		end
	end
	return out
end

-- Cost of the player's wall edits, from the edits themselves (so undo refunds exactly and order
-- never matters). `runs` are the house's start runs (length and load bearing flag of a removed run).
-- Removing a run you added this round just drops it from `added`, so it costs nothing.
function Budget.wallCost(runs: { Types.RunDef }, edits: Types.WallEdits): number
	local total = 0
	local function metres(r: Types.RunDef): number
		return (math.abs(r.b.x - r.a.x) + math.abs(r.b.z - r.a.z) + 1) * Units.GRID
	end
	for _, r in runs do
		if edits.removed[r.id] then
			total += pct(metres(r) * Tuning.demolishPerMetre, 100)
			if r.loadBearing == true then
				total += Tuning.beam
			end
		end
	end
	for _, r in edits.added do
		total += pct(metres(r) * Tuning.newWallPerMetre, 100)
	end
	total += #edits.doors * Tuning.doorwayCut
	for _, closed in edits.closed do
		if closed then
			total += Tuning.doorwayClose
		end
	end
	return total
end

function Budget.spent(zone: ZoneDef, snapshotLike: SnapshotLike, surprises: { Surprise }, wallCost: number?): number
	local total = wallCost or 0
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
		total += Budget.surfaceCost(zone, surface, snapshotLike.surfaces)
	end
	for _, r in Budget.revealed(snapshotLike, surprises, zone) do
		total += r.cost
	end
	return total
end

-- `removed` is the set of start run ids the player took down (WallEdits.removed): a wall surface
-- fix whose pieces are gone counts as done only when its run is in it.
function Budget.fixStatus(zone: ZoneDef, snapshotLike: SnapshotLike, removed: { [string]: boolean }?): { FixStatus }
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
			-- a wall edit can split, merge or rename the pieces of the target (`@room` suffix): every
			-- piece of the same base must be good. A target counts as gone only when the player took
			-- its run down.
			local found, allGood = false, true
			local base = baseId(fix.target)
			for _, surface in snapshotLike.surfaces do
				if baseId(surface.id) == base then
					found = true
					if Ladder.surfaceEffective(surface.cond, surface.reno) ~= "good" then
						allGood = false
					end
				end
			end
			if found then
				done = allGood
			else
				local run = runOfFace(fix.target)
				done = run ~= nil and removed ~= nil and removed[run] == true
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
