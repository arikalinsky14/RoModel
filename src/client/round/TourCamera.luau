--!strict
-- Showcase tour camera (phase 3 decision 13): a slow orbit around the zone centre at the fixed
-- dollhouse pitch and the zone-fitting distance, with player control off. It reuses the
-- DollhouseCamera pose (Scriptable camera, orbit spin), so the Cutaway keeps following it. The
-- cutaway itself is started by ShowcaseTour, which swaps it between the real room and the
-- before-view clone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local DollhouseCamera = require("../camera/DollhouseCamera")

local TourCamera = {}

-- origin is the world CFrame of the toured house's room-local (0, 0).
function TourCamera.start(zone: Types.ZoneDef, origin: CFrame)
	DollhouseCamera.start(zone, origin)
	DollhouseCamera.setControlEnabled(false)
	DollhouseCamera.orbit(true)
end

-- Releases the camera. The caller restarts the dollhouse camera on the player's own house.
function TourCamera.stop()
	DollhouseCamera.stop()
end

return TourCamera
