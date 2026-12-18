--!strict
-- Dollhouse orbit camera. Touch and mouse button 1 come in through handleGesture (the client
-- input router owns them). Right-drag and middle-drag orbit, wheel zoom, WASD and arrow pan and
-- held Q or E yaw are read here. Drag amounts come from InputObject.Position differences, because
-- Delta stays 0,0 for MouseMovement while MouseBehavior is Default. The pose eases toward its target in about 0.12 s. Room-local meters convert to world
-- through the plot origin and Units.toStuds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local CameraMath = require(ReplicatedStorage.Shared.camera.CameraMath)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local Gestures = require(ReplicatedStorage.Shared.input.Gestures)

local DEG_PER_PIXEL = 0.3
local WHEEL_STEP = 0.9 -- distance factor per wheel notch
local EASE_TAU = 0.04 -- seconds; about 95 percent of the way in 0.12 s
local KEY_SPEED = 0.9 -- pan speed in meters per second for each meter of camera distance
local KEY_TURN_SPEED = 90 -- degrees per second while Q or E is held
local ORBIT_DEG_PER_SEC = 6 -- idle spin in lobby and brief
local POSE_EPS = 0.001 -- studs; a camera CFrame further from the pose than this gets reapplied

local DollhouseCamera = {}

local room: Types.ZoneDef? = nil
local panBounds: CameraMath.Bounds? = nil -- the house plus the lot margin: where the focus may go
local origin: CFrame = CFrame.new()
local target: CameraMath.State? = nil
local current: CameraMath.State? = nil
local listeners: { [number]: () -> () } = {}
local nextListenerId = 0
local connections: { RBXScriptConnection } = {}
local rightDown = false
local middleDown = false
local dragPanning = false
local lastMouse: Vector2? = nil
local keysEnabled: () -> boolean = function()
	return true
end
local orbiting = false
local controlEnabled = true
local keysDown: { [Enum.KeyCode]: boolean } = {}
local PAN_KEYS: { [Enum.KeyCode]: boolean } = {
	[Enum.KeyCode.W] = true,
	[Enum.KeyCode.A] = true,
	[Enum.KeyCode.S] = true,
	[Enum.KeyCode.D] = true,
	[Enum.KeyCode.Q] = true,
	[Enum.KeyCode.E] = true,
	[Enum.KeyCode.Up] = true,
	[Enum.KeyCode.Down] = true,
	[Enum.KeyCode.Left] = true,
	[Enum.KeyCode.Right] = true,
}

local function camera(): Camera?
	return workspace.CurrentCamera
end

local function toWorld(p: Types.Vec3): Vector3
	return origin * Vector3.new(Units.toStuds(p.x), Units.toStuds(p.y), Units.toStuds(p.z))
end

local function poseCFrame(s: CameraMath.State): CFrame
	local eye, look = CameraMath.pose(s)
	return CFrame.lookAt(toWorld(eye), toWorld(look))
end

local function applyPose()
	local cam, s = camera(), current
	if not cam or not s then
		return
	end
	cam.CFrame = poseCFrame(s)
end

-- True when something else (a character spawn, a respawn) moved the camera off our pose.
local function poseDrifted(cam: Camera, s: CameraMath.State): boolean
	local want = poseCFrame(s)
	local have = cam.CFrame
	return (have.Position - want.Position).Magnitude > POSE_EPS or have.LookVector:Dot(want.LookVector) < 0.99999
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
	local t, b = target, panBounds
	if t and b then
		setTarget(CameraMath.pan(t, b, dRight, dForward))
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
	local reapply = cam ~= nil and poseDrifted(cam, c)
	if orbiting then
		setTarget(CameraMath.orbit(t, ORBIT_DEG_PER_SEC * dt, 0))
		t = target :: CameraMath.State
	end
	if controlEnabled and UserInputService:GetFocusedTextBox() == nil then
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
		local free = keysEnabled()
		if free then
			if keysDown[Enum.KeyCode.Up] then
				f += 1
			end
			if keysDown[Enum.KeyCode.Down] then
				f -= 1
			end
			if keysDown[Enum.KeyCode.Right] then
				r += 1
			end
			if keysDown[Enum.KeyCode.Left] then
				r -= 1
			end
		end
		if f ~= 0 or r ~= 0 then
			local len = math.sqrt(f * f + r * r)
			local speed = t.distance * KEY_SPEED * dt / len
			pan(r * speed, f * speed)
			t = target :: CameraMath.State
		end
		if free then
			local turn = 0
			if keysDown[Enum.KeyCode.E] then
				turn += 1
			end
			if keysDown[Enum.KeyCode.Q] then
				turn -= 1
			end
			if turn ~= 0 then
				setTarget(CameraMath.orbit(t, turn * KEY_TURN_SPEED * dt, 0))
				t = target :: CameraMath.State
			end
		end
	end
	if CameraMath.settled(c, t) then
		if c ~= t then
			current = t
			applyPose()
			fire()
		elseif reapply then
			applyPose()
		end
		return
	end
	current = CameraMath.ease(c, t, 1 - math.exp(-dt / EASE_TAU))
	applyPose()
	fire()
end

local function onInputBegan(input: InputObject, processed: boolean)
	if processed or not controlEnabled then
		return
	end
	if PAN_KEYS[input.KeyCode] then
		keysDown[input.KeyCode] = true
	end
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		rightDown = true
		lastMouse = Vector2.new(input.Position.X, input.Position.Y)
	elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
		middleDown = true
		lastMouse = Vector2.new(input.Position.X, input.Position.Y)
	end
end

local function onInputEnded(input: InputObject, _processed: boolean)
	keysDown[input.KeyCode] = nil
	if input.UserInputType == Enum.UserInputType.MouseButton2 then
		rightDown = false
	elseif input.UserInputType == Enum.UserInputType.MouseButton3 then
		middleDown = false
	end
	if not rightDown and not middleDown then
		lastMouse = nil
	end
end

local function onInputChanged(input: InputObject, processed: boolean)
	if not controlEnabled then
		return
	end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local pos = Vector2.new(input.Position.X, input.Position.Y)
		local last = lastMouse
		lastMouse = pos
		if last and (rightDown or middleDown) then
			local d = pos - last
			orbitPixels(d.X, d.Y)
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
	lastMouse = nil
	table.clear(keysDown)
	orbiting = false
	room, panBounds, target, current = nil, nil, nil, nil
end

-- origin_ is the world CFrame of room-local (0, 0) on the floor surface (the PlotOrigin attribute).
function DollhouseCamera.start(room_: Types.ZoneDef, origin_: CFrame)
	DollhouseCamera.stop()
	room = room_
	panBounds = CameraMath.panBounds(room_.size, Zones.house.lot)
	origin = origin_
	-- frames the scope rooms; the focus can pan out to the rest of the house and the lot margin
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
			lastMouse = nil
			table.clear(keysDown)
		end)
	)
	table.insert(connections, RunService.RenderStepped:Connect(step))
	table.insert(connections, UserInputService.InputBegan:Connect(onInputBegan))
	table.insert(connections, UserInputService.InputEnded:Connect(onInputEnded))
	table.insert(connections, UserInputService.InputChanged:Connect(onInputChanged))
	fire()
end

-- The live zone changed (wall edits merged or split rooms): later focusRoom and reframe calls read
-- it. The pose stays where it is.
function DollhouseCamera.setRoom(zone: Types.ZoneDef)
	if room ~= nil then
		room = zone
	end
end

-- Eases back to the default view of the scope rooms (yaw, pitch, zoom and focus), for the start of
-- a renovate round.
function DollhouseCamera.reframe()
	local z = room
	if z then
		setTarget(CameraMath.default(z))
	end
end

-- Offered a gesture by the input router. Returns true when the camera used it.
function DollhouseCamera.handleGesture(e: Gestures.Event): boolean
	if target == nil or not controlEnabled then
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
	elseif e.type == "twist" then
		-- fingers turning clockwise on screen turn the room clockwise, as if grabbing it, which
		-- raises yaw (dragging right lowers yaw, see orbitPixels)
		local t = target
		if t then
			setTarget(CameraMath.orbit(t, e.degrees, 0))
		end
		return true
	elseif e.type == "slide" then
		-- fingers sliding right turn the room right, same sign as orbitPixels (dx right lowers yaw)
		local t = target
		if t then
			setTarget(CameraMath.orbit(t, -e.dx * DEG_PER_PIXEL, 0))
		end
		return true
	elseif e.type == "tilt" then
		local t = target
		if t then
			setTarget(CameraMath.orbit(t, 0, e.dy * DEG_PER_PIXEL))
		end
		return true
	end
	return false
end

-- Slow continuous yaw spin around the current focus (about 6 degrees per second), for lobby and
-- brief. stop() clears it, so a restarted camera starts without a spin.
function DollhouseCamera.orbit(on: boolean)
	orbiting = on
end

-- Player input (drag, pinch, wheel, keys) moves the camera only while enabled. The pose, the
-- orbit and listeners keep running when disabled. The flag survives stop() and start().
function DollhouseCamera.setControlEnabled(on: boolean)
	controlEnabled = on
	if not on then
		rightDown, middleDown, dragPanning = false, false, false
		lastMouse = nil
		table.clear(keysDown)
	end
end

-- Arrow panning and Q/E turning run only while fn returns true (placement uses those keys when
-- it is active). WASD is never gated. The default always returns true.
function DollhouseCamera.setKeysEnabled(fn: () -> boolean)
	keysEnabled = fn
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

-- Camera focus in room-local meters (the current, eased pose).
function DollhouseCamera.getFocus(): Types.Vec2
	local s = current
	if not s then
		return { x = 0, z = 0 }
	end
	return { x = s.focus.x, z = s.focus.z }
end

-- Eases to a view that fits the named room, keeping yaw and pitch. Unknown ids do nothing.
function DollhouseCamera.focusRoom(roomId: string)
	local z, t = room, target
	if not z or not t then
		return
	end
	for _, rect in z.rooms do
		if rect.id == roomId then
			setTarget(CameraMath.fitRoom(t, rect))
			return
		end
	end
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
