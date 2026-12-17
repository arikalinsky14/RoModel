--!strict
-- Pure bot rating rule (phase 3 decision 10). A bot rates a house from what it can see:
-- how many required fixes are done and how much differs from the start.
--   stars = clamp(round(1.5 + 2.0 * fixesDone / fixesTotal + 1.5 * min(1, changed / 8) + noise), 1, 5)
-- noise is uniform in [-0.75, 0.75]. The rng is passed in. No Roblox globals.

local Types = require("../Types")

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

-- Stars for a given noise (and bias), so callers can re-roll.
function BotVoter.starsFor(snapshot: Snapshot, zone: ZoneDef, noise: number): number
	local x = 1.5
		+ 2.0 * BotVoter.fixFraction(snapshot)
		+ 1.5 * math.min(1, BotVoter.changed(snapshot, zone) / CHANGE_FULL)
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
