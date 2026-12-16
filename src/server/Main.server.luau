--!strict
-- Server entry. Remotes are created once here, before any service that uses them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local PlacementService = require("./placement/PlacementService")
local PlotService = require("./plots/PlotService")

local remotes = Remotes.setupServer()
PlacementService.start(remotes)
PlotService.start(remotes, PlacementService.onAssigned)
