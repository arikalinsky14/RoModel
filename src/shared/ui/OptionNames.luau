--!strict
-- Short names of the picker options, shown on hover, long press, focus and for the chosen option.
-- One to two words, no sentences (hard rule 3). Pure.

local Catalog = require("../furniture/Catalog")

local OptionNames = {}

local PAINT: { [string]: string } = {
	chalk = "Chalk",
	greige = "Greige",
	warm_white = "Warm white",
	ink = "Ink",
	sage = "Sage",
	clay = "Clay",
	navy = "Navy",
	mustard = "Mustard",
}

local ITEM_FINISH: { [string]: string } = {
	natural_oak = "Natural oak",
	walnut = "Walnut",
	matte_white = "Matte white",
	graphite = "Graphite",
}

local FRONT: { [string]: string } = {
	raised_oak = "Raised panel",
	shaker_bar = "Shaker bar",
	shaker_knob = "Shaker knob",
}

-- wall, floor, deck and ceiling refinishes share no ids, nor do the replace options
local SURFACE: { [string]: string } = {
	plaster_warm = "Warm plaster",
	plaster_cool = "Cool plaster",
	linen = "Linen",
	stripe = "Striped paper",
	floral = "Floral paper",
	light_stain = "Light stain",
	dark_stain = "Dark stain",
	clear_coat = "Clear coat",
	deck_natural = "Natural stain",
	deck_walnut = "Walnut stain",
	deck_grey = "Grey stain",
	smooth = "Smooth",
	knockdown = "Knockdown",
	popcorn = "Popcorn",
	drywall = "New drywall",
	deck_cedar = "Cedar boards",
	deck_redwood = "Redwood boards",
	deck_composite = "Composite boards",
	carpet = "Carpet",
	carpet_plush = "Plush carpet",
	vinyl_sheet = "Sheet vinyl",
	vinyl_plank = "Vinyl plank",
	laminate = "Laminate",
	plank = "Oak plank",
	tile = "Tile",
	stone = "Stone tile",
	match = "Match floor",
}

-- The name of one option of a tier, nil when unknown. `itemId` names the item being reupholstered:
-- its reface options are swatch indices.
function OptionNames.get(kind: string, tier: string, id: string, itemId: string?): string?
	if tier == "repaint" then
		return PAINT[id]
	elseif tier == "reface" then
		if FRONT[id] ~= nil then
			return FRONT[id]
		end
		local item = if itemId ~= nil then Catalog.byId[itemId] else nil
		local swatch = if item ~= nil then item.swatches[tonumber(id) or 0] else nil
		return if swatch ~= nil then swatch.name else nil
	elseif tier == "refinish" and kind == "item" then
		return ITEM_FINISH[id]
	end
	return SURFACE[id]
end

return OptionNames
