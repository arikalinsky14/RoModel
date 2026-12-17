--!strict
-- Server entry. Remotes are created once here, before any service that uses them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local HouseService = require("./house/HouseService")
local PlotService = require("./plots/PlotService")
local RoundService = require("./round/RoundService")
local SettingsService = require("./settings/SettingsService")

local remotes = Remotes.setupServer()
HouseService.start(remotes)

RoundService.start(remotes) -- before PlotService, so attaching players find the machine

PlotService.start(remotes, function(slot: number, plot: Model, origin: CFrame, player: Player?)
	if player ~= nil and player.Parent == nil then
		return
	end
	HouseService.attach(slot, plot, origin, player)
	RoundService.onAttach(slot, player)
end, function(slot: number)
	HouseService.detach(slot)
	RoundService.onDetach(slot)
end)
SettingsService.start(remotes)
