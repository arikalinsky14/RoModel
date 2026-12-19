--!strict
-- Pure appearance for items and surfaces (phase 2 decision 19). Turns a starting state plus a
-- Reno into per-part colours (hex), materials and flaw visuals. The assembler and the surface
-- painter only apply the result. No Roblox globals.

local Types = require("../Types")
local Catalog = require("../furniture/Catalog")
local Recipe = require("../furniture/Recipe")
local Pieces = require("../furniture/Pieces")
local Ladder = require("./Ladder")
local Palette = require("./Palette")

type Flaw = Types.Flaw
type Reno = Types.Reno

export type PartLook = {
	piece: string,
	color: string,
	material: string,
	materialId: string?,
	transparency: number?,
	flaw: Flaw?,
	paintedOver: boolean?,
}
export type ItemLook = { parts: { PartLook } }
export type SurfaceLook = {
	color: string,
	material: string,
	materialId: string?,
	flaw: Flaw?,
	paintedOver: boolean?,
}
-- What Look.surface reads: the snapshot Surface plus its starting colour and material
-- (from the StartSurface with the same id).
export type SurfaceInput = {
	id: string?, -- the surface id: the deck floor takes deck stains and boards only
	kind: "wall" | "floor" | "ceiling",
	cond: Types.Condition,
	flaw: Flaw?,
	reno: Reno?,
	color: string,
	material: string,
	materialId: string?, -- the start look's MaterialVariant id (popcorn ceilings)
}
-- Placeholder flaw visuals, code only. darken is the share moved toward GRIME; band, strip and
-- blotch say which extra shape the applier adds; tiltDeg and dropM move the piece itself.
export type FlawVisual = {
	darken: number?,
	band: boolean?,
	strip: boolean?,
	blotch: boolean?,
	tiltDeg: number?,
	dropM: number?,
}

local GRIME = "#3A322B"
local PATCH_SHADE = 0.08

local VISUALS: { [string]: FlawVisual } = {
	grime = { darken = 0.18 },
	scuff = { darken = 0.18 },
	water = { darken = 0.30, band = true },
	rot = { darken = 0.30, band = true },
	crack = { strip = true },
	sag = { tiltDeg = 4, dropM = 0.01 },
	loose = { tiltDeg = 20 },
	stain = { blotch = true },
}

local Look = {}

function Look.flawVisual(flaw: Flaw): FlawVisual
	return VISUALS[flaw] or {}
end

local function parseHex(hex: string): (number, number, number)
	local r, g, b = string.match(hex, "^#(%x%x)(%x%x)(%x%x)$")
	if r == nil then
		return 128, 128, 128
	end
	return tonumber(r, 16) :: number, tonumber(g, 16) :: number, tonumber(b, 16) :: number
end

local function lerp(a: number, b: number, t: number): number
	return math.floor(a + (b - a) * t + 0.5)
end

-- Moves a colour a share t of the way toward the grime colour.
function Look.shade(hex: string, t: number): string
	local r, g, b = parseHex(hex)
	local gr, gg, gb = parseHex(GRIME)
	return string.format("#%02X%02X%02X", lerp(r, gr, t), lerp(g, gg, t), lerp(b, gb, t))
end

-- Colour of the slightly off-shade patch a repaint leaves over a damaged piece.
function Look.patchColor(hex: string): string
	return Look.shade(hex, PATCH_SHADE)
end

local function flawColor(color: string, flaw: Flaw?, paintedOver: boolean): string
	if flaw == nil or paintedOver then
		return color
	end
	local d = VISUALS[flaw].darken
	return if d ~= nil then Look.shade(color, d) else color
end

-- The recipe the item shows under this Reno: fronted when a valid front is set. Resolve it with
-- Recipe.resolve, never the id-cached Recipe.resolved.
function Look.recipe(itemId: string, reno: Reno?): Types.CatalogItem?
	local base = Catalog.byId[itemId]
	if base == nil then
		return nil
	end
	if reno ~= nil and reno.front ~= nil then
		local fronted = Recipe.applyFront(base, reno.front)
		if fronted ~= nil then
			return fronted
		end
	end
	return base
end

-- Finish of one slot after the Reno: refinish sets wood, paint and stone, repaint sets the colour
-- of paint and wood only. Metal never changes.
local function slotFinish(slot: string, base: Types.Finish, reno: Reno): Types.Finish
	local color, material, materialId = base.color, base.material, base.materialId
	local finish = if reno.finish ~= nil then Palette.itemFinishes.byId[reno.finish] else nil
	if finish ~= nil and (slot == "wood" or slot == "paint" or slot == "stone") then
		local f = (finish :: any)[slot] :: Palette.SlotFinish
		color, material, materialId = f.color, f.material, f.materialId
	end
	local paint = if reno.paint ~= nil then Palette.paints.byId[reno.paint] else nil
	if paint ~= nil and (slot == "paint" or slot == "wood") then
		color = paint.color
	end
	return { color = color, material = material, materialId = materialId, transparency = base.transparency }
end

-- The top swatch an item shows for a placement's index: nil for items without topSwatches, the
-- first when the index is omitted or out of range.
function Look.topSwatch(itemId: string, index: number?): Types.Swatch?
	local item = Catalog.byId[itemId]
	if item == nil or item.topSwatches == nil then
		return nil
	end
	local list = item.topSwatches
	return (if index ~= nil then list[index] else nil) or list[1]
end

-- topSwatch (optional) colours the stone of counter top pieces; every other piece uses swatch.
-- A refinish (reno.finish) still overrides it, as the later and deliberate change.
function Look.item(
	itemId: string,
	swatch: Types.Swatch,
	damage: { Types.PieceDamage }?,
	reno: Reno?,
	topSwatch: Types.Swatch?
): ItemLook?
	local item = Look.recipe(itemId, reno)
	if item == nil or type(swatch) ~= "table" then
		return nil
	end
	local r: Reno = reno or {}
	-- Reupholster: an upholstered item's front is a swatch index; fabric parts take that swatch.
	local fabricSwatch: Types.Swatch? = nil
	if r.front ~= nil and Ladder.upholstered(item) and not Recipe.hasFronts(item) then
		fabricSwatch = item.swatches[tonumber(r.front) or 0]
	end
	local resolved = Recipe.resolve(item)
	local states = Ladder.effective(itemId, damage, r)
	local out: { PartLook } = {}
	for i, part in resolved.parts do
		local base = swatch.finishes[part.slot]
		if fabricSwatch ~= nil then
			local def = Pieces.byId[part.piece]
			if def ~= nil and (part.slot == "fabric" or part.slot == "linen") and Ladder.covers("reface", def.kind) then
				base = fabricSwatch.finishes[part.slot] or base
			end
		end
		if topSwatch ~= nil and part.slot == "stone" then
			local def = Pieces.byId[part.piece]
			local topStone = topSwatch.finishes.stone
			if def ~= nil and def.kind == "top" and topStone ~= nil then
				base = topStone
			end
		end
		if base == nil then
			return nil
		end
		local finish = slotFinish(part.slot, base, r)
		local state = states[i]
		local flaw = if state ~= nil then state.flaw else nil
		local over = state ~= nil and state.paintedOver
		table.insert(out, {
			piece = part.piece,
			color = flawColor(finish.color, flaw, over),
			material = finish.material,
			materialId = finish.materialId,
			transparency = finish.transparency,
			flaw = flaw,
			paintedOver = if over then true else nil,
		})
	end
	return { parts = out }
end

-- Colours a new front would show on this item: clean (no flaw shading), under the item's paint
-- and finish. Nil when the item takes no fronts or the front is unknown.
function Look.frontColors(
	itemId: string,
	swatch: Types.Swatch,
	reno: Reno?,
	frontId: string
): { door: string, handle: string }?
	local base = Catalog.byId[itemId]
	if base == nil or Recipe.applyFront(base, frontId) == nil then
		return nil
	end
	local r: Reno = { paint = if reno then reno.paint else nil, finish = if reno then reno.finish else nil }
	r.front = frontId
	local look = Look.item(itemId, swatch, nil, r)
	if look == nil then
		return nil
	end
	local door: string? = nil
	local handle: string? = nil
	for _, part in look.parts do
		local def = Pieces.byId[part.piece]
		if def ~= nil and def.kind == "door" and door == nil then
			door = part.color
		elseif def ~= nil and def.kind == "handle" and handle == nil then
			handle = part.color
		end
	end
	if door == nil or handle == nil then
		return nil
	end
	return { door = door :: string, handle = handle :: string }
end

function Look.surface(surface: SurfaceInput): SurfaceLook
	local reno: Reno = surface.reno or {}
	local color, material = surface.color, surface.material
	local materialId: string? = surface.materialId
	if reno.replaced ~= nil then
		local group = if surface.kind == "wall"
			then Palette.surfaceReplace.wall
			elseif surface.kind == "ceiling" then Palette.surfaceReplace.ceiling
			else Palette.surfaceReplace.floor
		local opt = group.byId[reno.replaced]
		if opt == nil and surface.kind == "floor" and surface.id ~= nil and Ladder.isDeck(surface.id) then
			opt = Palette.surfaceReplace.deck.byId[reno.replaced] -- the deck's boards (phase 7)
		end
		if opt ~= nil and opt.match ~= true then
			-- "match" keeps the patch's own start look
			color, material, materialId = opt.color, opt.material, opt.materialId
		end
	end
	if reno.finish ~= nil then
		local group = if surface.kind == "wall"
			then Palette.wallFinishes
			elseif surface.kind == "ceiling" then Palette.ceilingFinishes
			else Palette.floorFinishes
		local f = group.byId[reno.finish]
		if f == nil and surface.kind == "floor" and surface.id ~= nil and Ladder.isDeck(surface.id) then
			f = Palette.deckFinishes.byId[reno.finish] -- deck stains (phase 7)
		end
		if f ~= nil then
			color = f.color or color
			material = f.material
			materialId = f.materialId
		end
	end
	if reno.paint ~= nil then
		local p = Palette.paints.byId[reno.paint]
		if p ~= nil then
			color = p.color
		end
	end
	local cond, over = Ladder.surfaceEffective(surface.cond, reno)
	local flaw: Flaw? = if cond ~= "good" then surface.flaw else nil
	return {
		color = flawColor(color, flaw, over),
		material = material,
		materialId = materialId,
		flaw = flaw,
		paintedOver = if over then true else nil,
	}
end

return Look
