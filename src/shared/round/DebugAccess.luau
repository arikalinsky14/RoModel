--!strict
-- Who may use the alpha debug menu. Pure: the lookups are injected so Lune can test the rule.
-- The server decides; the client only hides the section.

export type Env = {
	isStudio: boolean,
	userId: number,
	testers: { number },
	rank: (() -> number)?, -- group rank lookup; may yield or error (an error counts as no rank)
}

local DebugAccess = {}

DebugAccess.GROUP_ID = 558526997 -- Load Bearing Games
DebugAccess.MIN_RANK = 254

function DebugAccess.allowed(env: Env): boolean
	if env.isStudio then
		return true
	end
	if table.find(env.testers, env.userId) ~= nil then
		return true
	end
	local lookup = env.rank
	if lookup == nil then
		return false
	end
	local ok, rank = pcall(lookup)
	return ok and type(rank) == "number" and rank >= DebugAccess.MIN_RANK
end

return DebugAccess
