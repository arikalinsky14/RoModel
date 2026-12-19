--!strict
-- The walks of the lobby and the round brief (phase 6 task 17), pure. While a player waits, the
-- camera walks the whole own house at eye level, loop after loop. Each loop picks a different part
-- of the house (one scope's rooms in turn, then every room of the house) and a different seed,
-- so the same walk does not repeat. The walk clock is the walk's own: its length is fitted to the
-- route so the camera moves at about WALK_SPEED, whatever the route's length.

local Types = require("../Types")
local HouseGeo = require("../house/HouseGeo")
local TourPath = require("./TourPath")
local TourPlan = require("./TourPlan")

local LobbyWalk = {}

LobbyWalk.WALK_SPEED = 0.6 -- metres per second the camera aims for (0.5 to 0.7 allowed)
LobbyWalk.MIN_SECONDS = 8
LobbyWalk.MAX_SECONDS = 75
local PLAN_SECONDS = 28 -- a scope walk is planned for 28 s at cruise
local WHOLE_SECONDS = 60 -- the whole house is bigger: a minute
LobbyWalk.WHOLE = "house"
LobbyWalk.BACK = "back" -- the rooms no scope covers: bedrooms, closet, laundry

-- The scope ids of the house in a fixed order, then WHOLE: the variants a loop cycles through.
function LobbyWalk.variants(scopes: { [Types.ScopeId]: Types.ScopeDef }): { string }
	local out: { string } = {}
	for id in scopes do
		table.insert(out, id)
	end
	table.sort(out)
	table.insert(out, LobbyWalk.BACK)
	table.insert(out, LobbyWalk.WHOLE)
	return out
end

-- Which variant loop number `count` (1, 2, 3, ...) walks in round `round`. The round shifts the
-- start, so a lobby does not always open on the same part of the house.
function LobbyWalk.variantFor(variants: { string }, round: number, count: number): string
	return variants[(count + round - 1) % #variants + 1]
end

-- The room seeds a variant covers: one scope's seeds, the rooms in no scope, or every room of the
-- house (the route keeps what fits the walk).
function LobbyWalk.seedsFor(
	scopes: { [Types.ScopeId]: Types.ScopeDef },
	rooms: { Types.RoomRect },
	variant: string
): { string }
	local def = (scopes :: any)[variant] :: Types.ScopeDef?
	if def ~= nil then
		return def.seeds
	end
	local covered: { [string]: boolean } = {}
	for _, d in scopes do
		for _, id in d.seeds do
			covered[id] = true
		end
	end
	local out: { string } = {}
	for _, r in rooms do
		if variant ~= LobbyWalk.BACK or (not covered[r.id] and r.outdoor ~= true) then
			table.insert(out, r.id)
		end
	end
	table.sort(out)
	return out
end

-- Seed of loop `count` in round `round`: differs per loop, the same for every run of that loop.
function LobbyWalk.seed(round: number, count: number): number
	return round * 1000 + 500 + count
end

-- Builds the walk of loop `count`. `geo` is the own house with its edits; obstacles are the floor
-- item footprints (metres). nil when no route could be made.
function LobbyWalk.build(
	geo: HouseGeo.Geo,
	scopes: { [Types.ScopeId]: Types.ScopeDef },
	round: number,
	count: number,
	obstacles: { TourPath.Rect },
	deckRenovated: boolean,
	tick: (() -> ())?
): (TourPath.Path?, string)
	local variants = LobbyWalk.variants(scopes)
	local variant = LobbyWalk.variantFor(variants, round, count)
	local planned = if variant == LobbyWalk.WHOLE or variant == LobbyWalk.BACK then WHOLE_SECONDS else PLAN_SECONDS
	local plan = TourPlan.inputs(
		geo,
		LobbyWalk.seedsFor(scopes, geo.zone.rooms, variant),
		obstacles,
		planned,
		count,
		deckRenovated,
		tick
	)
	local opts = plan.opts
	-- never faster than the cruise: the deck is no required stop here, a long route is capped
	opts.required = nil
	opts.hardMax = TourPath.lengthFor(planned) * 1.1
	return TourPath.build(geo, plan.rooms, LobbyWalk.seed(round, count), opts), variant
end

-- Seconds the walk takes: the route's length at WALK_SPEED, within the limits.
function LobbyWalk.durationFor(path: TourPath.Path): number
	local ramp = TourPath.walkTime(path) / (path.length / TourPath.CRUISE) -- 1 / (1 - EASE)
	return math.clamp(path.length / LobbyWalk.WALK_SPEED * ramp, LobbyWalk.MIN_SECONDS, LobbyWalk.MAX_SECONDS)
end

return LobbyWalk
