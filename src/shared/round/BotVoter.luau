--!strict
-- Pure bot rating rule (phase 3 decision 10). A bot rates a house from what it can see:
-- how many required fixes are done and how much differs from the start.
--   stars = clamp(round(1.5 + 2.0 * fixesDone / fixesTotal + 1.5 * min(1, changed / 8) + content + noise), 1, 5)
-- content (phase 4 task 19) is a small term from room fit (bought items that belong in the room
-- they stand in), paint harmony (painted walls and items drawn from one palette group) and an open
-- plan (phase 5 decision 15: kitchen and dining, or living and entry, are one room in the house's
-- live geometry, built from the WallEdits in its snapshot, +0.15), and (phase 6 decision 9) up to +0.06
-- for repainted, refinished or replaced ceilings and up to +0.06 for lit rooms (a placed ceiling light
-- or lamp), each reaching its full plus at two, and (task 16a) up to -0.06 for popcorn ceilings left
-- in scope rooms (a dated finish, full minus at two; an untouched house carries the dock, since the
-- start kitchen ceiling is popcorn). It is 0 for a house with nothing bought and no popcorn left,
-- fewer than two paints and walls as they were, and stays within [-0.35, 0.65].
-- noise is uniform in [-0.75, 0.75]. The rng is passed in. No Roblox globals.

local Types = require("../Types")
local Catalog = require("../furniture/Catalog")
local Recipe = require("../furniture/Recipe")
local Grid = require("../placement/Grid")
local Palette = require("../reno/Palette")
local RoomFit = require("./RoomFit")
local HouseGeo = require("../house/HouseGeo")
local Zones = require("../zones/Zones")
local Scope = require("../zones/Scope")
local Ladder = require("../reno/Ladder")
local Units = require("../Units")

type Snapshot = Types.Snapshot
type ZoneDef = Types.ZoneDef
type Reno = Types.Reno

export type Rng = {
	NextNumber: (self: Rng) -> number,
	NextInteger: (self: Rng, a: number, b: number) -> number,
}

local NOISE = 0.75
local CHANGE_FULL = 8
local BIAS = 0.4 -- per-ballot taste: some bots are harsher or kinder across all houses
local REROLLS = 200

local BotVoter = {}

local function renoSet(r: Reno?): boolean
	if r == nil then
		return false
	end
	return r.cleaned ~= nil or r.paint ~= nil or r.finish ~= nil or r.front ~= nil or r.replaced ~= nil
end

-- Bought items, removed or replaced start items, and placements or surfaces with a reno field.
function BotVoter.changed(snapshot: Snapshot, zone: ZoneDef): number
	local count = 0
	local present: { [string]: boolean } = {}
	for _, p in snapshot.placements do
		present[p.id] = true
		if p.start ~= true or renoSet(p.reno) then
			count += 1
		end
	end
	for _, s in zone.startItems or {} do
		if not present[s.id] then
			count += 1
		end
	end
	for _, s in snapshot.surfaces do
		if renoSet(s.reno) then
			count += 1
		end
	end
	return count
end

function BotVoter.fixFraction(snapshot: Snapshot): number
	local total = #snapshot.fixes
	if total == 0 then
		return 1
	end
	local done = 0
	for _, f in snapshot.fixes do
		if f.done then
			done += 1
		end
	end
	return done / total
end

function BotVoter.noise(rng: Rng): number
	return (rng:NextNumber() * 2 - 1) * NOISE
end

local function hasEdits(w: Types.WallEdits): boolean
	return next(w.removed) ~= nil or #w.added > 0 or #w.doors > 0 or next(w.closed) ~= nil
end

-- The geometry the house actually has: a voter reads the house's WallEdits from its snapshot, so
-- an item in a merged room is judged against the merged room. Scope views of the one house only.
local function liveZone(snapshot: Snapshot, zone: ZoneDef): ZoneDef
	if hasEdits(snapshot.walls) and Zones.isScopeView(zone) then
		return HouseGeo.shared(Zones.house, snapshot.walls).zone
	end
	return zone
end

-- Share of bought items that belong in the room they stand in, or nil when nothing was bought.
local function roomFitIn(snapshot: Snapshot, zone: ZoneDef): number?
	local total, fit = 0, 0
	for _, p in snapshot.placements do
		local item = Catalog.byId[p.itemId]
		local fp = Recipe.footprintOf(p.itemId)
		if p.start ~= true and p.replaces == nil and item ~= nil and fp ~= nil then
			total += 1
			local c = Grid.center(p, fp, zone)
			local room = if c then Grid.roomAt(zone, c) else nil
			if room ~= nil and RoomFit.fits(item.category, room, item.outdoor) then
				fit += 1
			end
		end
	end
	if total == 0 then
		return nil
	end
	return fit / total
end

function BotVoter.roomFit(snapshot: Snapshot, baseZone: ZoneDef): number?
	return roomFitIn(snapshot, liveZone(snapshot, baseZone))
end

-- Share of painted walls and items that use the most common palette group, or nil when fewer than
-- two things are painted.
function BotVoter.paintHarmony(snapshot: Snapshot): number?
	local groups: { [string]: number } = {}
	local total = 0
	local function count(r: Reno?)
		local paint = if r ~= nil and r.paint ~= nil then Palette.paints.byId[r.paint] else nil
		if paint ~= nil then
			total += 1
			groups[paint.group] = (groups[paint.group] or 0) + 1
		end
	end
	for _, s in snapshot.surfaces do
		count(s.reno)
	end
	for _, p in snapshot.placements do
		count(p.reno)
	end
	if total < 2 then
		return nil
	end
	local best = 0
	for _, n in groups do
		best = math.max(best, n)
	end
	return best / total
end

local OPEN_PLUS = 0.15
-- Seed pairs whose rooms an open plan joins: kitchen with dining, living with entry.
local OPEN_PAIRS = { { "kitchen", "dining" }, { "living", "entry" } }

local function roomOfSeed(zone: ZoneDef, id: string): Types.RoomRect?
	for _, seed in Zones.house.seeds do
		if seed.id == id then
			local x, z = Units.cellCentre(seed.cell.x, seed.cell.z)
			return Grid.roomAt(zone, { x = x, z = z })
		end
	end
	return nil
end

local function openPlanIn(zone: ZoneDef): boolean
	for _, pair in OPEN_PAIRS do
		local a, b = roomOfSeed(zone, pair[1]), roomOfSeed(zone, pair[2])
		if a ~= nil and b ~= nil and a.id == b.id then
			return true
		end
	end
	return false
end

-- True when the house's live geometry has the kitchen and dining rooms, or the living room and
-- entry, in one room (an open plan). Read from the geometry, not from which run was removed.
function BotVoter.openPlan(snapshot: Snapshot, zone: ZoneDef): boolean
	return openPlanIn(liveZone(snapshot, zone))
end

local CEILING_PLUS = 0.06 -- at most, for updated ceilings
local DATED_MINUS = 0.06 -- at most, off for popcorn ceilings left in scope rooms
local LIT_PLUS = 0.06 -- at most, for lit rooms
local FULL_PLUS = 2 -- updated ceilings or lit rooms that earn the whole plus

-- Ceilings the player repainted, refinished or replaced (phase 6 decision 9).
function BotVoter.updatedCeilings(snapshot: Snapshot): number
	local n = 0
	for _, s in snapshot.surfaces do
		local r = s.reno
		if s.kind == "ceiling" and (r.paint ~= nil or r.finish ~= nil or r.replaced ~= nil) then
			n += 1
		end
	end
	return n
end

-- Ceilings in a scope room still showing popcorn: the dated texture nobody sensible keeps. A
-- ceiling the player refinished or replaced shows its new finish and does not count.
function BotVoter.popcornCeilings(snapshot: Snapshot, zone: ZoneDef): number
	local starts: { [string]: Types.StartSurface } = {}
	for _, st in zone.startSurfaces or {} do
		starts[st.id] = st
	end
	local n = 0
	for _, s in snapshot.surfaces do
		if s.kind == "ceiling" and (zone.surfaceInfo == nil or Scope.hasSurface(zone, s.id)) then
			local st = starts[s.id]
			local finish =
				Ladder.ceilingFinish(s.reno, if st then st.material else nil, if st then st.materialId else nil)
			if finish == "popcorn" then
				n += 1
			end
		end
	end
	return n
end

-- Rooms the player lit: a ceiling light or a lamp they placed (start fixtures do not count).
function BotVoter.litRooms(snapshot: Snapshot, zone: ZoneDef): number
	local live = liveZone(snapshot, zone)
	local rooms: { [string]: boolean } = {}
	local n = 0
	for _, p in snapshot.placements do
		local item = Catalog.byId[p.itemId]
		local fp = Recipe.footprintOf(p.itemId)
		if p.start ~= true and item ~= nil and item.light ~= nil and fp ~= nil then
			local c = Grid.center(p, fp, live)
			local room = if c then Grid.roomAt(live, c) else nil
			if room ~= nil and not rooms[room.id] then
				rooms[room.id] = true
				n += 1
			end
		end
	end
	return n
end

-- The content plus for updated ceilings: 0, 0.03, 0.06 for none, one, two or more.
function BotVoter.ceilingTerm(snapshot: Snapshot): number
	return CEILING_PLUS * math.min(1, BotVoter.updatedCeilings(snapshot) / FULL_PLUS)
end

-- The content plus for lit rooms: 0, 0.03, 0.06 for none, one, two or more.
function BotVoter.litTerm(snapshot: Snapshot, zone: ZoneDef): number
	return LIT_PLUS * math.min(1, BotVoter.litRooms(snapshot, zone) / FULL_PLUS)
end

-- The content minus for popcorn ceilings left in scope rooms (dated): 0, -0.03, -0.06 for none,
-- one, two or more, the size of the updated ceiling plus.
function BotVoter.popcornTerm(snapshot: Snapshot, zone: ZoneDef): number
	return -DATED_MINUS * math.min(1, BotVoter.popcornCeilings(snapshot, zone) / FULL_PLUS)
end

function BotVoter.content(snapshot: Snapshot, zone: ZoneDef): number
	local live = liveZone(snapshot, zone)
	local x = 0
	x += BotVoter.ceilingTerm(snapshot)
	x += BotVoter.popcornTerm(snapshot, zone)
	x += BotVoter.litTerm(snapshot, zone)
	if openPlanIn(live) then
		x += OPEN_PLUS
	end
	local fit = roomFitIn(snapshot, live)
	if fit ~= nil then
		x += 0.6 * (fit - 0.5)
	end
	local harmony = BotVoter.paintHarmony(snapshot)
	if harmony ~= nil then
		x += 0.5 * (harmony - 0.6)
	end
	return math.max(-0.35, math.min(0.65, x))
end

-- Stars for a given noise (and bias), so callers can re-roll.
function BotVoter.starsFor(snapshot: Snapshot, zone: ZoneDef, noise: number): number
	local x = 1.5
		+ 2.0 * BotVoter.fixFraction(snapshot)
		+ 1.5 * math.min(1, BotVoter.changed(snapshot, zone) / CHANGE_FULL)
		+ BotVoter.content(snapshot, zone)
	return math.max(1, math.min(5, math.floor(x + noise + 0.5)))
end

function BotVoter.rate(snapshot: Snapshot, zone: ZoneDef, rng: Rng): number
	return BotVoter.starsFor(snapshot, zone, BotVoter.noise(rng))
end

-- Stars for every house in `order` except the bot's own. A bot with two or more ratings never
-- votes flat: the last house's noise is re-rolled until the stars differ (the flat-voter
-- filter would otherwise drop the whole ballot).
function BotVoter.ballot(
	snapshots: { [number]: Snapshot },
	ownSlot: number,
	order: { number },
	zone: ZoneDef,
	rng: Rng
): { [number]: number }
	local empty: Snapshot = {
		placements = {},
		surfaces = {},
		canUndo = false,
		canRedo = false,
		spent = 0,
		budget = 0,
		fixes = {},
		revealed = {},
		locked = true,
		walls = { removed = {}, added = {}, doors = {}, closed = {} },
	}
	local taste = (rng:NextNumber() * 2 - 1) * BIAS
	local out: { [number]: number } = {}
	local rated: { number } = {}
	for _, slot in order do
		if slot ~= ownSlot then
			out[slot] = BotVoter.starsFor(snapshots[slot] or empty, zone, BotVoter.noise(rng) + taste)
			table.insert(rated, slot)
		end
	end
	if #rated >= 2 then
		local last = rated[#rated]
		local snap = snapshots[last] or empty
		local flat = true
		for i = 1, #rated - 1 do
			if out[rated[i]] ~= out[last] then
				flat = false
			end
		end
		if flat then
			local other = out[rated[1]]
			for _ = 1, REROLLS do
				local s = BotVoter.starsFor(snap, zone, BotVoter.noise(rng) + taste)
				if s ~= other then
					out[last] = s
					flat = false
					break
				end
			end
			if flat then
				out[last] = if other > 1 then other - 1 else other + 1
			end
		end
	end
	return out
end

return BotVoter
