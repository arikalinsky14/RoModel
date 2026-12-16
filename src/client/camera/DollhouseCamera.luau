--!strict
-- Dollhouse orbit camera. Touch and mouse button 1 come in through handleGesture (the client
-- input router owns them). Right-drag orbit, middle-drag pan, wheel zoom and WASD pan are read
-- here. The pose eases toward its target in about 0.12 s. Room-local meters convert to world
-- through the plot origin and Units.toStuds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local CameraMath = require(ReplicatedStorage.Shared.camera.CameraMath)
local Gestures = require(ReplicatedStorage.Shared.input.Gestures)

local DEG_PER_PIXEL = 0.3
local WHEEL_STEP = 0.9 -- distance factor per wheel notch
local EASE_TAU = 0.04 -- seconds; about 95 percent of the way in 0.12 s
local KEY_SPEED = 0.9 -- pan speed in meters per second for each meter of camera distance

local DollhouseCamera = {}

local room: Types.RoomDef? = nil
local origin: CFrame = CFrame.new()
local target: CameraMath.State? = nil
local current: CameraMath.State? = nil
local listeners: { [number]: () -> () } = {}
local nextListenerId = 0
local connections: { RBXScriptConnection } = {}
local rightDown = false
local middleDown = false
local dragPanning = false
local keysDown: { [Enum.KeyCode]: boolean } = {}
local PAN_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.W] = true,
	[Enum.KeyCode.A] = true,
	[Enum.KeyCode.S] = true,
	[Enum.KeyCode.D] = true,
}

local function camera(): Camera?
	return workspace.CurrentCamera
end

local function toWorld(p: Types.Vec3): Vector3
	return origin * Vector3.new(Units.toStuds(p.x), Units.toStuds(p.y), Units.toStuds(p.z))
end

local function applyPose()
	local cam, s = camera(), current
	if not cam or not s then
		return
	end
	local eye, look = CameraMath.pose(s)
	cam.CFrame = CFrame.lookAt(toWorld(eye), toWorld(look))
end

-- Listeners survive stop() on purpose, so a HUD or cutaway subscribed once keeps working when the
-- camera restarts. Callers unsubscribe with the function onChanged returns.
local function fire()
	for _, fn in listeners do
		local ok, err = pcall(fn)
		if not ok then
			warn("DollhouseCamera listener failed: " .. tostring(err))
		end
	end
end

local function setTarget(s: CameraMath.State)
	target = s
end

local function pan(dRight: number, dForward: number)
	local t, r = target, room
	if t and r then
		setTarget(CameraMath.pan(t, r, dRight, dForward))
	end
end

local function panPixels(dx: number, dy: number)
	local t, cam = target, camera()
	if not t or not cam then
		return
	end
	local right, fwd = CameraMath.dragToPan(t, cam.FieldOfView, cam.ViewportSize.Y, dx, dy)
	pan(right, fwd)
end

local function orbitPixels(dx: number, dy: number)
	local t = target
	if t then
		-- dragging right swings the view right, so the camera yaw decreases
		setTarget(CameraMath.orbit(t, -dx * DEG_PER_PIXEL, dy * DEG_PER_PIXEL))
	end
end

local function zoomFactor(factor: number)
	local t = target
	if t then
		setTarget(CameraMath.zoom(t, factor))
	end
end

local function step(dt: number)
	local t, c = target, current
	if not t or not c then
		return
	end
	local cam = camera()
	if cam and cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CameraType = Enum.CameraType.Scriptable -- respawn can reset it
	end
	if UserInputService:GetFocusedTextBox() == nil then
		local f, r = 0, 0
		if keysDown[Enum.KeyCode.W] then
			f += 1
		end
		if keysDown[Enum.KeyCode.S] then
			f -= 1
		end
		if keysDown[Enum.KeyCode.D] then
			r += 1
		end
		if keysDown[Enum.KeyCode.A] then
			r -= 1
		end
		if f ~= 0 or r ~= 0 then
			local len = math.sqrt(f * f + r * r)
			local speed = t.distance * KEY_SPEED * dt / len
			pan(r * speed, f * speed)
			t = target :: CameraMath.State
		end
	end
	if CameraMath.settled(c, t) then
		if c ~= t then
			current = t
			applyPose()
			fire()
		end
		return
	end
	current = CameraMath.ease(c, t, 1 - math.exp(-dt / EASE_TAU))
	applyPose()
	fire()
end

local function onInputBegan(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if PAN_KEYS[input.KeyCode] then
		keysDown[input.KeyCode] = true
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		rightDown = true
	elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
		middleDown = true
	end
end

local function onInputEnded(input: InputObject, _processed: boolean)
	keysDown[input.KeyCode] = nil
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		rightDown = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
		middleDown = false
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		if rightDown then
			orbitPixels(input.Delta.X, input.Delta.Y)
		elseif middleDown then
			panPixels(input.Delta.X, input.Delta.Y)
		end
	elseif input.UserInputType == Enum.UserInputType.MouseWheel and not processed then
		-- Position.Z is positive when the wheel rolls away from the user: zoom in
		zoomFactor(WHEEL_STEP ^ input.Position.Z)
	end
end

function DollhouseCamera.stop()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	rightDown, middleDown, dragPanning = false, false, false
	table.clear(keysDown)
	room, target, current = nil, nil, nil
end

-- origin_ is the world CFrame of room-local (0, 0) on the floor surface (the PlotOrigin attribute).
function DollhouseCamera.start(room_: Types.RoomDef, origin_: CFrame)
	DollhouseCamera.stop()
	room = room_
	origin = origin_
	local s = CameraMath.default(room_)
	target, current = s, s
	local function attachCamera()
		local cam = camera()
		if cam then
			cam.CameraType = Enum.CameraType.Scriptable
			applyPose()
		end
	end
	attachCamera()
	-- a camera that appears or is replaced later gets taken over too
	table.insert(
		connections,
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
			attachCamera()
		end)
	)
	table.insert(
		connections,
		UserInputService.WindowFocusReleased:Connect(function()
			rightDown, middleDown, dragPanning = false, false, false
			table.clear(keysDown)
		end)
	)
	table.insert(connections, RunService.RenderStepped:Connect(step))
	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	table.insert(connections, UserInputService.InputChanged:Connect(onInputChanged))
	fire()
end

-- Offered a gesture by the input router. Returns true when the camera used it.
function DollhouseCamera.handleGesture(e: Gestures.Event): boolean
	if target == nil then
		return false
	end
	if e.type == "dragStart" or e.type == "drag" then
		dragPanning = true
		panPixels(e.dx, e.dy)
		return true
	elseif e.type == "dragEnd" then
		local was = dragPanning
		dragPanning = false
		return was
	elseif e.type == "pinch" then
		if e.scale > 0 then
			zoomFactor(1 / e.scale) -- fingers apart: scale above 1, distance shrinks
		end
		return true
	elseif e.type == "orbit" then
		orbitPixels(e.dx, e.dy)
		return true
	end
	return false
end

-- dir is 1 or -1. Snaps the yaw to the next 45 + 90k degrees.
function DollhouseCamera.quarterTurn(dir: number)
	local t = target
	if t then
		setTarget(CameraMath.quarterTurn(t, dir))
	end
end

-- Returns a function that disconnects the listener. Fires after every pose change.
function DollhouseCamera.onChanged(fn: () -> ()): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	listeners[id] = fn
	return function()
		listeners[id] = nil
	end
end

-- Eye and look-at point in world space (the current, eased pose).
function DollhouseCamera.getPose(): (Vector3, Vector3)
	local s = current
	if not s then
		return Vector3.zero, Vector3.zero
	end
	local eye, look = CameraMath.pose(s)
	return toWorld(eye), toWorld(look)
end

-- x, y are screen pixels in the same space as the Gestures events (UserInputService positions,
-- GUI inset not included). Returns room-local meters on the floor, or nil if the ray misses.
function DollhouseCamera.screenToRoom(x: number, y: number): Types.Vec2?
	local cam = camera()
	if not cam or current == nil or x ~= x or y ~= y then
		return nil
	end
	local ray = cam:ScreenPointToRay(x, y)
	local o = origin:PointToObjectSpace(ray.Origin)
	local d = origin:VectorToObjectSpace(ray.Direction)
	return CameraMath.rayToFloor(
		{ x = Units.toMeters(o.X), y = Units.toMeters(o.Y), z = Units.toMeters(o.Z) },
		{ x = d.X, y = d.Y, z = d.Z }
	)
end

return DollhouseCamera
