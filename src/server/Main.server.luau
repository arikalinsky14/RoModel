--!strict
-- Server entry. Remotes are created once here, before any service that uses them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local HouseService = require("./house/HouseService")
local PieceLoader = require("./house/PieceLoader")
local PlotService = require("./plots/PlotService")
local RoundService = require("./round/RoundService")
local ZoneCheck = require(Shared.zones.ZoneCheck)
local Zones = require(Shared.zones.Zones)
local SettingsService = require("./settings/SettingsService")

-- Hide the default sky moon and sun discs that show as a grey disc below the horizon.
local function setupSky()
	local lighting = game:GetService("Lighting")
	local sky: Sky = lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.Parent = lighting
	sky.CelestialBodiesShown = false
end
setupSky()

-- A zone that RoomBuilder or the grid rules would reject must stop the server at start, not
-- surface mid-round.
for _, zoneId in Zones.available() do
	local problems = ZoneCheck.problems(Zones.get(zoneId))
	if #problems > 0 then
		error("zone " .. zoneId .. " is invalid: " .. table.concat(problems, "; "))
	end
end

-- background; the assembler draws greybox boxes until pieces arrive, then those models rebuild once
PieceLoader.start(function()
	HouseService.rebuildGreybox()
end)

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
