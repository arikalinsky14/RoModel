--!strict
-- Pure renovation ladder rules (phase 2 decisions 7 to 10): which tiers a target offers, which
-- pieces each tier covers, the effective condition of each piece, locks, and Reno updates.
-- Remove and item replace change placements, so apply does not handle them.

local Types = require("../Types")
local Pieces = require("../furniture/Pieces")
local Catalog = require("../furniture/Catalog")
local Recipe = require("../furniture/Recipe")
local Palette = require("./Palette")
local Shell = require("../house/House1994Shell")

type Condition = Types.Condition
type Tier = Types.Tier
type Reno = Types.Reno
type Flaw = Types.Flaw
type PieceDamage = Types.PieceDamage
type Reason = Types.Reason

-- "porcelain" is the slot of toilets and tubs: it is a cover kind of its own, not a piece kind
export type CoverKind = Types.PieceKind | "surface" | "porcelain"
export type PartState = { part: number, cond: Condition, paintedOver: boolean, flaw: Flaw? }
-- An item target sets itemId (and damage); a surface target sets kind ("wall" | "floor" | "ceiling") and cond.
export type Target = {
	itemId: string?,
	damage: { PieceDamage }?,
	kind: string?,
	cond: Condition?,
	reno: Reno?,
	-- ceilings: the finish id the surface shows now (Ladder.ceilingFinish); a refinish to it is
	-- refused as no change
	current: string?,
	-- floors: the deck (phase 7), which takes the deck finishes and boards only
	deck: boolean?,
}

local RANK: { [string]: number } = { broken = 1, damaged = 2, worn = 3, good = 4 }

local TIERS: { [any]: boolean } = {
	keep = true,
	clean = true,
	repaint = true,
	refinish = true,
	reface = true,
	replace = true,
	remove = true,
}

local COVERS: { [string]: { [string]: boolean } } = {
	clean = {
		frame = true,
		door = true,
		handle = true,
		top = true,
		surface = true,
		porcelain = true,
		cushion = true,
		arm = true,
		leg = true,
	},
	repaint = { frame = true, door = true, surface = true },
	refinish = { frame = true, door = true, top = true, surface = true, leg = true },
	-- reface on doors is a new front; on cushions and arms it is reupholstering (another swatch)
	reface = { door = true, handle = true, cushion = true, arm = true },
	replace = {
		frame = true,
		door = true,
		handle = true,
		top = true,
		surface = true,
		porcelain = true,
		cushion = true,
		arm = true,
		leg = true,
	},
}

local Ladder = {}

local function better(a: Condition, b: Condition): Condition
	return if RANK[a] >= RANK[b] then a else b
end

-- The cover kind of a piece: porcelain by slot (never repainted or refinished), else its kind.
function Ladder.coverKind(def: Types.PieceDef): CoverKind
	if def.slot == "porcelain" then
		return "porcelain"
	end
	return def.kind
end

-- True when reface is offered on the item: new fronts for doors, or reupholstering for items with
-- cushion or arm pieces (the option is then a 1-based swatch index of the item, as a string).
function Ladder.upholstered(item: Types.CatalogItem): boolean
	for _, part in item.parts do
		local def = Pieces.byId[part.piece]
		if def ~= nil and (def.kind == "cushion" or def.kind == "arm") then
			return true
		end
	end
	return false
end

function Ladder.covers(tier: Tier, pieceKind: CoverKind): boolean
	local row = COVERS[tier]
	return row ~= nil and row[pieceKind] == true
end

function Ladder.tiers(kind: "item" | "wall" | "floor" | "ceiling", hasFronts: boolean): { Tier }
	if kind == "item" then
		local out: { Tier } = {}
		for _, tier in { "keep", "clean", "repaint", "refinish" } :: { Tier } do
			table.insert(out, tier)
		end
		if hasFronts then
			table.insert(out, "reface" :: Tier)
		end
		table.insert(out, "replace" :: Tier)
		table.insert(out, "remove" :: Tier)
		return out
	elseif kind == "wall" or kind == "ceiling" then
		return { "keep", "clean", "repaint", "refinish", "replace" }
	end
	return { "keep", "clean", "refinish", "replace" }
end

-- Condition and painted-over flag of one piece. Each applied, covering field of the Reno is
-- evaluated alone against the start condition and the best result wins.
function Ladder.pieceEffective(pieceKind: CoverKind, start: Condition, reno: Reno?): (Condition, boolean)
	local r: Reno = reno or {}
	local best: Condition = start
	local paintedOver = false

	if r.cleaned and Ladder.covers("clean", pieceKind) and (start == "worn") then
		best = better(best, "good")
	end
	if r.paint ~= nil and Ladder.covers("repaint", pieceKind) then
		if start == "worn" then
			best = better(best, "good")
		elseif start == "damaged" then
			paintedOver = true
		end
	end
	if r.finish ~= nil and Ladder.covers("refinish", pieceKind) and (start == "worn" or start == "damaged") then
		best = better(best, "good")
	end
	if r.front ~= nil and Ladder.covers("reface", pieceKind) then
		best = "good"
	end
	if r.replaced ~= nil and pieceKind == "surface" then
		best = "good"
	end
	return best, paintedOver and best == "damaged"
end

function Ladder.surfaceEffective(cond: Condition, reno: Reno?): (Condition, boolean)
	return Ladder.pieceEffective("surface", cond, reno)
end

type Row = { kind: CoverKind, state: PartState }

local function itemRows(itemId: string, damage: { PieceDamage }?, reno: Reno?): { Row }?
	local base = Catalog.byId[itemId]
	if base == nil then
		return nil
	end
	local r: Reno = reno or {}
	local item = base
	if r.front ~= nil then
		local fronted = Recipe.applyFront(base, r.front)
		if fronted ~= nil then
			item = fronted
		end
	end
	local byPart: { [number]: PieceDamage } = {}
	for _, d in damage or {} do
		byPart[d.part] = d
	end
	local rows: { Row } = {}
	for i, part in item.parts do
		local def = Pieces.byId[part.piece]
		local kind: CoverKind = if def ~= nil then Ladder.coverKind(def) else "frame"
		local refaced = r.front ~= nil and Ladder.covers("reface", kind)
		local d = if refaced then nil else byPart[i]
		local start: Condition = if d ~= nil then d.cond else "good"
		local cond, over = Ladder.pieceEffective(kind, start, r)
		local flaw: Flaw? = nil
		if d ~= nil and cond ~= "good" then
			flaw = d.flaw
		end
		table.insert(rows, { kind = kind, state = { part = i, cond = cond, paintedOver = over, flaw = flaw } })
	end
	return rows
end

-- Every part of the item after the front is applied. A refaced door or handle is a new good
-- piece with no flaw.
function Ladder.effective(itemId: string, damage: { PieceDamage }?, reno: Reno?): { PartState }
	local out: { PartState } = {}
	for _, row in itemRows(itemId, damage, reno) or {} do
		table.insert(out, row.state)
	end
	return out
end

local function isString(v: any): boolean
	return type(v) == "string"
end

-- Reupholstering: an upholstered item that takes no fronts accepts a swatch index as the option.
local function swatchOption(target: Target, option: any): boolean
	if target.itemId == nil or not isString(option) then
		return false
	end
	local base = Catalog.byId[target.itemId :: string]
	if base == nil or Recipe.hasFronts(base) or not Ladder.upholstered(base) then
		return false
	end
	local n = tonumber(option)
	return n ~= nil and option == tostring(n) and n == math.floor(n) and n >= 1 and n <= #base.swatches
end

-- Is the option valid for this tier and target kind? Returns true when so.
local function optionOk(kind: string, tier: string, option: any, upholsteryOk: boolean, deck: boolean?): boolean
	-- item replace goes through the Replace remote, so it takes no Reno option here
	if tier == "keep" or tier == "clean" or tier == "remove" or (tier == "replace" and kind == "item") then
		return option == nil
	end
	if not isString(option) then
		return false
	end
	local id = option :: string
	if tier == "repaint" then
		return Palette.paints.byId[id] ~= nil
	elseif tier == "refinish" then
		if kind == "item" then
			return Palette.itemFinishes.byId[id] ~= nil
		elseif kind == "wall" then
			return Palette.wallFinishes.byId[id] ~= nil
		elseif kind == "ceiling" then
			return Palette.ceilingFinishes.byId[id] ~= nil
		end
		if deck == true then
			return Palette.deckFinishes.byId[id] ~= nil
		end
		return Palette.floorFinishes.byId[id] ~= nil
	elseif tier == "reface" then
		return Palette.fronts.byId[id] ~= nil or upholsteryOk
	elseif tier == "replace" then
		if kind == "wall" then
			return Palette.surfaceReplace.wall.byId[id] ~= nil
		elseif kind == "ceiling" then
			return Palette.surfaceReplace.ceiling.byId[id] ~= nil
		elseif kind == "floor" then
			if deck == true then
				return Palette.surfaceReplace.deck.byId[id] ~= nil
			end
			local opt = Palette.surfaceReplace.floor.byId[id]
			return opt ~= nil and opt.hidden ~= true
		end
	end
	return false
end

-- Reason a tier cannot be applied, plus the locking piece's effective condition (for the belt
-- glyph) when locked by a condition. tier and option come from a remote, so they are untrusted.
-- Item replace and remove only report whether they are offered; they change placements, so
-- HouseState.replace and HouseState.remove carry them out.
function Ladder.check(target: Target, tier: any, option: any): (Reason, Condition?)
	if type(target) ~= "table" or not isString(tier) or TIERS[tier] ~= true then
		return "bad_args", nil
	end
	local t = tier :: Tier
	local kind: string
	local rows: { Row }
	local reno: Reno = if type(target.reno) == "table" then target.reno else {}
	if target.itemId ~= nil then
		if not isString(target.itemId) then
			return "bad_args", nil
		end
		local built = itemRows(target.itemId :: string, target.damage, reno)
		if built == nil then
			return "bad_args", nil
		end
		kind = "item"
		rows = built
	else
		if target.kind ~= "wall" and target.kind ~= "floor" and target.kind ~= "ceiling" then
			return "bad_args", nil
		end
		local startCond = target.cond
		if startCond == nil or RANK[startCond] == nil then
			return "bad_args", nil
		end
		kind = target.kind
		local cond, over = Ladder.surfaceEffective(startCond, reno)
		rows = { { kind = "surface", state = { part = 1, cond = cond, paintedOver = over } } }
	end

	local hasFronts = false
	if kind == "item" then
		local base = Catalog.byId[target.itemId :: string]
		hasFronts = Recipe.hasFronts(base) or Ladder.upholstered(base)
	end
	local offered = false
	for _, o in Ladder.tiers(kind :: any, hasFronts) do
		if o == t then
			offered = true
		end
	end
	if not offered then
		return "locked", nil
	end
	if kind == "item" and (t == "repaint" or t == "refinish" or t == "reface") then
		-- a tier that covers no piece of the item would be a free look change
		local any = false
		for _, row in rows do
			if Ladder.covers(t, row.kind) then
				any = true
			end
		end
		if not any then
			return "locked", nil
		end
	end
	if not optionOk(kind, t, option, swatchOption(target, option), target.deck == true and kind == "floor") then
		return "bad_args", nil
	end
	if kind == "ceiling" and t == "refinish" and target.current ~= nil and option == target.current then
		return "locked", nil
	end
	if
		t == "reface"
		and Recipe.applyFront(Catalog.byId[target.itemId :: string], option) == nil
		and not swatchOption(target, option)
	then
		return "bad_args", nil
	end

	if t == "clean" then
		local worst: Condition = "good"
		for _, row in rows do
			if Ladder.covers("clean", row.kind) then
				if row.state.cond == "worn" then
					return "ok", nil
				end
				worst = if RANK[row.state.cond] < RANK[worst] then row.state.cond else worst
			end
		end
		return "locked", worst
	elseif t == "repaint" or t == "refinish" then
		for _, row in rows do
			if Ladder.covers(t, row.kind) and row.state.cond == "broken" then
				return "locked", "broken"
			end
		end
	end
	return "ok", nil
end

-- Returns a new Reno with the tier applied (decision 10). Assumes check passed. Item replace and
-- remove are not handled here (they change placements).
function Ladder.apply(reno: Reno?, tier: Tier, option: string?): Reno
	local out: Reno = {}
	if tier == "keep" then
		return out
	end
	local src: Reno = reno or {}
	out.cleaned = src.cleaned
	out.paint = src.paint
	out.finish = src.finish
	out.front = src.front
	out.replaced = src.replaced
	out.pick = src.pick
	if tier == "clean" then
		out.cleaned = true
	elseif tier == "repaint" then
		out.paint = option
	elseif tier == "refinish" then
		out.finish = option
		out.paint = nil
	elseif tier == "reface" then
		out.front = option
	elseif tier == "replace" then
		out.replaced = option
		out.pick = nil
		out.paint = nil
		out.finish = nil
		out.cleaned = nil
	end
	return out
end

-- The ceiling finish id a surface shows now: the refinish when one is set, else its start look
-- (the MaterialVariant id, or the Pebble greybox for popcorn), else smooth. A replaced ceiling is
-- new smooth drywall.
function Ladder.ceilingFinish(reno: Reno?, startMaterial: string?, startMaterialId: string?): string
	if reno ~= nil and reno.finish ~= nil and Palette.ceilingFinishes.byId[reno.finish] ~= nil then
		return reno.finish
	end
	if reno ~= nil and reno.replaced ~= nil then
		return "smooth" -- new drywall is smooth whatever the start look was
	end
	for _, f in Palette.ceilingFinishes.list do
		if startMaterialId ~= nil and f.materialId == startMaterialId then
			return f.id
		end
	end
	if startMaterial == "Pebble" then
		return "popcorn"
	end
	return "smooth"
end

-- Floor piece ids (`floor_<seedId>`) of the outdoor seeds: the pieces RoomGraph flags `outdoor`.
local outdoorFloors: { [string]: boolean } = {}
for _, seed in Shell.seeds do
	if seed.outdoor == true then
		outdoorFloors["floor_" .. seed.id] = true
	end
end

-- An outdoor floor piece (the deck, phase 7): its ladder takes the deck finishes and boards only.
-- The flag comes from the outdoor seeds, not a hardcoded id.
function Ladder.isDeck(surfaceId: string): boolean
	local at = string.find(surfaceId, "@", 1, true)
	return outdoorFloors[if at then string.sub(surfaceId, 1, at - 1) else surfaceId] == true
end

-- Option ids for pickers, in display order. `current` (ceiling refinish only) is the finish the
-- ceiling already has: it is not offered, a refinish to it would only charge for no change.
-- itemId (items only) lets reface list swatch indices for upholstered items without fronts.
function Ladder.options(
	kind: "item" | "wall" | "floor" | "ceiling",
	tier: Tier,
	itemId: string?,
	current: string?,
	deck: boolean?
): { string }
	local out: { string } = {}
	local function ids(list: any)
		for _, entry in list :: { { id: string } } do
			table.insert(out, entry.id)
		end
	end
	if tier == "repaint" then
		ids(Palette.paints.list)
	elseif tier == "refinish" then
		if kind == "item" then
			ids(Palette.itemFinishes.list)
		elseif kind == "wall" then
			ids(Palette.wallFinishes.list)
		elseif kind == "ceiling" then
			ids(Palette.ceilingFinishes.list)
			if current ~= nil then
				local at = table.find(out, current)
				if at ~= nil then
					table.remove(out, at)
				end
			end
		elseif deck == true then
			ids(Palette.deckFinishes.list)
		else
			ids(Palette.floorFinishes.list)
		end
	elseif tier == "reface" and kind == "item" then
		local base = if itemId ~= nil then Catalog.byId[itemId] else nil
		if base ~= nil and not Recipe.hasFronts(base) and Ladder.upholstered(base) then
			for i = 1, #base.swatches do
				table.insert(out, tostring(i))
			end
		else
			ids(Palette.fronts.list)
		end
	elseif tier == "replace" and kind == "wall" then
		ids(Palette.surfaceReplace.wall.list)
	elseif tier == "replace" and kind == "ceiling" then
		ids(Palette.surfaceReplace.ceiling.list)
	elseif tier == "replace" and kind == "floor" and deck == true then
		ids(Palette.surfaceReplace.deck.list)
	elseif tier == "replace" and kind == "floor" then
		for _, entry in Palette.surfaceReplace.floor.list do
			if entry.hidden ~= true then
				table.insert(out, entry.id)
			end
		end
	end
	return out
end

return Ladder
