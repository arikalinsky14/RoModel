--!strict
-- What the showcase asks TourPath to build for one house (phase 6 task 15e), pure. ShowcaseTour
-- and the specs both call `inputs`, so a spec feeds TourPath exactly what the live tour does.

local Types = require("../Types")
local HouseGeo = require("../house/HouseGeo")
local Recipe = require("../furniture/Recipe")
local Grid = require("../placement/Grid")
local TourPath = require("./TourPath")
local TourShot = require("./TourShot")

local TourPlan = {}

export type Inputs = { rooms: { string }, opts: TourPath.Options, deckRooms: { string } }

-- Footprints (metres) of the start house's floor items: the obstacles of the before view's walk.
function TourPlan.startRects(zone: Types.ZoneDef): { TourPath.Rect }
	local out: { TourPath.Rect } = {}
	for _, p in zone.startItems or {} do
		local info = Recipe.mountInfo(p.itemId)
		local fp = Recipe.footprintOf(p.itemId)
		local c = if fp then Grid.center(p, fp, zone) else nil
		if info and fp and c and info.mount == "floor" then
			table.insert(out, TourShot.obstacle(c.x, c.z, fp.x, fp.z, Grid.angle(p.rot)))
		end
	end
	return out
end

-- geo: the house shown; seeds: the scope's room seeds; obstacles: floor item footprints (metres);
-- walk: seconds of the walk; index: the slot's place in the tour; deckRenovated: the deck floor
-- was changed. `tick` is passed through to TourPath (may be nil).
function TourPlan.inputs(
	geo: HouseGeo.Geo,
	seeds: { string },
	obstacles: { TourPath.Rect },
	walk: number,
	index: number,
	deckRenovated: boolean,
	tick: (() -> ())?
): Inputs
	local scoped = HouseGeo.scopeRooms(geo, seeds)
	-- the deck joins the walk only when something stands on it or its floor was renovated
	local rooms = TourShot.walkRooms(geo.zone.rooms, scoped, obstacles, geo.zone.size.z, deckRenovated)
	local deck: { string } = {}
	for _, id in rooms do
		for _, r in geo.zone.rooms do
			if r.id == id and r.outdoor == true then
				table.insert(deck, id)
			end
		end
	end
	local focus = TourShot.focusPoint(geo.zone.rooms, rooms)
	local opts: TourPath.Options = {
		focus = focus,
		obstacles = obstacles,
		eagerClear = nil,
		maxLength = TourPath.lengthFor(walk),
		minLength = TourPath.lengthFor(walk),
		hardMax = TourPath.maxLengthFor(walk),
		viewIndex = index,
		tick = tick,
		required = if #deck > 0 then deck else nil,
	}
	return { rooms = rooms, opts = opts, deckRooms = deck }
end

return TourPlan
