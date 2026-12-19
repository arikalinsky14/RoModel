--!strict
-- Dollhouse orbit camera. Touch and mouse button 1 come in through handleGesture (the client
-- input router owns them). Right-drag and middle-drag orbit, wheel zoom, WASD and arrow pan and
-- held Q or E yaw are read here. Drag amounts come from InputObject.Position differences, because
-- Delta stays 0,0 for MouseMovement while MouseBehavior is Default. The pose eases toward its target in about 0.12 s. Room-local meters convert to world
-- through the plot origin and Units.toStuds.
-- Entering and leaving eye mode never jumps: the camera blends from the pose it has to the live
-- pose of the new mode (PoseBlend). onEyeChanged fires when the camera gets under or out of the
-- ceiling during that move, onEyeShadeChanged already when it starts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Types = require(ReplicatedStorage.Shared.Types)
local Units = require(ReplicatedStorage.Shared.Units)
local CameraMath = require(ReplicatedStorage.Shared.camera.CameraMath)
local PoseBlend = require(ReplicatedStorage.Shared.camera.PoseBlend)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local Gestures = require(ReplicatedStorage.Shared.input.Gestures)

local DEG_PER_PIXEL = 0.3
local WHEEL_STEP = 0.9 -- distance factor per wheel notch
local EASE_TAU = 0.04 -- seconds; about 95 percent of the way in 0.12 s
local KEY_SPEED = 0.9 -- pan speed in meters per second for each meter of camera distance
local KEY_TURN_SPEED = 90 -- degrees per second while Q or E is held
local ORBIT_DEG_PER_SEC = 6 -- idle spin in lobby and brief
local EYE_DEG_PER_PIXEL = 0.25
local EYE_SPEED = 2 -- meters per second walking with the keys in eye mode
local EYE_HINT_DISTANCE = 6 -- zooming in under this inside a scope room hints at eye mode, once
local POSE_EPS = 0.001 -- studs; a camera CFrame further from the pose than this gets reapplied

local DollhouseCamera = {}

local room: Types.ZoneDef? = nil
local panBounds: CameraMath.Bounds? = nil -- the house plus the lot margin: where the focus may go
local origin: CFrame = CFrame.new()
local target: CameraMath.State? = nil
local current: CameraMath.State? = nil
-- Eye mode (phase 6 decision 4): while eyeTarget is set the camera stands inside a scope room at
-- eye height and eyeCurrent is the eased pose. target and current keep the dollhouse state it
-- left, which is not used until leaving.
local eyeTarget: CameraMath.Eye? = nil
local eyeCurrent: CameraMath.Eye? = nil
local eyeListeners: { [number]: (on: boolean) -> () } = {}
local hintListeners: { [number]: () -> () } = {}
local hinted = false
-- The running move between the two modes: from the pose on screen when it started (t 0..1).
local move: { from: PoseBlend.Pose, t: number, room: CameraMath.Bounds }? = nil
local revealed = false -- what eye listeners were last told (ceilings shown)
local shaded = false -- what shade listeners were last told (ceilings cast shadows)
local shadeListeners: { [number]: (on: boolean) -> () } = {}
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

-- The pose on screen: the mode's eased pose, blended from where a running move started.
local function shownPose(): PoseBlend.Pose?
	local e, s = eyeCurrent, current
	local live: PoseBlend.Pose
	if e then
		live = PoseBlend.ofEye(e)
	elseif s then
		live = PoseBlend.ofState(s)
	else
		return nil
	end
	local m = move
	return if m then PoseBlend.blend(m.from, live, m.t) else live
end

local function poseCFrame(p: PoseBlend.Pose): CFrame
	return CFrame.lookAt(toWorld(p), toWorld(PoseBlend.look(p)))
end

local function applyPose()
	local cam, p = camera(), shownPose()
	if cam and p then
		cam.CFrame = poseCFrame(p)
	end
end

-- True when something else (a character spawn, a respawn) moved the camera off our pose.
local function poseDrifted(cam: Camera): boolean
	local p = shownPose()
	if not p then
		return false
	end
	local want = poseCFrame(p)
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

local function tell(list: { [number]: (on: boolean) -> () }, on: boolean)
	for _, fn in list do
		local ok, err = pcall(fn, on)
		if not ok then
			warn("DollhouseCamera eye listener failed: " .. tostring(err))
		end
	end
end

-- Brings the two eye listeners in line with the pose on screen.
local function syncEye()
	local eyeMode = eyeTarget ~= nil
	local low = false
	local m, p = move, shownPose()
	if m and p then
		low = PoseBlend.low(p, m.room, Units.WALL_HEIGHT)
	end
	local show = PoseBlend.reveal(revealed, eyeMode, m ~= nil, low)
	local shade = eyeMode or show
	if shade and not shaded then
		shaded = true
		tell(shadeListeners, true)
	end
	if show ~= revealed then
		revealed = show
		tell(eyeListeners, show)
	end
	if not shade and shaded then
		shaded = false
		tell(shadeListeners, false)
	end
end

-- Ends a running move at once (stop, reframe, idle spin cut to their pose).
local function endMove()
	move = nil
	applyPose()
	syncEye()
end

-- smooth false cuts straight to the dollhouse pose.
local function leaveEye(smooth: boolean)
	local e = eyeTarget
	if not e then
		return
	end
	local from, bounds = shownPose(), e.bounds
	local back = CameraMath.leaveEye(e)
	eyeTarget, eyeCurrent = nil, nil
	target, current = back, back
	move = if smooth and from then { from = from, t = 0, room = bounds } else nil
	applyPose()
	syncEye()
	fire()
end

-- Drops into eye mode when the dollhouse zoom is under EYE_ENTER and the focus is in a scope room.
local function tryEnterEye()
	local t, z = target, room
	if eyeTarget or not t or not z then
		return
	end
	local e = CameraMath.enterEyeNear(t, z) -- the nearest scope room when the focus is outside all
	if e then
		local from = shownPose()
		eyeTarget, eyeCurrent = e, e
		move = if from then { from = from, t = 0, room = e.bounds } else nil
		applyPose()
		syncEye()
		fire()
	end
end

local function setEye(e: CameraMath.Eye)
	if CameraMath.eyeLeaves(e) then
		eyeTarget = e
		leaveEye(true)
	else
		eyeTarget = e
	end
end

local function pan(dRight: number, dForward: number)
	local e = eyeTarget
	if e then
		setEye(CameraMath.eyeMove(e, dRight, dForward))
		return
	end
	local t, b = target, panBounds
	if t and b then
		setTarget(CameraMath.pan(t, b, dRight, dForward))
	end
end

local function panPixels(dx: number, dy: number)
	local t, cam = target, camera()
	if eyeTarget then
		return
	end
	if not t or not cam then
		return
	end
	local right, fwd = CameraMath.dragToPan(t, cam.FieldOfView, cam.ViewportSize.Y, dx, dy)
	pan(right, fwd)
end

-- Eye look. grab is true for touch (the view follows the finger like grabbing the scene), false
-- for the mouse (right drag turns the head the way the mouse moves).
local function lookPixels(dx: number, dy: number, grab: boolean)
	local e = eyeTarget
	if e then
		local sign = if grab then 1 else -1
		setEye(CameraMath.eyeLook(e, sign * dx * EYE_DEG_PER_PIXEL, sign * dy * EYE_DEG_PER_PIXEL))
	end
end

local function orbitPixels(dx: number, dy: number)
	if eyeTarget then
		lookPixels(dx, dy, false)
		return
	end
	local t = target
	if t then
		-- dragging right swings the view right, so the camera yaw decreases
		setTarget(CameraMath.orbit(t, -dx * DEG_PER_PIXEL, dy * DEG_PER_PIXEL))
	end
end

-- First time eye mode is within reach: a short gentle zoom in and back (no text, hard rule 3).
-- About 0.5 m over 0.4 s, once per session. It stays above EYE_ENTER and gives way to the player.
local NUDGE_METERS = 0.5
local NUDGE_SECONDS = 0.4
local function nudge()
	local t = target
	if not t or eyeTarget then
		return
	end
	local start = t
	local inward = table.clone(t)
	inward.distance = math.max(t.distance - NUDGE_METERS, CameraMath.EYE_ENTER + 0.05)
	setTarget(inward)
	task.delay(NUDGE_SECONDS / 2, function()
		-- the player zoomed meanwhile: leave their pose alone
		if target == inward and not eyeTarget then
			setTarget(start)
		end
	end)
end

local function zoomFactor(factor: number)
	local e = eyeTarget
	if e then
		setEye(CameraMath.eyeZoom(e, factor))
		return
	end
	local t = target
	if t then
		local zoomed = CameraMath.zoom(t, factor)
		setTarget(zoomed)
		if factor < 1 and room ~= nil and CameraMath.nearestScopeRoom(room, zoomed.focus.x, zoomed.focus.z) ~= nil then
			if zoomed.distance < CameraMath.EYE_ENTER then
				-- enters from target; the move starts at the pose on screen (still easing in)
				tryEnterEye()
			elseif not hinted and zoomed.distance < EYE_HINT_DISTANCE then
				hinted = true
				nudge()
				for _, fn in hintListeners do
					fn()
				end
			end
		end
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
	local reapply = cam ~= nil and poseDrifted(cam)
	local m = move
	if m then
		-- a long frame must not skip the move
		m.t += math.min(dt, 1 / 20) / PoseBlend.SECONDS
		if m.t >= 1 then
			move = nil
		end
	end
	-- after the mode's pose eased (or stood still): draw the move and tell the listeners
	local function finish(changed: boolean)
		if changed or m ~= nil then
			applyPose()
			syncEye()
			fire()
		elseif reapply then
			applyPose()
		end
	end
	if eyeTarget then
		-- eye mode: WASD walks inside the room, Q and E turn, the pose eases like the dollhouse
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
			if keysEnabled() then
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
				pan(r * EYE_SPEED * dt / len, f * EYE_SPEED * dt / len)
			end
		end
		local et, ec = eyeTarget, eyeCurrent
		if et and ec then
			if CameraMath.eyeSettled(ec, et) then
				eyeCurrent = et
				finish(ec ~= et)
			else
				eyeCurrent = CameraMath.easeEye(ec, et, 1 - math.exp(-dt / EASE_TAU))
				finish(true)
			end
		end
		return
	end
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
		current = t
		finish(c ~= t)
		return
	end
	current = CameraMath.ease(c, t, 1 - math.exp(-dt / EASE_TAU))
	finish(true)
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
	eyeTarget, eyeCurrent, move = nil, nil, nil
	room, panBounds, target, current = nil, nil, nil, nil
	syncEye()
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
		local e = eyeTarget
		if e then
			-- walls were edited: the eye stays in its room when it still exists, else back out
			local rect: Types.RoomRect? = nil
			for _, rr in zone.rooms do
				if rr.id == e.roomId then
					rect = rr
				end
			end
			if rect and CameraMath.scopeRoomAt(zone, e.pos.x, e.pos.z) ~= nil then
				eyeTarget = CameraMath.eyeInRoom(e, rect)
			else
				leaveEye(true)
			end
		end
	end
end

-- Eases back to the default view of the scope rooms (yaw, pitch, zoom and focus), for the start of
-- a renovate round.
function DollhouseCamera.reframe()
	local z = room
	if z then
		leaveEye(false)
		endMove()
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
		if eyeTarget then
			lookPixels(e.dx, e.dy, true) -- one finger looks around
		else
			panPixels(e.dx, e.dy)
		end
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
	elseif eyeTarget then
		-- two finger twist, slide and tilt have no job in eye mode (pinch leaves, one finger looks)
		return e.type == "twist" or e.type == "slide" or e.type == "tilt"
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
	if on then
		leaveEye(false)
		endMove()
	end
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

-- True while the camera is in eye mode (from the start of the move into it).
function DollhouseCamera.isEye(): boolean
	return eyeTarget ~= nil
end

-- fn(true) when the camera gets under the ceiling on the way into eye mode, fn(false) when it gets
-- out on the way back (at once on stop, reframe and idle spin).
-- Returns a function that disconnects the listener. Survives stop() like onChanged.
function DollhouseCamera.onEyeChanged(fn: (on: boolean) -> ()): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	eyeListeners[id] = fn
	return function()
		eyeListeners[id] = nil
	end
end

-- fn(true) as soon as a move into eye mode starts, fn(false) once no ceiling is shown any more.
-- Ceilings cast shadows in between, so the lighting has settled before they are seen.
function DollhouseCamera.onEyeShadeChanged(fn: (on: boolean) -> ()): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	shadeListeners[id] = fn
	return function()
		shadeListeners[id] = nil
	end
end

-- fn() once, the first time the player zooms in toward a scope room so eye mode is close (Main
-- pulses the zoom control). Not fired again after that.
function DollhouseCamera.onEyeHint(fn: () -> ()): () -> ()
	nextListenerId += 1
	local id = nextListenerId
	hintListeners[id] = fn
	return function()
		hintListeners[id] = nil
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

-- Eye and look-at point in world space (the pose on screen).
function DollhouseCamera.getPose(): (Vector3, Vector3)
	local p = shownPose()
	if not p then
		return Vector3.zero, Vector3.zero
	end
	return toWorld(p), toWorld(PoseBlend.look(p))
end

-- Camera focus in room-local meters (the current, eased pose).
function DollhouseCamera.getFocus(): Types.Vec2
	local e = eyeCurrent
	if e then
		return { x = e.pos.x, z = e.pos.z }
	end
	local s = current
	if not s then
		return { x = 0, z = 0 }
	end
	return { x = s.focus.x, z = s.focus.z }
end

-- Eases to a view that fits the named room, keeping yaw and pitch. Unknown ids do nothing.
function DollhouseCamera.focusRoom(roomId: string)
	local z, t = room, target
	if not z or not t or eyeTarget then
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
	-- Camera:ScreenPointToRay serves both modes: in eye mode rays below the horizon hit the floor
	return CameraMath.rayToFloor(
		{ x = Units.toMeters(o.X), y = Units.toMeters(o.Y), z = Units.toMeters(o.Z) },
		{ x = d.X, y = d.Y, z = d.Z }
	)
end

return DollhouseCamera
