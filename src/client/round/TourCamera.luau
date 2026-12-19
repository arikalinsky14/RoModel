--!strict
-- Showcase tour camera (phase 3 decision 13, phase 6 decision 7). Two shots per house:
-- start() is the slow overhead orbit around the zone centre at the fixed dollhouse pitch with
-- player control off. It reuses the DollhouseCamera pose (Scriptable camera, orbit spin), so the
-- Cutaway keeps following it. The cutaway itself is started by ShowcaseTour.
-- beginWalk() then takes the camera over for the eye level walk along a TourPath: the dollhouse
-- camera stops (the caller stops the cutaway first), the position follows the path by the
-- caller's clock and the look direction is low passed so turns never jitter. Camera only: no
-- collision, no input.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local TourPath = require(ReplicatedStorage.Shared.round.TourPath)
local TourShot = require(ReplicatedStorage.Shared.round.TourShot)
local DollhouseCamera = require("../camera/DollhouseCamera")
local DoorSwing = require("./DoorSwing")

local TourCamera = {}

local LOOK_RATE = 7 -- 1 / seconds: how fast the view follows the path direction

-- Returns the seconds into the walk and the walk length.
export type Clock = () -> (number, number)

local conn: RBXScriptConnection? = nil
local walkPath: TourPath.Path? = nil
local walkOrigin: CFrame = CFrame.identity
local clock: Clock? = nil
local lookX, lookZ = 0, 1
local lookPitch = 0 -- radians up
local fresh = true -- the next frame takes the path direction as is

-- origin is the world CFrame of the toured house's room-local (0, 0).
function TourCamera.start(zone: Types.ZoneDef, origin: CFrame)
	TourCamera.stop()
	DollhouseCamera.start(zone, origin)
	DollhouseCamera.setControlEnabled(false)
	DollhouseCamera.setView(TourShot.overheadState(zone))
	DollhouseCamera.orbit(true)
end

local function frame(dt: number)
	local path, now = walkPath, clock
	local cam = workspace.CurrentCamera
	if path == nil or now == nil or cam == nil then
		return
	end
	if cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable
	end
	local t, duration = now()
	local s = TourPath.at(path, t, duration)
	if fresh then
		lookX, lookZ, lookPitch, fresh = s.dx, s.dz, s.pitch, false
	else
		lookX, lookZ = TourShot.smoothDir(lookX, lookZ, s.dx, s.dz, dt, LOOK_RATE)
		lookPitch += (s.pitch - lookPitch) * math.min(1, dt * 4)
	end
	local eye = walkOrigin * Vector3.new(Units.toStuds(s.x), Units.toStuds(TourShot.EYE_HEIGHT), Units.toStuds(s.z))
	local flat = math.cos(lookPitch)
	local ahead = walkOrigin:VectorToWorldSpace(Vector3.new(lookX * flat, math.sin(lookPitch), lookZ * flat))
	cam.CFrame = CFrame.lookAt(eye, eye + ahead)
	DoorSwing.fadeNear(eye)
end

-- Takes the camera for the walk along `path` (room-local metres under origin). The dollhouse
-- camera is released, so stop the cutaway before calling.
function TourCamera.beginWalk(path: TourPath.Path, origin: CFrame, getClock: Clock)
	DollhouseCamera.stop()
	walkPath, walkOrigin, clock, fresh = path, origin, getClock, true
	if conn == nil then
		conn = RunService.RenderStepped:Connect(frame)
	end
	frame(0)
end

-- Switches the walk to another path (before and after views) with a cut, no turn blend.
function TourCamera.setPath(path: TourPath.Path)
	if walkPath ~= nil and walkPath ~= path then
		walkPath, fresh = path, true
	end
end

function TourCamera.isWalking(): boolean
	return conn ~= nil
end

-- Releases the camera. The caller restarts the dollhouse camera on the player's own house.
function TourCamera.stop()
	if conn then
		conn:Disconnect()
		conn = nil
	end
	walkPath, clock = nil, nil
	DollhouseCamera.stop()
end

return TourCamera
