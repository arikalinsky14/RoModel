--!strict
-- The shot plan of one house in the showcase (phase 6 decision 7), pure. A house's slot opens with
-- a short overhead establishing shot, then the eye level walk fills the rest of the slot, so the
-- walk is time scaled to whatever the slot timings give (15 s normal, 6 s in fast rounds).
-- Also the small maths the tour camera needs: the walk seed, item footprints as obstacle rects,
-- the focus room and a frame rate independent low pass for the look direction.

local Types = require("../Types")
local CameraMath = require("../camera/CameraMath")

export type Rect = { x0: number, z0: number, x1: number, z1: number }
export type Shot = {
	stage: "establishing" | "walk",
	t: number, -- seconds into the current stage
	duration: number, -- length of the current stage
	walkDuration: number, -- length of the whole walk
}

local TourShot = {}

TourShot.ESTABLISH = 2 -- seconds of overhead shot at the start of a slot
TourShot.MIN_WALK = 2 -- the walk never gets less than this
TourShot.EYE_HEIGHT = 1.6 -- metres

-- The overhead orbit (task 16a): steeper than the dollhouse and tighter on the toured rooms, so the
-- house fills the frame and the neighbours' roofs stay out of it. Distance is DIAG_FIT times the
-- diagonal of the scope bounds, never closer than EYE_LEAVE (inside the zoom blend the camera would
-- slide down into the room) and never farther than the default view.
TourShot.OVERHEAD_PITCH = 62
TourShot.DIAG_FIT = 1.05

function TourShot.overheadState(zone: Types.ZoneDef): CameraMath.State
	local s = CameraMath.default(zone)
	local b = CameraMath.frameBounds(zone)
	local state = table.clone(s)
	state.pitch = TourShot.OVERHEAD_PITCH
	if b ~= nil then
		local diag = math.sqrt((b.x1 - b.x0) ^ 2 + (b.z1 - b.z0) ^ 2)
		state.distance =
			math.clamp(diag * TourShot.DIAG_FIT, CameraMath.EYE_LEAVE, math.max(s.distance, CameraMath.EYE_LEAVE))
	end
	return state
end

-- Seconds of establishing shot for a slot lasting `total` seconds (shorter slots shorten it).
function TourShot.establishing(total: number): number
	return math.max(0, math.min(TourShot.ESTABLISH, total - TourShot.MIN_WALK))
end

-- Where the camera is at `now` (server time) for a slot: establishing until startsAt + ESTABLISH,
-- then the walk until endsAt (and held at its end after that).
function TourShot.at(slot: Types.ShowSlot, now: number): Shot
	local total = math.max(slot.endsAt - slot.startsAt, 0)
	local est = TourShot.establishing(total)
	local walk = math.max(total - est, TourShot.MIN_WALK)
	local into = now - slot.startsAt
	if into < est then
		return { stage = "establishing", t = math.max(into, 0), duration = est, walkDuration = walk }
	end
	return { stage = "walk", t = math.min(into - est, walk), duration = walk, walkDuration = walk }
end

-- The walk clock (seconds into the walk, walk length) without a table, for per frame use.
function TourShot.walkClock(slot: Types.ShowSlot, now: number): (number, number)
	local total = math.max(slot.endsAt - slot.startsAt, 0)
	local est = TourShot.establishing(total)
	local walk = math.max(total - est, TourShot.MIN_WALK)
	return math.clamp(now - slot.startsAt - est, 0, walk), walk
end

-- Same for every viewer: the round number and the slot.
function TourShot.seed(round: number, slot: number): number
	return round * 100 + slot
end

-- Axis aligned rect of a footprint (metres, fx by fz) centred at (cx, cz) turned by yaw radians.
function TourShot.obstacle(cx: number, cz: number, fx: number, fz: number, yaw: number): Rect
	local c, s = math.abs(math.cos(yaw)), math.abs(math.sin(yaw))
	local hx = (fx * c + fz * s) / 2
	local hz = (fx * s + fz * c) / 2
	return { x0 = cx - hx, z0 = cz - hz, x1 = cx + hx, z1 = cz + hz }
end

-- The rooms the walk visits: the scope rooms, outdoor rooms (the deck) only when something stands on
-- one or its floor was renovated. `obstacles` are the item footprints (metres); `gridDepth` is where
-- the outdoor rooms begin.
function TourShot.walkRooms(
	rooms: { Types.RoomRect },
	scopeRooms: { string },
	obstacles: { Rect },
	gridDepth: number,
	deckRenovated: boolean?
): { string }
	local used = deckRenovated == true
	for _, o in obstacles do
		if math.max(o.z0, o.z1) > gridDepth then
			used = true
			break
		end
	end
	local out: { string } = {}
	for _, id in scopeRooms do
		local outdoor = false
		for _, r in rooms do
			if r.id == id and r.outdoor == true then
				outdoor = true
			end
		end
		if used or not outdoor then
			table.insert(out, id)
		end
	end
	return out
end

-- The centre of the largest indoor scope room (ties by id; the walk ends facing the house, not the deck), nil when none of them exists.
function TourShot.focusPoint(rooms: { Types.RoomRect }, scopeRooms: { string }): Types.Vec2?
	local best: Types.RoomRect? = nil
	for _, r in rooms do
		if r.outdoor ~= true and table.find(scopeRooms, r.id) then
			local b = best
			local area = r.size.x * r.size.z
			if b == nil or area > b.size.x * b.size.z or (area == b.size.x * b.size.z and r.id < b.id) then
				best = r
			end
		end
	end
	if best == nil then
		return nil
	end
	return { x = best.min.x + best.size.x / 2, z = best.min.z + best.size.z / 2 }
end

-- Moves the unit look direction (px, pz) toward (dx, dz) with time constant 1 / rate seconds.
-- Frame rate independent; a reversed target turns through the side the blend picks, never to zero.
function TourShot.smoothDir(px: number, pz: number, dx: number, dz: number, dt: number, rate: number): (number, number)
	local k = 1 - math.exp(-rate * math.max(dt, 0))
	local x, z = px + (dx - px) * k, pz + (dz - pz) * k
	local len = math.sqrt(x * x + z * z)
	if len < 1e-6 then
		return dx, dz
	end
	return x / len, z / len
end

return TourShot
