--!strict
-- Alpha debug menu access (docs/debug-menu.md). The rule is DebugAccess; this caches the group
-- rank per player and mirrors the answer to the player attribute DebugAllowed, which only decides
-- whether the client draws the Debug section. The Debug remote checks again on every call.
local Players = game:GetService("Players")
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
	local ok, rank = pcall(function()
		return player:GetRankInGroupAsync(DebugAccess.GROUP_ID)
	end)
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

function DebugService.start()
	Players.PlayerAdded:Connect(onAdded)
	Players.PlayerRemoving:Connect(function(player: Player)
		ranks[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		onAdded(player)
	end
end

return DebugService
