--!strict
-- Pure gesture recognizer. Fed by touch and by mouse (the client maps mouse button 1 to one
-- finger id). No Roblox globals, so Lune tests cover it.
--
-- Events (all tables have a `type` field):
--   tap {x, y}                       one finger, short and nearly still
--   dragStart {x, y, dx, dy}         one finger past the drag distance; dx, dy are the movement since begin
--   drag {x, y, dx, dy}              dx, dy since the previous drag event
--   dragEnd {x, y, dx, dy}           finger lifted or a second finger cancelled it; dx, dy are 0
--   pinch {scale, cx, cy}            two fingers; scale is the distance ratio since the last pinch event
--   twist {degrees}                  two fingers; change in the angle of the line between them since the
--                                    last twist event, wrapped to -180..180; positive is clockwise on screen
--   tilt {dy}                        two fingers; midpoint vertical movement in px since the last tilt event
--   slide {dx}                       two fingers; midpoint horizontal movement in px since the last slide event
--   hold {x, y}                      one finger still for the hold time
-- Two-finger axis lock: from the moment a pair forms, |twist arc| (radians times half the finger
-- distance, in px), |pinch distance change|, |midpoint dx| and |midpoint dy| accumulate. Nothing is
-- emitted until their sum passes lockDistance; then the largest wins and locks until the pair
-- breaks. A twist or pinch lock allows both twist and pinch; slide and tilt locks emit only
-- themselves. Each event keeps its own dead zone.
-- Two-finger moves only record positions. Pinch, twist, tilt and slide come from tick(t), at most once per
-- tick and only if a pair finger moved since the last one, so consumers MUST call tick every
-- frame (RenderStepped). One-finger events come from feed.
-- When one of two fingers lifts, the survivor never taps or holds; it may start a new drag once
-- it moves past the drag distance from where it was when the other finger lifted.
-- Phase "cancel" closes a finger with no tap (a drag gets dragEnd at its last position).

export type Phase = "begin" | "move" | "end" | "cancel"

export type Config = {
	tapMaxTime: number,
	tapMaxDistance: number,
	dragDistance: number,
	holdTime: number,
	pinchDeadZone: number, -- minimum |scale - 1| to emit pinch
	orbitDeadZone: number, -- minimum midpoint vertical movement in px to emit tilt
	twistDeadZone: number, -- minimum twist in degrees to emit twist
	lockDistance: number, -- combined two-finger movement in px before an axis locks
}

export type Event =
	{ type: "tap", x: number, y: number }
	| { type: "dragStart", x: number, y: number, dx: number, dy: number }
	| { type: "drag", x: number, y: number, dx: number, dy: number }
	| { type: "dragEnd", x: number, y: number, dx: number, dy: number }
	| { type: "pinch", scale: number, cx: number, cy: number }
	| { type: "twist", degrees: number }
	| { type: "tilt", dy: number }
	| { type: "slide", dx: number }
	| { type: "hold", x: number, y: number }

type Finger = {
	x: number,
	y: number,
	startX: number,
	startY: number,
	startT: number,
	live: boolean, -- false once ignored (third finger, or survivor of a pair)
	survivor: boolean, -- ignored survivor that may start a drag
	dragging: boolean,
	held: boolean,
	lastDragX: number,
	lastDragY: number,
}

export type Gestures = {
	feed: (self: Gestures, id: any, phase: string, x: number, y: number, t: number) -> { Event },
	tick: (self: Gestures, t: number) -> { Event },
	reset: (self: Gestures) -> (),
	_config: Config,
	_fingers: { [any]: Finger },
	_pair: { any }?,
	_lastDist: number,
	_lastAngle: number,
	_lastMidY: number,
	_lastMidX: number,
	_prevDist: number,
	_prevAngle: number,
	_prevMidX: number,
	_prevMidY: number,
	_accTwist: number,
	_accPinch: number,
	_accDx: number,
	_accDy: number,
	_lock: string?, -- "twist" | "pinch" | "tilt" | "slide" once locked
	_pairDirty: boolean,
}

local Gestures = {}
Gestures.__index = Gestures

Gestures.defaults = {
	tapMaxTime = 0.25,
	tapMaxDistance = 10,
	dragDistance = 10,
	holdTime = 0.4,
	pinchDeadZone = 0.002,
	orbitDeadZone = 0.5,
	twistDeadZone = 0.5,
	lockDistance = 15,
} :: Config

local function push(out: { Event }, e: Event)
	table.insert(out, e)
end

local function isNum(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

function Gestures.new(config: { [string]: number }?): Gestures
	local cfg: any = table.clone(Gestures.defaults)
	if config then
		for k, v in config do
			if cfg[k] ~= nil and isNum(v) then
				cfg[k] = v
			end
		end
	end
	local self: any = setmetatable({}, Gestures)
	self._config = cfg
	self._fingers = {}
	self._pair = nil
	self._lastDist = 0
	self._lastAngle = 0
	self._lastMidY = 0
	self._lastMidX = 0
	self._prevDist, self._prevAngle, self._prevMidX, self._prevMidY = 0, 0, 0, 0
	self._accTwist, self._accPinch, self._accDx, self._accDy = 0, 0, 0, 0
	self._lock = nil
	self._pairDirty = false
	return self :: Gestures
end

local function liveCount(self: Gestures): number
	local n = 0
	for _, f in self._fingers do
		if f.live then
			n += 1
		end
	end
	return n
end

local function onlyLive(self: Gestures): (any, Finger?)
	for id, f in self._fingers do
		if f.live then
			return id, f
		end
	end
	return nil, nil
end

-- Returns ok, distance, midX, midY, angle (degrees, atan2 of the a to b line in screen space,
-- so a clockwise turn on screen increases it).
local function pairMetrics(self: Gestures): (boolean, number, number, number, number)
	local pair = self._pair
	if not pair then
		return false, 0, 0, 0, 0
	end
	local a, b = self._fingers[pair[1]], self._fingers[pair[2]]
	if not a or not b then
		return false, 0, 0, 0, 0
	end
	local dx, dy = b.x - a.x, b.y - a.y
	return true, math.sqrt(dx * dx + dy * dy), (a.x + b.x) / 2, (a.y + b.y) / 2, math.deg(math.atan2(dy, dx))
end

local function finishOne(self: Gestures, f: Finger, x: number, y: number, t: number, out: { Event }, lifted: boolean)
	if f.dragging then
		f.dragging = false
		push(out, { type = "dragEnd", x = x, y = y, dx = 0, dy = 0 })
	elseif lifted and not f.held then
		local cfg = self._config
		local dx, dy = x - f.startX, y - f.startY
		if t - f.startT < cfg.tapMaxTime and math.sqrt(dx * dx + dy * dy) < cfg.tapMaxDistance then
			push(out, { type = "tap", x = x, y = y })
		end
	end
end

local function holdCheck(self: Gestures, f: Finger, t: number, out: { Event })
	if f.live and not f.dragging and not f.held and not self._pair and t - f.startT >= self._config.holdTime then
		f.held = true
		push(out, { type = "hold", x = f.x, y = f.y })
	end
end

local function removeFinger(
	self: Gestures,
	id: any,
	x: number,
	y: number,
	t: number,
	out: { Event },
	cancelled: boolean?
)
	local f = self._fingers[id]
	if not f then
		return
	end
	local pair = self._pair
	if pair and (pair[1] == id or pair[2] == id) then
		self._pair = nil
		self._lock = nil
		self._fingers[id] = nil
		local otherId = if pair[1] == id then pair[2] else pair[1]
		local other = self._fingers[otherId]
		if other then
			other.live = false
			other.survivor = true
			other.startX, other.startY = other.x, other.y
			other.held = true
		end
		return
	end
	self._fingers[id] = nil
	if f.live then
		if cancelled then
			finishOne(self, f, f.x, f.y, t, out, false)
		else
			f.x, f.y = x, y
			finishOne(self, f, x, y, t, out, true)
		end
	end
end

function Gestures.feed(self: Gestures, id: any, phase: string, x: number, y: number, t: number): { Event }
	local out: { Event } = {}
	if id == nil or id ~= id or not isNum(x) or not isNum(y) or not isNum(t) then
		return out
	end
	if phase ~= "begin" and phase ~= "move" and phase ~= "end" and phase ~= "cancel" then
		return out
	end
	local cfg = self._config

	if phase == "begin" then
		if self._fingers[id] then
			-- A lost "end": close the old touch first.
			removeFinger(self, id, x, y, t, out)
		end
		local n = liveCount(self)
		local f: Finger = {
			x = x,
			y = y,
			startX = x,
			startY = y,
			startT = t,
			live = n < 2,
			survivor = false,
			dragging = false,
			held = false,
			lastDragX = x,
			lastDragY = y,
		}
		if n == 1 then
			local firstId, first = onlyLive(self)
			if first then
				finishOne(self, first, first.x, first.y, t, out, false)
				first.held = true -- no hold or tap from the first finger any more
				self._pair = { firstId, id }
			end
			self._fingers[id] = f
			local _, dist, mx, my, angle = pairMetrics(self)
			self._pairDirty = false
			self._lastDist = dist
			self._lastAngle = angle
			self._lastMidY = my
			self._lastMidX = mx
			self._prevDist, self._prevAngle, self._prevMidX, self._prevMidY = dist, angle, mx, my
			self._accTwist, self._accPinch, self._accDx, self._accDy = 0, 0, 0, 0
			self._lock = nil
		else
			self._fingers[id] = f
		end
		return out
	end

	local f = self._fingers[id]
	if not f then
		return out
	end

	if phase == "end" or phase == "cancel" then
		removeFinger(self, id, x, y, t, out, phase == "cancel")
		return out
	end

	-- move
	f.x, f.y = x, y
	if not f.live then
		if f.survivor then
			local sdx, sdy = x - f.startX, y - f.startY
			if math.sqrt(sdx * sdx + sdy * sdy) >= cfg.dragDistance then
				f.survivor = false
				f.live = true
				f.dragging = true
				f.lastDragX, f.lastDragY = x, y
				push(out, { type = "dragStart", x = x, y = y, dx = sdx, dy = sdy })
			end
		end
		return out
	end
	local pair = self._pair
	if pair then
		self._pairDirty = true
		return out
	end
	if f.dragging then
		push(out, { type = "drag", x = x, y = y, dx = x - f.lastDragX, dy = y - f.lastDragY })
		f.lastDragX, f.lastDragY = x, y
		return out
	end
	local dx, dy = x - f.startX, y - f.startY
	if math.sqrt(dx * dx + dy * dy) >= cfg.dragDistance then
		f.dragging = true
		f.lastDragX, f.lastDragY = x, y
		push(out, { type = "dragStart", x = x, y = y, dx = dx, dy = dy })
		return out
	end
	holdCheck(self, f, t, out)
	return out
end

-- Call every frame (or any time) so a held finger that is not moving still fires hold.
function Gestures.tick(self: Gestures, t: number): { Event }
	local out: { Event } = {}
	if not isNum(t) then
		return out
	end
	if self._pair then
		if self._pairDirty then
			self._pairDirty = false
			local cfg = self._config
			local okPair, dist, mx, my, angle = pairMetrics(self)
			if okPair then
				if self._lock == nil then
					local turn = (angle - self._prevAngle + 180) % 360 - 180
					self._accTwist += math.abs(math.rad(turn)) * (dist + self._prevDist) / 4
					self._accPinch += math.abs(dist - self._prevDist)
					self._accDx += math.abs(mx - self._prevMidX)
					self._accDy += math.abs(my - self._prevMidY)
					self._prevDist, self._prevAngle, self._prevMidX, self._prevMidY = dist, angle, mx, my
					local sum = self._accTwist + self._accPinch + self._accDx + self._accDy
					if sum <= cfg.lockDistance then
						return out
					end
					local best, bestV = "twist", self._accTwist
					if self._accPinch > bestV then
						best, bestV = "pinch", self._accPinch
					end
					if self._accDy > bestV then
						best, bestV = "tilt", self._accDy
					end
					if self._accDx > bestV then
						best, bestV = "slide", self._accDx
					end
					self._lock = best
				end
				local lock = self._lock
				if lock == "twist" or lock == "pinch" then
					if dist > 1e-3 then
						if self._lastDist > 1e-3 then
							local scale = dist / self._lastDist
							if math.abs(scale - 1) > cfg.pinchDeadZone then
								self._lastDist = dist
								push(out, { type = "pinch", scale = scale, cx = mx, cy = my })
							end
						else
							self._lastDist = dist
						end
						local turn = (angle - self._lastAngle + 180) % 360 - 180
						if math.abs(turn) > cfg.twistDeadZone then
							self._lastAngle = angle
							push(out, { type = "twist", degrees = turn })
						end
					end
				elseif lock == "tilt" then
					local dy = my - self._lastMidY
					if math.abs(dy) > cfg.orbitDeadZone then
						self._lastMidY = my
						push(out, { type = "tilt", dy = dy })
					end
				elseif lock == "slide" then
					local dx = mx - self._lastMidX
					if math.abs(dx) > cfg.orbitDeadZone then
						self._lastMidX = mx
						push(out, { type = "slide", dx = dx })
					end
				end
			end
		end
		return out
	end
	local _, f = onlyLive(self)
	if f then
		holdCheck(self, f, t, out)
	end
	return out
end

function Gestures.reset(self: Gestures)
	self._fingers = {}
	self._pair = nil
	self._lock = nil
	self._pairDirty = false
end

return Gestures
