--!strict
-- Server boot: remotes are created once here, before any service that uses them. Main starts it
-- with defaults; the engine test starts it with a human count provider (server code only).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Remotes)
local HouseService = require("./house/HouseService")
local PieceLoader = require("./house/PieceLoader")
local PlotService = require("./plots/PlotService")
local RoundService = require("./round/RoundService")
local HouseCheck = require(Shared.house.HouseCheck)
local Zones = require(Shared.zones.Zones)
local SettingsService = require("./settings/SettingsService")

-- Hide the default sky moon and sun discs that show as a grey disc below the horizon.
local function setupSky()
	local lighting = game:GetService("Lighting")
	local sky: Sky = lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.Parent = lighting
	sky.CelestialBodiesShown = false
end

local Boot = {}

local started = false

export type Options = { humans: (() -> number)? }

function Boot.start(options: Options?)
	assert(not started, "Boot.start called twice")
	started = true
	setupSky()

	-- A house that the grid rules or the builder would reject must stop the server at start, not
	-- surface mid-round. Every zone is a scope view of this one house.
	local houseProblems = HouseCheck.problems(Zones.house)
	if #houseProblems > 0 then
		error("house " .. Zones.house.id .. " is invalid: " .. table.concat(houseProblems, "; "))
	end

	-- background; the assembler draws greybox boxes until pieces arrive, then those models rebuild once
	PieceLoader.start(function()
		HouseService.rebuildGreybox()
	end)

	local remotes = Remotes.setupServer()
	HouseService.start(remotes)

	-- before PlotService, so attaching players find the machine
	RoundService.start(remotes, if options then { humans = options.humans } else nil)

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
end

return Boot
