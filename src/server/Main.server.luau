--!strict
-- Server entry. Remotes are created once here, before any service that uses them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local HouseService = require("./house/HouseService")
local PlotService = require("./plots/PlotService")
local SettingsService = require("./settings/SettingsService")

local remotes = Remotes.setupServer()
HouseService.start(remotes)
PlotService.start(remotes, HouseService.onAssigned)
SettingsService.start(remotes)
