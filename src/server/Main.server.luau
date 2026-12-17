--!strict
-- Server entry. Remotes are created once here, before any service that uses them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local HouseService = require("./house/HouseService")
local PlotService = require("./plots/PlotService")
local RenovateTimer = require(Shared.house.RenovateTimer)
local TestZone = require(Shared.zones.TestZone)
local SettingsService = require("./settings/SettingsService")

local remotes = Remotes.setupServer()
HouseService.start(remotes)

local function renovateSeconds(): number
	if RunService:IsStudio() then
		local override = workspace:GetAttribute("RenovateSeconds")
		if override ~= nil then
			return RenovateTimer.clampOverride(override)
		end
	end
	return RenovateTimer.DEFAULT_SECONDS
end

-- Temporary wiring, replaced by RoundService (phase 3 task 8): each human gets one renovate
-- timer from the moment their house is attached (phase 2 behaviour). PlotService owns the
-- single detach path (leave or removeBot calls onDetach).
PlotService.start(remotes, function(slot: number, plot: Model, origin: CFrame, player: Player?)
	if player ~= nil and player.Parent == nil then
		return
	end
	HouseService.attach(slot, plot, origin, player)
	if player == nil then
		HouseService.beginRound(slot, TestZone.budget or 9000)
		return
	end
	HouseService.beginRound(slot, TestZone.budget or 9000)
	HouseService.unlock(slot, workspace:GetServerTimeNow() + renovateSeconds())
end, function(slot: number)
	HouseService.detach(slot)
end)
SettingsService.start(remotes)
