--!strict
local T = require("../T")
local CameraMath = require("../../src/shared/camera/CameraMath")
local Zones = require("../../src/shared/zones/Zones")
local TourShot = require("../../src/shared/round/TourShot")

local slot = { slot = 1, startsAt = 100, afterAt = 103, unlockAt = 105, endsAt = 115 }

return function(t: T.Api)
	t.test("establishing shot first, then the walk fills the slot", function()
		local a = TourShot.at(slot, 101)
		t.eq(a.stage, "establishing")
		t.near(a.t, 1)
		t.near(a.duration, 2)
		t.near(a.walkDuration, 13)
		local b = TourShot.at(slot, 102)
		t.eq(b.stage, "walk")
		t.near(b.t, 0)
		local c = TourShot.at(slot, 108.5)
		t.near(c.t, 6.5)
		t.near(c.duration, 13)
	end)

	t.test("before the start waits at the first frame, after the end holds the last", function()
		local a = TourShot.at(slot, 50)
		t.eq(a.stage, "establishing")
		t.near(a.t, 0)
		local b = TourShot.at(slot, 999)
		t.eq(b.stage, "walk")
		t.near(b.t, 13)
	end)

	t.test("fast slots shorten the establishing shot", function()
		local fast = { slot = 2, startsAt = 0, afterAt = 1, unlockAt = 2, endsAt = 6 }
		t.near(TourShot.at(fast, 0).duration, 2)
		t.near(TourShot.at(fast, 3).walkDuration, 4)
		local tiny = { slot = 2, startsAt = 0, afterAt = 1, unlockAt = 1, endsAt = 3 }
		t.near(TourShot.establishing(3), 1)
		t.near(TourShot.at(tiny, 2).walkDuration, 2)
		t.near(TourShot.establishing(1), 0)
	end)

	t.test("seed is the same for equal inputs and differs by slot and round", function()
		t.eq(TourShot.seed(3, 2), TourShot.seed(3, 2))
		t.ok(TourShot.seed(3, 2) ~= TourShot.seed(3, 4))
		t.ok(TourShot.seed(3, 2) ~= TourShot.seed(4, 2))
	end)

	t.test("obstacle rect swaps sides at a quarter turn", function()
		local r = TourShot.obstacle(5, 5, 2, 1, 0)
		t.near(r.x0, 4)
		t.near(r.x1, 6)
		t.near(r.z0, 4.5)
		local q = TourShot.obstacle(5, 5, 2, 1, math.pi / 2)
		t.near(q.x0, 4.5, 1e-6)
		t.near(q.z1, 6, 1e-6)
	end)

	t.test("focus is the largest scope room", function()
		local rooms = {
			{ id = "a", name = "A", min = { x = 0, z = 0 }, size = { x = 2, z = 2 } },
			{ id = "b", name = "B", min = { x = 4, z = 0 }, size = { x = 4, z = 3 } },
			{ id = "c", name = "C", min = { x = 0, z = 6 }, size = { x = 9, z = 9 } },
		}
		local f = TourShot.focusPoint(rooms, { "a", "b" })
		t.near((f :: any).x, 6)
		t.near((f :: any).z, 1.5)
		t.eq(TourShot.focusPoint(rooms, { "zz" }), nil)
	end)

	t.test("look low pass is unit length, reaches the target and never jumps", function()
		local x, z = 1, 0
		local nx, nz = TourShot.smoothDir(x, z, 0, 1, 1 / 60, 8)
		t.near(math.sqrt(nx * nx + nz * nz), 1, 1e-9)
		t.ok(nx > 0.9, "a frame moves only part way")
		for _ = 1, 120 do
			x, z = TourShot.smoothDir(x, z, 0, 1, 1 / 60, 8)
		end
		t.near(z, 1, 1e-3)
		local rx, rz = TourShot.smoothDir(1, 0, -1, 0, 1 / 60, 8)
		t.near(rx * rx + rz * rz, 1, 1e-9)
	end)

	t.test("walkClock at an infinite time gives the walk length (the path budget)", function()
		local at, walk = TourShot.walkClock(slot, math.huge)
		t.near(at, 13)
		t.near(walk, 13)
	end)

	t.test("walkRooms adds the deck only when an item stands on it", function()
		local rooms: { any } = {
			{ id = "kitchen", min = { x = 0, z = 0 }, size = { x = 1, z = 1 } },
			{ id = "deck", min = { x = 0, z = 8.55 }, size = { x = 1, z = 3 }, outdoor = true },
		}
		local scope = { "kitchen", "deck" }
		t.eq(TourShot.walkRooms(rooms, scope, {}, 8.55), { "kitchen" })
		t.eq(TourShot.walkRooms(rooms, scope, { { x0 = 1, z0 = 2, x1 = 2, z1 = 3 } }, 8.55), { "kitchen" })
		t.eq(TourShot.walkRooms(rooms, scope, { { x0 = 1, z0 = 9, x1 = 2, z1 = 9.5 } }, 8.55), { "kitchen", "deck" })
		t.eq(TourShot.walkRooms(rooms, { "kitchen" }, { { x0 = 1, z0 = 9, x1 = 2, z1 = 9.5 } }, 8.55), { "kitchen" })
		t.eq(TourShot.walkRooms(rooms, scope, {}, 8.55, true), { "kitchen", "deck" })
		t.eq(TourShot.walkRooms(rooms, scope, {}, 8.55, false), { "kitchen" })
	end)

	t.test("overhead orbit: steeper and tighter than the dollhouse, still fitting the scope rooms", function()
		for _, id in { "kitchen", "living", "bath" } do
			local zone = Zones.get(id)
			local base = CameraMath.default(zone)
			local o = TourShot.overheadState(zone)
			local b = CameraMath.frameBounds(zone) :: CameraMath.Bounds
			local diag = math.sqrt((b.x1 - b.x0) ^ 2 + (b.z1 - b.z0) ^ 2)
			t.ok(o.pitch >= 58 and o.pitch <= CameraMath.MAX_PITCH, id .. " pitch " .. o.pitch)
			t.ok(o.distance <= base.distance + 1e-9, id .. " not wider than the dollhouse frame")
			t.ok(
				o.distance >= math.min(diag * 1.0, base.distance) - 1e-9 or o.distance == CameraMath.MIN_DISTANCE,
				id .. " fits"
			)
			t.eq(CameraMath.blendWeight(o.distance), 0, id .. " overhead is outside the zoom blend")
			t.near(o.focus.x, base.focus.x)
			t.near(o.focus.z, base.focus.z)
		end
	end)
end
