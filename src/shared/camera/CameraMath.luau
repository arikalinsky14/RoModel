--!strict
-- Pure dollhouse camera math. Room-local meters, Y up, (0, 0) at the inner floor's minimum corner.
-- No Roblox globals, so Lune tests cover it.
--
-- Conventions (agree with decision 4, rotation about +Y):
--   yaw and pitch are in degrees. Yaw 0 looks along +Z. Yaw grows by rotating the view direction
--   about +Y the same way Units/Grid rotate an item: forward = (sin yaw, cos yaw) on (x, z),
--   right = (-cos yaw, sin yaw). (Looking along +Z, the camera's right is -X.)
--   Pitch is the angle of the view above the floor plane, 90 looks straight down.
--   The camera looks at the floor point `focus`, from `distance` meters away.
--   A state is never mutated; every function returns a new state, or the same one when an input
--   is NaN or infinite.

local Types = require("../Types")

export type State = { yaw: number, pitch: number, distance: number, focus: Types.Vec2 }
-- A rectangle on the floor plane, house-local meters.
export type Bounds = { x0: number, z0: number, x1: number, z1: number }
-- Eye mode: the camera stands at pos inside room `bounds` at EYE_HEIGHT and looks along yaw and
-- pitch (degrees, positive looks up). zoom is the virtual zoom distance: zooming out past
-- EYE_ENTER leaves. returnPitch is the dollhouse pitch to go back to.
export type Eye = {
	yaw: number,
	pitch: number,
	zoom: number,
	pos: Types.Vec2,
	roomId: string,
	bounds: Bounds,
	returnPitch: number,
}

local CameraMath = {}

CameraMath.DEFAULT_YAW = 45
CameraMath.DEFAULT_PITCH = 50
CameraMath.MIN_PITCH = 25
CameraMath.MAX_PITCH = 75
CameraMath.MIN_DISTANCE = 3
-- Far enough to see the whole 1994 house (about 20 m corner to corner) from the default angle.
CameraMath.MAX_DISTANCE = 32
-- Without a lot, the focus may leave the house by this much.
CameraMath.PAN_MARGIN = 1
-- Eye mode (phase 6 decision 4): zooming in under EYE_ENTER meters inside a scope room drops the
-- camera to EYE_HEIGHT meters; pitch (degrees, positive looks up) stays within the two limits.
CameraMath.EYE_ENTER = 4
-- Leaving needs a wider zoom than entering, so a zoom hovering near EYE_ENTER cannot flicker.
-- Between EYE_ENTER and EYE_LEAVE the camera is one continuous blend from the dollhouse pose to the
-- eye pose (blendWeight), so zooming never snaps and the ceilings fade in with it (task 16a).
CameraMath.EYE_LEAVE = 7
CameraMath.EYE_HEIGHT = 1.6
CameraMath.EYE_MIN_PITCH = -60
CameraMath.EYE_MAX_PITCH = 70
-- The eye stays this far from the room's walls (less in a room too small for it).
CameraMath.EYE_MARGIN = 0.25
-- With a lot, the focus may leave the house by this much (clamped to the lot's edge).
CameraMath.LOT_MARGIN = 6

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function clamp(v: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, v))
end

local function wrap(deg: number): number
	local r = deg % 360
	if r >= 360 then
		r = 0
	end
	return r
end

local function validState(s: any): boolean
	return type(s) == "table"
		and finite(s.yaw)
		and finite(s.pitch)
		and finite(s.distance)
		and type(s.focus) == "table"
		and finite(s.focus.x)
		and finite(s.focus.z)
end

local function validBounds(b: any): boolean
	return type(b) == "table" and finite(b.x0) and finite(b.z0) and finite(b.x1) and finite(b.z1)
end

local function clampFocus(b: Bounds, x: number, z: number): Types.Vec2
	return {
		x = clamp(x, math.min(b.x0, b.x1), math.max(b.x0, b.x1)),
		z = clamp(z, math.min(b.z0, b.z1), math.max(b.z0, b.z1)),
	}
end

local function fitDistance(w: number, d: number): number
	return clamp(math.sqrt(w * w + d * d) * 1.25, CameraMath.MIN_DISTANCE, CameraMath.MAX_DISTANCE)
end

-- The bounding box of room rects, nil for none or non-finite ones.
function CameraMath.boundsOf(rects: { Types.RoomRect }): Bounds?
	local out: Bounds? = nil
	for _, r in rects do
		if finite(r.min.x) and finite(r.min.z) and finite(r.size.x) and finite(r.size.z) then
			local x1, z1 = r.min.x + r.size.x, r.min.z + r.size.z
			if out == nil then
				out = { x0 = r.min.x, z0 = r.min.z, x1 = x1, z1 = z1 }
			else
				out.x0, out.z0 = math.min(out.x0, r.min.x), math.min(out.z0, r.min.z)
				out.x1, out.z1 = math.max(out.x1, x1), math.max(out.z1, z1)
			end
		end
	end
	return out
end

-- What the dollhouse frames: the rooms of the zone's scope (zone.scopeRooms), or every room when
-- the zone has no scope or the scope names no room it has. Nil without any room.
function CameraMath.frameBounds(zone: Types.ZoneDef): Bounds?
	local list = zone.scopeRooms
	if list ~= nil then
		local set: { [string]: boolean } = {}
		for _, id in list do
			set[id] = true
		end
		local picked: { Types.RoomRect } = {}
		for _, r in zone.rooms do
			if set[r.id] then
				table.insert(picked, r)
			end
		end
		local b = CameraMath.boundsOf(picked)
		if b ~= nil then
			return b
		end
	end
	return CameraMath.boundsOf(zone.rooms)
end

-- Yaw 45, pitch 50, focus on the bounds' centre, distance that fits them.
function CameraMath.frame(b: Bounds): State
	if not validBounds(b) then
		b = { x0 = 0, z0 = 0, x1 = 5, z1 = 5 }
	end
	return {
		yaw = CameraMath.DEFAULT_YAW,
		pitch = CameraMath.DEFAULT_PITCH,
		distance = fitDistance(b.x1 - b.x0, b.z1 - b.z0),
		focus = { x = (b.x0 + b.x1) / 2, z = (b.z0 + b.z1) / 2 },
	}
end

-- Default view of a zone: frames its scope rooms (every room when it has no scope), so a kitchen
-- round opens on the kitchen and dining room, not on the whole house. Without rooms it frames
-- the zone's size box, and without a usable size a 5 m square.
function CameraMath.default(zone: Types.ZoneDef): State
	local b = CameraMath.frameBounds(zone)
	local state: State
	if b ~= nil then
		state = CameraMath.frame(b)
	else
		local w, d = zone.size.x, zone.size.z
		if not (finite(w) and finite(d)) then
			w, d = 5, 5
		end
		state = CameraMath.frame({ x0 = 0, z0 = 0, x1 = w, z1 = d })
	end
	-- never inside the zoom blend (EYE_ENTER to EYE_LEAVE): a small scope (the bath) would open
	-- with the camera already sliding toward the eye pose
	if state.distance < CameraMath.EYE_LEAVE then
		state = table.clone(state)
		state.distance = CameraMath.EYE_LEAVE
	end
	return state
end

-- Where the focus may go: the house plus LOT_MARGIN of yard on every side, held inside the lot
-- (LotDef: house cell (0, 0) at its corner, the house shifted houseX from the lot's west edge, the
-- street frontYard in front of z = 0). Without a lot, the house plus PAN_MARGIN.
function CameraMath.panBounds(size: Types.Vec2, lot: Types.LotDef?): Bounds
	local w, d = size.x, size.z
	if not (finite(w) and finite(d)) then
		w, d = 5, 5
	end
	if lot == nil or not (finite(lot.width) and finite(lot.depth) and finite(lot.frontYard)) then
		local m = CameraMath.PAN_MARGIN
		return { x0 = -m, z0 = -m, x1 = w + m, z1 = d + m }
	end
	local houseX = if finite(lot.houseX) then lot.houseX :: number else (lot.width - w) / 2
	local m = CameraMath.LOT_MARGIN
	return {
		x0 = math.max(-houseX, -m),
		z0 = math.max(-lot.frontYard, -m),
		x1 = math.min(lot.width - houseX, w + m),
		z1 = math.min(lot.depth - lot.frontYard, d + m),
	}
end

-- Focus on the bounds' centre with a distance that fits them; yaw and pitch are kept.
function CameraMath.fitBounds(s: State, b: Bounds): State
	if not (validState(s) and validBounds(b)) then
		return s
	end
	return {
		yaw = s.yaw,
		pitch = s.pitch,
		distance = fitDistance(b.x1 - b.x0, b.z1 - b.z0),
		focus = { x = (b.x0 + b.x1) / 2, z = (b.z0 + b.z1) / 2 },
	}
end

-- Focus on the room centre with a distance that fits the room; yaw and pitch are kept.
function CameraMath.fitRoom(s: State, rect: Types.RoomRect): State
	if
		not (
			validState(s)
			and type(rect) == "table"
			and type(rect.min) == "table"
			and type(rect.size) == "table"
			and finite(rect.min.x)
			and finite(rect.min.z)
			and finite(rect.size.x)
			and finite(rect.size.z)
		)
	then
		return s
	end
	return CameraMath.fitBounds(
		s,
		{ x0 = rect.min.x, z0 = rect.min.z, x1 = rect.min.x + rect.size.x, z1 = rect.min.z + rect.size.z }
	)
end

function CameraMath.orbit(s: State, dYaw: number, dPitch: number): State
	if not (validState(s) and finite(dYaw) and finite(dPitch)) then
		return s
	end
	return {
		yaw = wrap(s.yaw + dYaw),
		pitch = clamp(s.pitch + dPitch, CameraMath.MIN_PITCH, CameraMath.MAX_PITCH),
		distance = s.distance,
		focus = s.focus,
	}
end

-- factor multiplies the distance: below 1 zooms in, above 1 zooms out. Factor must be positive.
function CameraMath.zoom(s: State, factor: number): State
	if not (validState(s) and finite(factor)) or factor <= 0 then
		return s
	end
	return {
		yaw = s.yaw,
		pitch = s.pitch,
		distance = clamp(s.distance * factor, CameraMath.MIN_DISTANCE, CameraMath.MAX_DISTANCE),
		focus = s.focus,
	}
end

-- Moves the focus dRight meters along the camera's right and dForward meters along its forward,
-- on the floor plane. The focus stays inside bounds (see panBounds).
function CameraMath.pan(s: State, bounds: Bounds, dRight: number, dForward: number): State
	if not (validState(s) and validBounds(bounds) and finite(dRight) and finite(dForward)) then
		return s
	end
	local a = math.rad(s.yaw)
	local sn, cs = math.sin(a), math.cos(a)
	-- forward = (sn, cs), right = (-cs, sn)
	local x = s.focus.x + dForward * sn - dRight * cs
	local z = s.focus.z + dForward * cs + dRight * sn
	return {
		yaw = s.yaw,
		pitch = s.pitch,
		distance = s.distance,
		focus = clampFocus(bounds, x, z),
	}
end

-- Eye and look-at target in room-local meters. The target is the focus point on the floor.
function CameraMath.pose(s: State): (Types.Vec3, Types.Vec3)
	local a, p = math.rad(s.yaw), math.rad(s.pitch)
	local horizontal = s.distance * math.cos(p)
	local eye = {
		x = s.focus.x - math.sin(a) * horizontal,
		y = s.distance * math.sin(p),
		z = s.focus.z - math.cos(a) * horizontal,
	}
	return eye, { x = s.focus.x, y = 0, z = s.focus.z }
end

-- Moves `from` toward `to` by alpha (0..1). Yaw takes the short way round.
function CameraMath.ease(from: State, to: State, alpha: number, zoomAlpha: number?): State
	if not (validState(from) and validState(to) and finite(alpha)) then
		return from
	end
	local t = clamp(alpha, 0, 1)
	local dyaw = (to.yaw - from.yaw + 180) % 360 - 180
	return {
		yaw = wrap(from.yaw + dyaw * t),
		pitch = from.pitch + (to.pitch - from.pitch) * t,
		distance = from.distance
			+ (to.distance - from.distance) * (if zoomAlpha ~= nil then clamp(zoomAlpha, 0, 1) else t),
		focus = {
			x = from.focus.x + (to.focus.x - from.focus.x) * t,
			z = from.focus.z + (to.focus.z - from.focus.z) * t,
		},
	}
end

-- True when two states are close enough that easing can stop.
function CameraMath.settled(a: State, b: State): boolean
	local dyaw = math.abs((b.yaw - a.yaw + 180) % 360 - 180)
	return dyaw < 0.01
		and math.abs(b.pitch - a.pitch) < 0.01
		and math.abs(b.distance - a.distance) < 0.0005
		and math.abs(b.focus.x - a.focus.x) < 0.0005
		and math.abs(b.focus.z - a.focus.z) < 0.0005
end

-- Floor meters under one screen pixel at the focus point, for a camera with a vertical field of
-- view of fovDeg degrees on a viewport viewportHeight pixels tall. Returns 0 on bad input.
function CameraMath.metersPerPixel(distance: number, fovDeg: number, viewportHeight: number): number
	if not (finite(distance) and finite(fovDeg) and finite(viewportHeight)) then
		return 0
	end
	if distance <= 0 or viewportHeight <= 0 or fovDeg <= 0 or fovDeg >= 180 then
		return 0
	end
	return 2 * distance * math.tan(math.rad(fovDeg) / 2) / viewportHeight
end

-- Converts a drag in pixels into a pan (dRight, dForward) in meters so the floor point under the
-- finger stays under the finger: content follows the finger, so the focus moves the other way.
-- Vertical movement is stretched by 1 / sin(pitch) because the floor is foreshortened.
function CameraMath.dragToPan(
	s: State,
	fovDeg: number,
	viewportHeight: number,
	dx: number,
	dy: number
): (number, number)
	if not (validState(s) and finite(dx) and finite(dy)) then
		return 0, 0
	end
	local mpp = CameraMath.metersPerPixel(s.distance, fovDeg, viewportHeight)
	local sinP = math.max(math.sin(math.rad(s.pitch)), 0.2)
	return -dx * mpp, dy * mpp / sinP
end

-- Intersects a ray (room-local meters) with the floor plane y = 0. Nil if it points level or up,
-- or the input is not finite.
function CameraMath.rayToFloor(origin: Types.Vec3, dir: Types.Vec3): Types.Vec2?
	if not (finite(origin.x) and finite(origin.y) and finite(origin.z)) then
		return nil
	end
	if not (finite(dir.x) and finite(dir.y) and finite(dir.z)) then
		return nil
	end
	if dir.y >= -1e-6 then
		return nil
	end
	local t = -origin.y / dir.y
	if t < 0 then
		return nil
	end
	return { x = origin.x + dir.x * t, z = origin.z + dir.z * t }
end

-- Eye mode ----------------------------------------------------------------------------------

local function inside(r: Types.RoomRect, x: number, z: number): boolean
	return x >= r.min.x and x <= r.min.x + r.size.x and z >= r.min.z and z <= r.min.z + r.size.z
end

-- The scope room (zone.scopeRooms; every room when the zone has no scope) whose rect holds the
-- floor point, nil when none does or the point is not finite.
function CameraMath.scopeRoomAt(zone: Types.ZoneDef, x: number, z: number): Types.RoomRect?
	if not (finite(x) and finite(z)) then
		return nil
	end
	local list = zone.scopeRooms
	local set: { [string]: boolean }? = nil
	if list ~= nil then
		set = {}
		for _, id in list do
			(set :: { [string]: boolean })[id] = true
		end
	end
	for _, r in zone.rooms do
		if (set == nil or set[r.id]) and inside(r, x, z) then
			return r
		end
	end
	return nil
end

-- The scope room nearest to the floor point (the one holding it when there is one), nil when the
-- zone has no scope room or the point is not finite.
function CameraMath.nearestScopeRoom(zone: Types.ZoneDef, x: number, z: number): Types.RoomRect?
	if not (finite(x) and finite(z)) then
		return nil
	end
	local held = CameraMath.scopeRoomAt(zone, x, z)
	if held then
		return held
	end
	local set: { [string]: boolean }? = nil
	if zone.scopeRooms ~= nil then
		set = {}
		for _, id in zone.scopeRooms do
			(set :: { [string]: boolean })[id] = true
		end
	end
	local best: Types.RoomRect? = nil
	local bestD = math.huge
	for _, r in zone.rooms do
		if set == nil or set[r.id] then
			local dx = math.max(r.min.x - x, 0, x - (r.min.x + r.size.x))
			local dz = math.max(r.min.z - z, 0, z - (r.min.z + r.size.z))
			local d = dx * dx + dz * dz
			if d < bestD then
				best, bestD = r, d
			end
		end
	end
	return best
end

local function eyeBounds(r: Types.RoomRect): Bounds
	local mx = math.min(CameraMath.EYE_MARGIN, r.size.x / 2)
	local mz = math.min(CameraMath.EYE_MARGIN, r.size.z / 2)
	return { x0 = r.min.x + mx, z0 = r.min.z + mz, x1 = r.min.x + r.size.x - mx, z1 = r.min.z + r.size.z - mz }
end

-- How far the camera has moved from the dollhouse pose to the eye pose at a zoom distance: 1 at or
-- under EYE_ENTER, 0 at or over EYE_LEAVE, an eased ramp (smoothstep) between, so both ends are flat.
function CameraMath.blendWeight(distance: number): number
	if not finite(distance) then
		return 0
	end
	local x = clamp((CameraMath.EYE_LEAVE - distance) / (CameraMath.EYE_LEAVE - CameraMath.EYE_ENTER), 0, 1)
	return x * x * (3 - 2 * x)
end

-- How far the ceilings show for a camera at height `y` (metres) under a ceiling plane at `ceilingY`
-- (task 16a round 2): 0 while the camera is at or above the plane (it would see slab tops), rising
-- to 1 once it is CEILING_FADE_BAND under it. Eye height 1.6 under the 2.4 m ceiling is fully in.
CameraMath.CEILING_FADE_BAND = 0.3
function CameraMath.ceilingFade(y: number, ceilingY: number): number
	if not finite(y) or not finite(ceilingY) then
		return 0
	end
	return clamp((ceilingY - y) / CameraMath.CEILING_FADE_BAND, 0, 1)
end

-- Fraction of the way a value moves toward its target in dt seconds for a smoothing time constant
-- tau (exponential smoothing, the discrete form of a critically damped follow). Frame rate
-- independent: two steps of dt/2 reach the same place as one step of dt. 0 when dt or tau is bad.
function CameraMath.smoothAlpha(dt: number, tau: number): number
	if not (finite(dt) and finite(tau)) or dt <= 0 then
		return 0
	end
	if tau <= 0 then
		return 1
	end
	return 1 - math.exp(-dt / tau)
end

-- The smallest eye zoom. Under EYE_ENTER the pose is the pure eye pose (blendWeight 1), so a zoom
-- below it would show nothing and eat wheel notches when zooming back out.
CameraMath.EYE_MIN_ZOOM = CameraMath.EYE_ENTER

local function lerpVec(a: Types.Vec3, b: Types.Vec3, w: number): Types.Vec3
	return { x = a.x + (b.x - a.x) * w, y = a.y + (b.y - a.y) * w, z = a.z + (b.z - a.z) * w }
end

-- The pose a dollhouse state `s` shows when `eye` is where it would stand: the dollhouse pose slid
-- toward the eye pose by blendWeight(s.distance). Returns eye, look and the weight.
function CameraMath.blendPose(s: State, eye: Eye): (Types.Vec3, Types.Vec3, number)
	local de, dl = CameraMath.pose(s)
	local w = CameraMath.blendWeight(s.distance)
	if w <= 0 then
		return de, dl, 0
	end
	local ee, el = CameraMath.eyePose(eye)
	return lerpVec(de, ee, w), lerpVec(dl, el, w), w
end

-- Eye state a dollhouse state would stand at (nearest scope room, nearest spot inside it), at any
-- zoom distance. nil with no scope room or a bad state.
function CameraMath.standingEye(s: State, zone: Types.ZoneDef): Eye?
	if not validState(s) then
		return nil
	end
	local rect = CameraMath.nearestScopeRoom(zone, s.focus.x, s.focus.z)
	if rect == nil then
		return nil
	end
	local b = eyeBounds(rect)
	local f = clampFocus(b, s.focus.x, s.focus.z)
	return {
		yaw = s.yaw,
		pitch = 0,
		zoom = s.distance,
		pos = f,
		roomId = rect.id,
		bounds = b,
		returnPitch = s.pitch,
	}
end

-- Pose while in eye mode at any eye zoom: under EYE_ENTER it is the eye pose, above it the camera
-- lifts toward the dollhouse pose it returns to. Pose at EYE_LEAVE equals leaveEye's state.
function CameraMath.eyeBlendedPose(e: Eye): (Types.Vec3, Types.Vec3, number)
	local back: State = {
		yaw = e.yaw,
		pitch = e.returnPitch,
		distance = e.zoom,
		focus = { x = e.pos.x, z = e.pos.z },
	}
	return CameraMath.blendPose(back, e)
end

-- Eye state for entering `rect` from the dollhouse state s: nil unless the zoom distance is under
-- EYE_ENTER and the focus is inside the rect. Keeps the yaw, looks level, stands at the focus.
function CameraMath.enterEye(s: State, rect: Types.RoomRect): Eye?
	if not validState(s) or s.distance >= CameraMath.EYE_ENTER or not inside(rect, s.focus.x, s.focus.z) then
		return nil
	end
	local b = eyeBounds(rect)
	return {
		yaw = s.yaw,
		pitch = 0,
		zoom = math.max(s.distance, CameraMath.EYE_MIN_ZOOM),
		pos = clampFocus(b, s.focus.x, s.focus.z),
		roomId = rect.id,
		bounds = b,
		returnPitch = s.pitch,
	}
end

-- enterEye for a dollhouse zoom whose focus may sit outside every scope room (the focus pans
-- freely): the nearest scope room is used and the standing point is the nearest spot inside it.
function CameraMath.enterEyeNear(s: State, zone: Types.ZoneDef): Eye?
	if not validState(s) then
		return nil
	end
	local rect = CameraMath.nearestScopeRoom(zone, s.focus.x, s.focus.z)
	if rect == nil then
		return nil
	end
	local b = eyeBounds(rect)
	local f = clampFocus(b, s.focus.x, s.focus.z)
	local moved: State = { yaw = s.yaw, pitch = s.pitch, distance = s.distance, focus = { x = f.x, z = f.z } }
	return CameraMath.enterEye(moved, rect)
end

-- Turns the view; pitch stays within EYE_MIN_PITCH..EYE_MAX_PITCH.
function CameraMath.eyeLook(e: Eye, dYaw: number, dPitch: number): Eye
	if not (finite(dYaw) and finite(dPitch)) then
		return e
	end
	local out = table.clone(e)
	out.yaw = wrap(e.yaw + dYaw)
	out.pitch = clamp(e.pitch + dPitch, CameraMath.EYE_MIN_PITCH, CameraMath.EYE_MAX_PITCH)
	return out
end

-- Walks dRight and dForward meters on the floor; the position stays inside the room.
function CameraMath.eyeMove(e: Eye, dRight: number, dForward: number): Eye
	if not (finite(dRight) and finite(dForward)) then
		return e
	end
	local a = math.rad(e.yaw)
	local sn, cs = math.sin(a), math.cos(a)
	local out = table.clone(e)
	out.pos = clampFocus(e.bounds, e.pos.x + dForward * sn - dRight * cs, e.pos.z + dForward * cs + dRight * sn)
	return out
end

-- Zoom in eye mode: below 1 zooms in (down to EYE_MIN_ZOOM), above 1 out. See eyeLeaves.
function CameraMath.eyeZoom(e: Eye, factor: number): Eye
	if not finite(factor) or factor <= 0 then
		return e
	end
	local out = table.clone(e)
	out.zoom = clamp(e.zoom * factor, CameraMath.EYE_MIN_ZOOM, CameraMath.MAX_DISTANCE)
	return out
end

-- True once the zoom went out past EYE_LEAVE (enter is under EYE_ENTER: the gap is the hysteresis).
function CameraMath.eyeLeaves(e: Eye): boolean
	return e.zoom > CameraMath.EYE_LEAVE
end

-- The dollhouse state to return to: the last yaw, the pitch from before, standing point as focus.
function CameraMath.leaveEye(e: Eye): State
	return {
		yaw = e.yaw,
		pitch = e.returnPitch,
		-- never under EYE_ENTER, or the next zoom step would drop straight back into the eye
		distance = clamp(math.max(e.zoom, CameraMath.EYE_LEAVE), CameraMath.MIN_DISTANCE, CameraMath.MAX_DISTANCE),
		focus = { x = e.pos.x, z = e.pos.z },
	}
end

-- The same eye in a (possibly rebuilt) room rect: position re-clamped.
function CameraMath.eyeInRoom(e: Eye, rect: Types.RoomRect): Eye
	local out = table.clone(e)
	out.bounds = eyeBounds(rect)
	out.pos = clampFocus(out.bounds, e.pos.x, e.pos.z)
	return out
end

-- Eye position and look-at point in room-local meters (the look point is 1 m ahead).
function CameraMath.eyePose(e: Eye): (Types.Vec3, Types.Vec3)
	local a, p = math.rad(e.yaw), math.rad(e.pitch)
	local eye = { x = e.pos.x, y = CameraMath.EYE_HEIGHT, z = e.pos.z }
	return eye,
		{
			x = eye.x + math.sin(a) * math.cos(p),
			y = eye.y + math.sin(p),
			z = eye.z + math.cos(a) * math.cos(p),
		}
end

function CameraMath.easeEye(from: Eye, to: Eye, alpha: number, zoomAlpha: number?): Eye
	if not finite(alpha) then
		return from
	end
	local t = clamp(alpha, 0, 1)
	local dyaw = (to.yaw - from.yaw + 180) % 360 - 180
	local out = table.clone(to)
	out.yaw = wrap(from.yaw + dyaw * t)
	out.pitch = from.pitch + (to.pitch - from.pitch) * t
	out.zoom = from.zoom + (to.zoom - from.zoom) * (if zoomAlpha ~= nil then clamp(zoomAlpha, 0, 1) else t)
	out.pos = {
		x = from.pos.x + (to.pos.x - from.pos.x) * t,
		z = from.pos.z + (to.pos.z - from.pos.z) * t,
	}
	return out
end

function CameraMath.eyeSettled(a: Eye, b: Eye): boolean
	local dyaw = math.abs((b.yaw - a.yaw + 180) % 360 - 180)
	return dyaw < 0.01
		and math.abs(b.pitch - a.pitch) < 0.01
		and math.abs(b.zoom - a.zoom) < 0.0005
		and math.abs(b.pos.x - a.pos.x) < 0.0005
		and math.abs(b.pos.z - a.pos.z) < 0.0005
end

return CameraMath
