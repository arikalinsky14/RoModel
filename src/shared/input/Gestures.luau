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
--   orbit {dx, dy}                   two fingers; midpoint delta since the last orbit event
--   hold {x, y}                      one finger still for the hold time
-- When one of two fingers lifts, the other is ignored until it lifts and touches again.

export type Phase = "begin" | "move" | "end"

export type Config = {
	tapMaxTime: number,
	tapMaxDistance: number,
	dragDistance: number,
	holdTime: number,
	pinchDeadZone: number, -- minimum |scale - 1| to emit pinch
	orbitDeadZone: number, -- minimum midpoint movement in px to emit orbit
}

export type Event = {
	type: string,
	x: number?,
	y: number?,
	dx: number?,
	dy: number?,
	scale: number?,
	cx: number?,
	cy: number?,
}

type Finger = {
	x: number,
	y: number,
	startX: number,
	startY: number,
	startT: number,
	live: boolean, -- false once ignored (third finger, or survivor of a pair)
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
	_lastMidX: number,
	_lastMidY: number,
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
} :: Config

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
	self._lastMidX = 0
	self._lastMidY = 0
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

local function pairMetrics(self: Gestures): (boolean, number, number, number)
	local pair = self._pair
	if not pair then
		return false, 0, 0, 0
	end
	local a, b = self._fingers[pair[1]], self._fingers[pair[2]]
	if not a or not b then
		return false, 0, 0, 0
	end
	local dx, dy = b.x - a.x, b.y - a.y
	return true, math.sqrt(dx * dx + dy * dy), (a.x + b.x) / 2, (a.y + b.y) / 2
end

local function finishOne(self: Gestures, f: Finger, x: number, y: number, t: number, out: { Event }, lifted: boolean)
	if f.dragging then
		f.dragging = false
		table.insert(out, { type = "dragEnd", x = x, y = y, dx = 0, dy = 0 })
	elseif lifted and not f.held then
		local cfg = self._config
		local dx, dy = x - f.startX, y - f.startY
		if t - f.startT < cfg.tapMaxTime and math.sqrt(dx * dx + dy * dy) < cfg.tapMaxDistance then
			table.insert(out, { type = "tap", x = x, y = y })
		end
	end
end

local function holdCheck(self: Gestures, f: Finger, t: number, out: { Event })
	if f.live and not f.dragging and not f.held and not self._pair and t - f.startT >= self._config.holdTime then
		f.held = true
		table.insert(out, { type = "hold", x = f.x, y = f.y })
	end
end

local function removeFinger(self: Gestures, id: any, x: number, y: number, t: number, out: { Event })
	local f = self._fingers[id]
	if not f then
		return
	end
	local pair = self._pair
	if pair and (pair[1] == id or pair[2] == id) then
		self._pair = nil
		self._fingers[id] = nil
		local otherId = if pair[1] == id then pair[2] else pair[1]
		local other = self._fingers[otherId]
		if other then
			other.live = false -- must lift and touch again
		end
		return
	end
	self._fingers[id] = nil
	if f.live then
		f.x, f.y = x, y
		finishOne(self, f, x, y, t, out, true)
	end
end

function Gestures.feed(self: Gestures, id: any, phase: string, x: number, y: number, t: number): { Event }
	local out: { Event } = {}
	if id == nil or not isNum(x) or not isNum(y) or not isNum(t) then
		return out
	end
	if phase ~= "begin" and phase ~= "move" and phase ~= "end" then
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
			local _, dist, mx, my = pairMetrics(self)
			self._lastDist = dist
			self._lastMidX = mx
			self._lastMidY = my
		else
			self._fingers[id] = f
		end
		return out
	end

	local f = self._fingers[id]
	if not f then
		return out
	end

	if phase == "end" then
		removeFinger(self, id, x, y, t, out)
		return out
	end

	-- move
	f.x, f.y = x, y
	if not f.live then
		return out
	end
	local pair = self._pair
	if pair then
		local okPair, dist, mx, my = pairMetrics(self)
		if okPair then
			if self._lastDist > 0 then
				local scale = dist / self._lastDist
				if math.abs(scale - 1) > cfg.pinchDeadZone then
					self._lastDist = dist
					table.insert(out, { type = "pinch", scale = scale, cx = mx, cy = my })
				end
			else
				self._lastDist = dist
			end
			local dx, dy = mx - self._lastMidX, my - self._lastMidY
			if math.sqrt(dx * dx + dy * dy) > cfg.orbitDeadZone then
				self._lastMidX, self._lastMidY = mx, my
				table.insert(out, { type = "orbit", dx = dx, dy = dy })
			end
		end
		return out
	end

	if f.dragging then
		table.insert(out, { type = "drag", x = x, y = y, dx = x - f.lastDragX, dy = y - f.lastDragY })
		f.lastDragX, f.lastDragY = x, y
		return out
	end
	local dx, dy = x - f.startX, y - f.startY
	if math.sqrt(dx * dx + dy * dy) >= cfg.dragDistance then
		f.dragging = true
		f.lastDragX, f.lastDragY = x, y
		table.insert(out, { type = "dragStart", x = x, y = y, dx = dx, dy = dy })
		return out
	end
	holdCheck(self, f, t, out)
	return out
end

-- Call every frame (or any time) so a held finger that is not moving still fires hold.
function Gestures.tick(self: Gestures, t: number): { Event }
	local out: { Event } = {}
	if not isNum(t) or self._pair then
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
end

return Gestures
