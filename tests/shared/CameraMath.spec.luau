--!strict
local T = require("../T")
local CameraMath = require("../../src/shared/camera/CameraMath")
local Zones = require("../../src/shared/zones/Zones")
local Types = require("../../src/shared/Types")

-- The 1994 house: 18.3 x 8.55 m, every scope view carries the whole house with its scope rooms.
local house = Zones.house
local kitchen = Zones.get("kitchen")
local living = Zones.get("living")
local bath = Zones.get("bath")
local W, D = kitchen.size.x, kitchen.size.z
-- every room, the deck (z to 77 cells, phase 7) included: the house grid plus the deck depth
local ALL_D = 77 * 0.15
local bounds = CameraMath.panBounds(kitchen.size, nil)

local function roomOf(zone: Types.ZoneDef, id: string): Types.RoomRect
	for _, r in zone.rooms do
		if r.id == id then
			return r
		end
	end
	error("no room " .. id)
end

local function scopeBounds(zone: Types.ZoneDef): CameraMath.Bounds
	local picked: { Types.RoomRect } = {}
	for _, id in zone.scopeRooms :: { string } do
		table.insert(picked, roomOf(zone, id))
	end
	return CameraMath.boundsOf(picked) :: CameraMath.Bounds
end

local function base(): CameraMath.State
	return { yaw = 45, pitch = 50, distance = 8, focus = { x = 2.7, z = 2.1 } }
end

return function(t: T.Api)
	t.test("default stays out of the zoom blend for every scope", function()
		for _, id in Zones.ids do
			local zone = Zones.get(id)
			t.ok(CameraMath.default(zone).distance >= CameraMath.EYE_LEAVE, id)
			t.eq(CameraMath.blendWeight(CameraMath.default(zone).distance), 0, id)
		end
	end)

	t.test("ceiling fade follows the camera height against the ceiling plane", function()
		local top = 2.4
		t.eq(CameraMath.ceilingFade(5, top), 0)
		t.eq(CameraMath.ceilingFade(top, top), 0)
		t.eq(CameraMath.ceilingFade(1.6, top), 1)
		t.near(CameraMath.ceilingFade(top - CameraMath.CEILING_FADE_BAND, top), 1)
		local mid = CameraMath.ceilingFade(top - CameraMath.CEILING_FADE_BAND / 2, top)
		t.ok(mid > 0 and mid < 1)
		t.eq(CameraMath.ceilingFade(0 / 0, top), 0)
		-- zooming out of eye mode: the height only rises, so the fade only falls
		local last = 1
		for i = 0, 40 do
			local f = CameraMath.ceilingFade(1.6 + i * 0.1, top)
			t.ok(f <= last)
			last = f
		end
		t.eq(last, 0)
	end)

	t.test("default frames the scope rooms, not the whole house", function()
		for _, zone in { kitchen, living, bath } do
			local s = CameraMath.default(zone)
			local b = scopeBounds(zone)
			t.eq(s.yaw, 45)
			t.eq(s.pitch, 50)
			t.near(s.focus.x, (b.x0 + b.x1) / 2, 1e-9, zone.zoneId)
			t.near(s.focus.z, (b.z0 + b.z1) / 2, 1e-9, zone.zoneId)
			local framed = math.sqrt((b.x1 - b.x0) ^ 2 + (b.z1 - b.z0) ^ 2) * 1.25
			t.near(s.distance, math.max(framed, CameraMath.EYE_LEAVE), 1e-9, zone.zoneId)
			t.ok(s.distance >= CameraMath.MIN_DISTANCE and s.distance <= CameraMath.MAX_DISTANCE)
		end
		-- the kitchen scope is the kitchen and the dining room: x 4.5 to 14.25, z 4.35 to 8.55
		local b = scopeBounds(kitchen)
		t.near(b.x0, 30 * 0.15, 1e-9)
		t.near(b.x1, 95 * 0.15, 1e-9)
		t.near(b.z0, 29 * 0.15, 1e-9)
		t.near(b.z1, 77 * 0.15, 1e-9) -- the scope includes the deck, north of the dining room
	end)

	t.test("a zone without scope rooms frames every room", function()
		local all = table.clone(kitchen)
		all.scopeRooms = nil
		local s = CameraMath.default(all)
		t.near(s.focus.x, W / 2, 1e-9)
		t.near(s.focus.z, ALL_D / 2, 1e-9)
		t.ok(s.distance > CameraMath.default(kitchen).distance)
		-- a scope that names no room of the house falls back the same way
		local none = table.clone(kitchen)
		none.scopeRooms = { "nowhere" }
		t.eq(CameraMath.default(none).focus, s.focus)
	end)

	t.test("the whole house fits at the farthest zoom", function()
		local all = table.clone(kitchen)
		all.scopeRooms = nil
		local s = CameraMath.default(all)
		t.ok(math.sqrt(W * W + ALL_D * ALL_D) * 1.25 <= CameraMath.MAX_DISTANCE, "diagonal fits")
		t.near(s.distance, math.sqrt(W * W + ALL_D * ALL_D) * 1.25, 1e-9)
	end)

	t.test("fitRoom centres on each room and keeps yaw and pitch", function()
		local s = { yaw = 100, pitch = 33, distance = 9, focus = { x = 1, z = 1 } }
		local ktn = roomOf(kitchen, "kitchen")
		local k = CameraMath.fitRoom(s, ktn)
		t.near(k.focus.x, ktn.min.x + ktn.size.x / 2)
		t.near(k.focus.z, ktn.min.z + ktn.size.z / 2)
		t.eq(k.yaw, 100)
		t.eq(k.pitch, 33)
		t.near(k.distance, math.sqrt(ktn.size.x ^ 2 + ktn.size.z ^ 2) * 1.25, 1e-9)
		local wc = roomOf(kitchen, "closet_main")
		local d = CameraMath.fitRoom(s, wc)
		t.ok(d.distance < k.distance)
		t.eq(CameraMath.fitRoom(s, { id = "x", name = "x", min = { x = 0 / 0, z = 0 }, size = { x = 1, z = 1 } }), s)
	end)

	t.test("pan bounds: the house plus the lot margin, held inside the lot", function()
		local lot = house.lot
		local b = CameraMath.panBounds(kitchen.size, lot)
		-- the lot has 5.85 m west and 5.85 m east of the house, less than the margin; the street side
		-- (12 m of front yard) and the back yard (13.45 m) have the full margin
		t.near(b.x0, -(lot.houseX :: number))
		t.near(b.z0, -CameraMath.LOT_MARGIN)
		t.near(b.x1, lot.width - (lot.houseX :: number))
		t.near(b.z1, D + CameraMath.LOT_MARGIN)
		-- the whole house is inside
		t.ok(b.x0 <= 0 and b.z0 <= 0 and b.x1 >= W and b.z1 >= D)
		-- a small lot clips the margin: 1 m of yard on the west, 2 m in front
		local tight: Types.LotDef = { width = W + 3, depth = D + 4, frontYard = 2, houseX = 1 }
		local t2 = CameraMath.panBounds(kitchen.size, tight)
		t.near(t2.x0, -1)
		t.near(t2.z0, -2)
		t.near(t2.x1, W + 2)
		t.near(t2.z1, D + 2)
		-- no lot: one meter around the house
		local n = CameraMath.panBounds(kitchen.size, nil)
		t.near(n.x0, -1)
		t.near(n.x1, W + 1)
		t.eq(CameraMath.panBounds({ x = 0 / 0, z = 1 }, nil).x1, 6)
	end)

	t.test("from every scope view the focus pans to every corner of the house", function()
		local pb = CameraMath.panBounds(kitchen.size, house.lot)
		for _, zone in { kitchen, living, bath } do
			for _, yaw in { 0, 45, 90, 135, 180, 270 } do
				local s = CameraMath.default(zone)
				s.yaw = yaw
				-- push far in all four camera directions, as a long drag would
				local reached = { false, false, false, false }
				for i, dir in { { 1000, 0 }, { -1000, 0 }, { 0, 1000 }, { 0, -1000 } } do
					local p = CameraMath.pan(s, pb, dir[1], dir[2])
					reached[i] = p.focus.x <= 0 or p.focus.x >= W or p.focus.z <= 0 or p.focus.z >= D
					t.ok(p.focus.x >= pb.x0 and p.focus.x <= pb.x1 and p.focus.z >= pb.z0 and p.focus.z <= pb.z1)
				end
				t.ok(reached[1] and reached[2] and reached[3] and reached[4], zone.zoneId .. " yaw " .. yaw)
			end
		end
		-- a pan from the kitchen view to the far west bedroom wing (x 0 to 4.2) is possible
		local s = CameraMath.default(kitchen)
		s.yaw = 90 -- forward is +X
		local west = CameraMath.pan(s, pb, 0, -1000)
		t.near(west.focus.x, pb.x0)
		t.ok(west.focus.x < 4.2)
	end)

	t.test("orbit wraps yaw and clamps pitch", function()
		local s = CameraMath.orbit(base(), 350, 100)
		t.near(s.yaw, 35)
		t.eq(s.pitch, 75)
		s = CameraMath.orbit(base(), -100, -100)
		t.near(s.yaw, 305)
		t.eq(s.pitch, 25)
	end)

	t.test("zoom clamps", function()
		t.eq(CameraMath.zoom(base(), 0.01).distance, 3)
		t.eq(CameraMath.zoom(base(), 100).distance, 32)
		t.near(CameraMath.zoom(base(), 0.5).distance, 4)
	end)

	t.test("pan is camera relative", function()
		local s = base()
		s.yaw = 0
		local p = CameraMath.pan(s, bounds, 0, 1)
		t.near(p.focus.x, 2.7)
		t.near(p.focus.z, 3.1)
		p = CameraMath.pan(s, bounds, 1, 0)
		t.near(p.focus.x, 1.7, 1e-9, "right at yaw 0 is -X")
		t.near(p.focus.z, 2.1)
		s.yaw = 90
		p = CameraMath.pan(s, bounds, 0, 1)
		t.near(p.focus.x, 3.7, 1e-9, "forward at yaw 90 is +X")
		t.near(p.focus.z, 2.1, 1e-9)
		p = CameraMath.pan(s, bounds, 1, 0)
		t.near(p.focus.z, 3.1, 1e-9, "right at yaw 90 is +Z")
	end)

	t.test("pan clamps to the bounds", function()
		local s = base()
		s.yaw = 0
		local p = CameraMath.pan(s, bounds, 0, 100)
		t.near(p.focus.z, D + 1)
		p = CameraMath.pan(s, bounds, -100, -100)
		t.near(p.focus.x, W + 1)
		t.near(p.focus.z, -1)
		t.eq(CameraMath.pan(s, { x0 = 0 / 0, z0 = 0, x1 = 1, z1 = 1 }, 1, 1), s)
	end)

	t.test("continuous yaw wraps and keeps pitch", function()
		local s = base()
		s.yaw = 350
		local a = CameraMath.orbit(s, 20, 0)
		t.near(a.yaw, 10)
		t.near(a.pitch, s.pitch)
		local b = CameraMath.orbit(s, -400, 0)
		t.near(b.yaw, 310)
		local frame = 90 / 60
		local c = s
		for _ = 1, 60 do
			c = CameraMath.orbit(c, frame, 0)
		end
		t.near(c.yaw, 80)
	end)

	t.test("pose looks at the focus and agrees with yaw", function()
		local s = { yaw = 0, pitch = 45, distance = 10, focus = { x = 3, z = 2 } }
		local eye, target = CameraMath.pose(s)
		t.near(target.x, 3)
		t.near(target.y, 0)
		t.near(target.z, 2)
		t.near(eye.x, 3)
		t.near(eye.z, 2 - 10 * math.cos(math.rad(45)))
		t.near(eye.y, 10 * math.sin(math.rad(45)))
		-- view direction horizontal part equals forward (sin yaw, cos yaw)
		s.yaw = 90
		eye, target = CameraMath.pose(s)
		t.ok(target.x - eye.x > 0)
		t.near(target.z - eye.z, 0)
	end)

	t.test("NaN and infinity keep the old state", function()
		local s = base()
		local nan = 0 / 0
		t.eq(CameraMath.orbit(s, nan, 1), s)
		t.eq(CameraMath.orbit(s, 1, math.huge), s)
		t.eq(CameraMath.zoom(s, nan), s)
		t.eq(CameraMath.zoom(s, -1), s)
		t.eq(CameraMath.pan(s, bounds, nan, 0), s)
		t.eq(CameraMath.pan(s, bounds, 0, -math.huge), s)
		local bad = { yaw = nan, pitch = 50, distance = 8, focus = { x = 0, z = 0 } }
		t.ok(CameraMath.orbit(bad, 1, 1) == bad)
		local r, f = CameraMath.dragToPan(s, 70, 800, nan, 1)
		t.eq(r, 0)
		t.eq(f, 0)
		t.eq(CameraMath.rayToFloor({ x = nan, y = 1, z = 0 }, { x = 0, y = -1, z = 0 }), nil)
		t.eq(CameraMath.ease(s, s, nan), s)
	end)

	t.test("ease takes the short way round and settles", function()
		local a = base()
		a.yaw = 350
		local b = base()
		b.yaw = 10
		t.near(CameraMath.ease(a, b, 0.5).yaw, 0)
		t.near(CameraMath.ease(a, b, 1).yaw, 10)
		t.ok(CameraMath.settled(b, b))
		t.ok(not CameraMath.settled(a, b))
	end)

	t.test("drag maps pixels to meters", function()
		local s = base()
		s.distance = 10
		local mpp = CameraMath.metersPerPixel(10, 70, 1000)
		t.near(mpp, 2 * 10 * math.tan(math.rad(35)) / 1000)
		local right, fwd = CameraMath.dragToPan(s, 70, 1000, 100, 0)
		t.near(right, -100 * mpp)
		t.near(fwd, 0)
		right, fwd = CameraMath.dragToPan(s, 70, 1000, 0, 50)
		t.near(fwd, 50 * mpp / math.sin(math.rad(50)))
		t.eq(CameraMath.metersPerPixel(10, 70, 0), 0)
	end)

	t.test("rayToFloor", function()
		local hit = CameraMath.rayToFloor({ x = 1, y = 4, z = 1 }, { x = 1, y = -1, z = 0 })
		assert(hit, "expected a hit")
		t.near(hit.x, 5)
		t.near(hit.z, 1)
		t.eq(CameraMath.rayToFloor({ x = 0, y = 4, z = 0 }, { x = 1, y = 0, z = 0 }), nil)
		t.eq(CameraMath.rayToFloor({ x = 0, y = 4, z = 0 }, { x = 0, y = 1, z = 0 }), nil)
	end)

	local kRoom = roomOf(kitchen, (kitchen.scopeRooms :: { string })[1])
	local function centre(r: Types.RoomRect): Types.Vec2
		return { x = r.min.x + r.size.x / 2, z = r.min.z + r.size.z / 2 }
	end
	local function near(r: Types.RoomRect, distance: number): CameraMath.State
		return { yaw = 120, pitch = 40, distance = distance, focus = centre(r) }
	end

	t.test("eye: enters only under EYE_ENTER with the focus in the room", function()
		t.ok(CameraMath.enterEye(near(kRoom, CameraMath.EYE_ENTER - 0.01), kRoom) ~= nil, "just under")
		t.eq(CameraMath.enterEye(near(kRoom, CameraMath.EYE_ENTER), kRoom), nil, "at the threshold")
		t.eq(CameraMath.enterEye(near(kRoom, 10), kRoom), nil, "far")
		local out = near(kRoom, 3)
		out.focus = { x = kRoom.min.x - 2, z = kRoom.min.z - 2 }
		t.eq(CameraMath.enterEye(out, kRoom), nil, "focus outside the room")
		local nan = near(kRoom, 3)
		nan.yaw = 0 / 0
		t.eq(CameraMath.enterEye(nan, kRoom), nil, "nan state")
	end)

	t.test("eye: scope room lookup follows the scope", function()
		local c = centre(kRoom)
		local found = CameraMath.scopeRoomAt(kitchen, c.x, c.z)
		assert(found, "room expected")
		t.eq(found.id, kRoom.id)
		t.eq(CameraMath.scopeRoomAt(kitchen, -50, -50), nil)
		t.eq(CameraMath.scopeRoomAt(kitchen, 0 / 0, 1), nil)
		-- a room outside the scope is not available
		local outsideId: string? = nil
		for _, r in kitchen.rooms do
			if not table.find(kitchen.scopeRooms :: { string }, r.id) then
				outsideId = r.id
			end
		end
		if outsideId ~= nil then
			local oc = centre(roomOf(kitchen, outsideId))
			t.eq(CameraMath.scopeRoomAt(kitchen, oc.x, oc.z), nil, "out of scope")
		end
	end)

	t.test("eye: pitch clamps and yaw wraps", function()
		local e = CameraMath.enterEye(near(kRoom, 3), kRoom) :: CameraMath.Eye
		t.eq(e.pitch, 0)
		t.eq(e.yaw, 120)
		t.eq(CameraMath.eyeLook(e, 0, 500).pitch, CameraMath.EYE_MAX_PITCH)
		t.eq(CameraMath.eyeLook(e, 0, -500).pitch, CameraMath.EYE_MIN_PITCH)
		t.eq(CameraMath.eyeLook(e, 300, 0).yaw, 60)
		t.eq(CameraMath.eyeLook(e, 0 / 0, 5), e)
	end)

	t.test("eye: position stays inside the room", function()
		local e = CameraMath.enterEye(near(kRoom, 3), kRoom) :: CameraMath.Eye
		for _, d in { { 100, 0 }, { -100, 0 }, { 0, 100 }, { 0, -100 }, { 50, -50 } } do
			local m = CameraMath.eyeMove(e, d[1], d[2])
			t.ok(m.pos.x >= kRoom.min.x and m.pos.x <= kRoom.min.x + kRoom.size.x, "x inside")
			t.ok(m.pos.z >= kRoom.min.z and m.pos.z <= kRoom.min.z + kRoom.size.z, "z inside")
		end
		-- a focus right at the wall is pulled in by the margin
		local edge = near(kRoom, 3)
		edge.focus = { x = kRoom.min.x, z = kRoom.min.z }
		local at = CameraMath.enterEye(edge, kRoom) :: CameraMath.Eye
		t.near(at.pos.x, kRoom.min.x + CameraMath.EYE_MARGIN)
		t.near(at.pos.z, kRoom.min.z + CameraMath.EYE_MARGIN)
		-- forward at yaw 0 walks along +z
		local f = CameraMath.eyeMove(CameraMath.eyeLook(e, -e.yaw, 0), 0, 0.5)
		t.near(f.pos.z - e.pos.z, 0.5)
	end)

	t.test("eye: pose is at eye height and looks along yaw and pitch", function()
		local e = CameraMath.enterEye(near(kRoom, 3), kRoom) :: CameraMath.Eye
		local level = CameraMath.eyeLook(e, -e.yaw, 0)
		local eye, look = CameraMath.eyePose(level)
		t.near(eye.y, CameraMath.EYE_HEIGHT)
		t.near(look.z - eye.z, 1)
		t.near(look.y, eye.y)
		local _, up = CameraMath.eyePose(CameraMath.eyeLook(level, 0, 45))
		t.near(up.y - eye.y, math.sin(math.rad(45)))
	end)

	t.test("eye: a zoom with the focus outside the scope rooms enters the nearest room", function()
		local zone = { rooms = { kRoom }, scopeRooms = { kRoom.id } } :: any
		local s = near(kRoom, 3)
		local far: CameraMath.State =
			{ yaw = s.yaw, pitch = s.pitch, distance = 3, focus = { x = kRoom.min.x - 20, z = kRoom.min.z - 20 } }
		t.eq(CameraMath.enterEye(far, kRoom), nil)
		local e = CameraMath.enterEyeNear(far, zone)
		t.ok(e ~= nil, "enters")
		t.eq((e :: CameraMath.Eye).roomId, kRoom.id)
		t.ok((e :: CameraMath.Eye).pos.x >= kRoom.min.x, "stands inside")
		t.eq(CameraMath.enterEyeNear(near(kRoom, 5), zone), nil, "still needs the close zoom")
	end)

	t.test("eye: no flicker around 4 m", function()
		local e = CameraMath.enterEye(near(kRoom, 3.9), kRoom) :: CameraMath.Eye
		for _, f in { 1.02, 1.02, 0.98, 1.03, 0.97 } do
			e = CameraMath.eyeZoom(e, f)
			t.eq(CameraMath.eyeLeaves(e), false)
		end
		-- a leave lands above EYE_ENTER, so a small zoom in does not re-enter by itself
		local back = CameraMath.leaveEye(CameraMath.eyeZoom(e, 1.6))
		t.eq(CameraMath.enterEye(CameraMath.zoom(back, 0.95), kRoom), nil)
	end)

	t.test("eye: leaves past EYE_ENTER and returns to the dollhouse at the last yaw", function()
		local e = CameraMath.enterEye(near(kRoom, 3.5), kRoom) :: CameraMath.Eye
		t.eq(CameraMath.eyeLeaves(e), false)
		local turned = CameraMath.eyeLook(e, 30, 20)
		t.eq(CameraMath.eyeLeaves(CameraMath.eyeZoom(turned, 1 / 0.9)), false, "3.9 stays")
		t.eq(CameraMath.eyeLeaves(CameraMath.eyeZoom(turned, 1.2)), false, "4.2 stays (hysteresis)")
		local out = CameraMath.eyeZoom(turned, 2.1)
		t.eq(CameraMath.eyeLeaves(out), true, "7.35 leaves")
		local back = CameraMath.leaveEye(out)
		t.eq(back.yaw, 150)
		t.eq(back.pitch, 40, "dollhouse pitch kept")
		t.near(back.distance, out.zoom)
		t.eq(back.distance > CameraMath.EYE_ENTER, true, "leaving lands above EYE_ENTER")
		t.near(back.focus.x, out.pos.x)
		-- zooming in stops at EYE_MIN_ZOOM (nothing changes on screen under it)
		t.eq(CameraMath.eyeZoom(e, 0.01).zoom, CameraMath.EYE_MIN_ZOOM)
		t.eq(CameraMath.eyeZoom(e, -1), e)
	end)

	t.test("eye: easing and settling", function()
		local a = CameraMath.enterEye(near(kRoom, 3), kRoom) :: CameraMath.Eye
		local b = CameraMath.eyeLook(a, 90, 30)
		t.eq(CameraMath.eyeSettled(a, a), true)
		t.eq(CameraMath.eyeSettled(a, b), false)
		local mid = CameraMath.easeEye(a, b, 0.5)
		t.near(mid.pitch, 15)
		t.eq(CameraMath.eyeSettled(CameraMath.easeEye(a, b, 1), b), true)
	end)

	t.test("blend: weight is 1 at enter, 0 at leave, eased and monotonic between", function()
		t.near(CameraMath.blendWeight(CameraMath.EYE_ENTER - 1), 1)
		t.near(CameraMath.blendWeight(CameraMath.EYE_ENTER), 1)
		t.near(CameraMath.blendWeight(CameraMath.EYE_LEAVE), 0)
		t.near(CameraMath.blendWeight(CameraMath.EYE_LEAVE + 5), 0)
		t.near(CameraMath.blendWeight((CameraMath.EYE_ENTER + CameraMath.EYE_LEAVE) / 2), 0.5)
		local prev = 1
		local d = CameraMath.EYE_ENTER
		while d <= CameraMath.EYE_LEAVE do
			local w = CameraMath.blendWeight(d)
			t.ok(w <= prev + 1e-9, "monotonic at " .. d)
			prev = w
			d += 0.05
		end
		t.ok(CameraMath.EYE_LEAVE - CameraMath.EYE_ENTER >= 2.5, "a few metres of blend")
		t.eq(CameraMath.blendWeight(0 / 0), 0)
	end)

	t.test("blend: no camera jump across the enter and leave distances", function()
		local zone = Zones.get("kitchen")
		local s = near(kRoom, CameraMath.EYE_ENTER + 0.001)
		local eyeS = CameraMath.standingEye(s, zone) :: CameraMath.Eye
		-- the dollhouse side just above ENTER matches the eye pose entered just under it
		local e1, l1 = CameraMath.blendPose(s, eyeS)
		local entered = CameraMath.enterEye(near(kRoom, CameraMath.EYE_ENTER - 0.001), kRoom) :: CameraMath.Eye
		local e2, l2 = CameraMath.eyeBlendedPose(entered)
		t.ok(math.abs(e1.x - e2.x) + math.abs(e1.y - e2.y) + math.abs(e1.z - e2.z) < 0.01, "eye position")
		t.ok(math.abs(l1.x - l2.x) + math.abs(l1.y - l2.y) + math.abs(l1.z - l2.z) < 0.01, "look point")
		-- zoomed out to LEAVE the eye pose equals the dollhouse pose of the state it returns to
		local out = CameraMath.eyeZoom(entered, CameraMath.EYE_LEAVE / entered.zoom)
		local pe, pl, w = CameraMath.eyeBlendedPose(out)
		t.near(w, 0)
		local back = CameraMath.leaveEye(out)
		local be, bl = CameraMath.pose(back)
		t.ok(math.abs(pe.y - be.y) < 1e-6 and math.abs(pl.x - bl.x) < 1e-6, "leave pose")
	end)

	t.test("blend: the camera moves a little for each small zoom step across the whole blend", function()
		local zone = Zones.get("kitchen")
		local s = near(kRoom, CameraMath.EYE_LEAVE)
		local prevE = CameraMath.eyeBlendedPose(CameraMath.standingEye(s, zone) :: CameraMath.Eye)
		local biggest = 0
		local d = CameraMath.EYE_LEAVE
		while d > CameraMath.EYE_ENTER do
			d -= 0.1
			local st = near(kRoom, d)
			local e = CameraMath.blendPose(st, CameraMath.standingEye(st, zone) :: CameraMath.Eye)
			local step = math.abs(e.x - prevE.x) + math.abs(e.y - prevE.y) + math.abs(e.z - prevE.z)
			biggest = math.max(biggest, step)
			prevE = e
		end
		t.ok(biggest < 0.8, "largest step per 0.1 m of zoom " .. biggest)
	end)

	t.test("zoom steps: every notch out of eye mode moves the camera", function()
		local e = CameraMath.enterEye({
			yaw = 0,
			pitch = 40,
			distance = 3,
			focus = { x = kRoom.min.x + kRoom.size.x / 2, z = kRoom.min.z + kRoom.size.z / 2 },
		}, kRoom) :: CameraMath.Eye
		-- zooming in never goes under the zoom the pose stops changing at
		for _ = 1, 30 do
			e = CameraMath.eyeZoom(e, 0.9)
		end
		t.near(e.zoom, CameraMath.EYE_MIN_ZOOM)
		local prevEye, prevLook = CameraMath.eyeBlendedPose(e)
		local notches = 0
		while not CameraMath.eyeLeaves(e) and notches < 60 do
			e = CameraMath.eyeZoom(e, 1 / 0.9)
			notches += 1
			local eye, look = CameraMath.eyeBlendedPose(e)
			local moved = math.abs(eye.x - prevEye.x)
				+ math.abs(eye.y - prevEye.y)
				+ math.abs(eye.z - prevEye.z)
				+ math.abs(look.y - prevLook.y)
				+ math.abs(look.x - prevLook.x)
				+ math.abs(look.z - prevLook.z)
			t.ok(moved > 0.01, "notch " .. notches .. " moved " .. moved)
			prevEye, prevLook = eye, look
		end
		t.ok(notches <= 8, "eye to dollhouse takes " .. notches .. " notches")
	end)

	t.test("zoom steps: the dollhouse zoom clamps into eye entry at the floor, not under it", function()
		local e = CameraMath.enterEye({
			yaw = 0,
			pitch = 40,
			distance = CameraMath.MIN_DISTANCE,
			focus = { x = kRoom.min.x + 1, z = kRoom.min.z + 1 },
		}, kRoom) :: CameraMath.Eye
		t.near(e.zoom, CameraMath.EYE_MIN_ZOOM)
	end)

	t.test("smoothAlpha: frame rate independent and bounded", function()
		local tau = 0.17
		local one = CameraMath.smoothAlpha(1 / 30, tau)
		local half = CameraMath.smoothAlpha(1 / 60, tau)
		t.near(1 - (1 - half) * (1 - half), one)
		t.near(CameraMath.smoothAlpha(tau, tau), 1 - math.exp(-1))
		t.eq(CameraMath.smoothAlpha(0, tau), 0)
		t.eq(CameraMath.smoothAlpha(-1, tau), 0)
		t.eq(CameraMath.smoothAlpha(0.1, 0), 1)
		t.eq(CameraMath.smoothAlpha(0 / 0, tau), 0)
	end)

	t.test("smoothAlpha: a wheel notch glides, with no big first step and no stall", function()
		-- 60 fps: one notch from 10 to 9 m with a 0.17 s time constant
		local from: CameraMath.State = { yaw = 0, pitch = 40, distance = 10, focus = { x = 0, z = 0 } }
		local to = CameraMath.zoom(from, 0.9)
		local cur = from
		local steps: { number } = {}
		for _ = 1, 60 do
			local nxt = CameraMath.ease(cur, to, 0.5, CameraMath.smoothAlpha(1 / 60, 0.17))
			table.insert(steps, cur.distance - nxt.distance)
			cur = nxt
		end
		t.ok(steps[1] < 0.15, "first frame moves " .. steps[1])
		t.ok(steps[1] > 0, "first frame moves")
		t.ok(cur.distance - to.distance < 0.01, "arrives")
		for i = 2, 30 do
			t.ok(steps[i] <= steps[i - 1] + 1e-9, "never speeds up again")
			t.ok(steps[i] > 0, "no stall in the first half second")
		end
		-- the zoom ease leaves yaw on its own, faster alpha
		local turned = CameraMath.ease(from, { yaw = 90, pitch = 40, distance = 9, focus = { x = 0, z = 0 } }, 0.5, 0.1)
		t.near(turned.yaw, 45)
		t.near(turned.distance, 9.9)
	end)
end
