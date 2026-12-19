--!strict
-- Round loop numbers (phase 3 decisions 1, 2, 7, 9, 13). Seconds unless noted.
-- Pure data: no Roblox globals, safe to require from Lune specs.

export type Lengths = {
	lobby: number,
	brief: number,
	renovate: number,
	showcaseLead: number, -- the showcase phase starts this long before the first house, so clients can set it up
	showcasePerHouse: number,
	showcaseBefore: number, -- before view ends this long after a house starts
	showcaseUnlock: number, -- voting opens this long after a house starts
	results: number,
}

local normal: Lengths = {
	lobby = 30,
	brief = 12,
	renovate = 480,
	showcaseLead = 2,
	showcasePerHouse = 15,
	showcaseBefore = 3,
	showcaseUnlock = 5,
	results = 40,
}

-- Studio only, with Workspace attribute RoundFast = true (also KeepDebugAttributes = true, or the
-- server clears RoundFast on start).
local fast: Lengths = {
	lobby = 5,
	brief = 3,
	renovate = 30,
	showcaseLead = 1,
	showcasePerHouse = 6,
	showcaseBefore = 1,
	showcaseUnlock = 2,
	results = 12,
}

local RoundTuning = {
	normal = normal,
	fast = fast,
	MIN_HOUSES = 4,
	MAX_SLOTS = 12,
	SLOT_SPACING = 520, -- studs between plot origins along X (plot i sits at x = i * SLOT_SPACING)
	BOT_NAMES = {
		"HazelHomes",
		"otis_k",
		"JunoBuilds22",
		"wrenly",
		"MiloMakes4",
		"ivy_reno",
		"TheoTT",
		"novaa_x",
		"PaxDecor",
		"sage_lane",
		"RubyRoofs09",
		"kit_nails",
	},
}

-- X of plot `slot`: the plot origin is CFrame.new(slotX(slot), 0, 0). Server and client share this.
function RoundTuning.slotX(slot: number): number
	return slot * RoundTuning.SLOT_SPACING
end

-- The roof is hidden while renovating (dollhouse view) and shown in every other phase, so the
-- lobby, brief, showcase and results see the whole house.
function RoundTuning.roofShown(phase: string): boolean
	return phase ~= "renovate"
end

-- Seconds before renovate ends when every player starts receiving every plot, so the showcase
-- tour finds the houses already streamed in (perf audit, PR 16).
RoundTuning.PRELOAD_SECONDS = 25

-- Whether every player gets every plot (PersistentPerPlayer). During renovate each phone holds only
-- its own house; the last PRELOAD_SECONDS and every other phase share all of them.
function RoundTuning.plotsShared(phase: string, secondsLeft: number): boolean
	return phase ~= "renovate" or secondsLeft <= RoundTuning.PRELOAD_SECONDS
end

-- Whether a roof shows to this viewer. `serverShown` is the plot's RoofShown (from roofShown(phase));
-- `toured` is true for the plot the showcase tour orbits from above, whose roof would hide the
-- rooms the voter is there to see. Other plots keep their roof in the showcase.
function RoundTuning.roofVisible(serverShown: boolean, toured: boolean): boolean
	return serverShown and not toured
end

-- Studio debug attributes on Workspace that a saved place must never carry into a live server.
RoundTuning.DEBUG_ATTRIBUTES = { "RoundFast", "RenovateSeconds" }
RoundTuning.KEEP_FLAG = "KeepDebugAttributes" -- Studio only test flag: leave the attributes alone

-- Names of the debug attributes to clear at server start. `has(name)` says whether the attribute is
-- set; `isStudio` and `keep` (the KEEP_FLAG value) decide whether a Studio test run keeps them.
-- A live server (not Studio) always clears them.
function RoundTuning.staleDebugAttributes(has: (string) -> boolean, isStudio: boolean, keep: boolean): { string }
	local out = {}
	if isStudio and keep then
		return out
	end
	for _, name in RoundTuning.DEBUG_ATTRIBUTES do
		if has(name) then
			table.insert(out, name)
		end
	end
	return out
end

function RoundTuning.lengths(isFast: boolean): Lengths
	return if isFast then fast else normal
end

return RoundTuning
