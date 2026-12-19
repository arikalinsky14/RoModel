--!strict
-- Alpha debug menu access (docs/debug-menu.md). The rule is DebugAccess; this caches the group
-- rank per player and mirrors the answer to the player attribute DebugAllowed, which only decides
-- whether the client draws the Debug section. The Debug remote checks again on every call.
local Players = game:GetService("Players")
local GroupService = game:GetService("GroupService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DebugAccess = require(Shared.round.DebugAccess)
local DebugTesters = require(Shared.round.DebugTesters)

local DebugService = {}

local ranks: { [Player]: number } = {} -- cached GetRankInGroup answers (0 when the lookup failed)
local isStudio = RunService:IsStudio()

local function rankOf(player: Player): number
	local cached = ranks[player]
	if cached ~= nil then
		return cached
	end
	local function lookup(): (boolean, any)
		return pcall(function()
			-- GroupService:GetRolesInGroupAsync lists the player's roles in the group (empty when not a
			-- member); the highest Rank among them is the member's rank.
			local roles: any = GroupService:GetRolesInGroupAsync(player.UserId, DebugAccess.GROUP_ID)
			local best = 0
			if type(roles) == "table" then
				if type(roles.Rank) == "number" then
					best = roles.Rank
				end
				for _, role in roles do
					if type(role) == "table" and type(role.Rank) == "number" and role.Rank > best then
						best = role.Rank
					end
				end
			end
			return best
		end)
	end
	local ok, rank = lookup()
	if not ok then
		ok, rank = lookup() -- one retry: the group web call fails now and then
	end
	local value = if ok and type(rank) == "number" then rank else 0
	if ok then
		ranks[player] = value -- a failed lookup is not cached, the next call tries again
	end
	return value
end

function DebugService.allowed(player: Player): boolean
	return DebugAccess.allowed({
		isStudio = isStudio,
		userId = player.UserId,
		testers = DebugTesters,
		rank = function(): number
			return rankOf(player)
		end,
	})
end

local function onAdded(player: Player)
	task.spawn(function()
		local allowed = DebugService.allowed(player)
		if player.Parent ~= nil then
			player:SetAttribute("DebugAllowed", allowed)
		end
	end)
end

-- True while any player in the server is permitted (reads the mirrored attribute, no lookups).
function DebugService.anyAllowed(): boolean
	for _, player in Players:GetPlayers() do
		if player:GetAttribute("DebugAllowed") == true then
			return true
		end
	end
	return false
end

-- onGone runs after a player leaves, with the player and whether anyone permitted remains.
function DebugService.start(onGone: ((player: Player, anyAllowed: boolean) -> ())?)
	Players.PlayerAdded:Connect(onAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		ranks[player] = nil
		local callback = onGone
		if callback ~= nil then
			task.defer(function() -- the player is gone from GetPlayers next frame
				callback(player, DebugService.anyAllowed())
			end)
		end
	end)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
end

return DebugService
