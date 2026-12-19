--!strict
local T = require("../T")
local TourDoors = require("../../src/shared/round/TourDoors")

return function(t: T.Api)
	local door = { id = "dr_a", x = 5, z = 5, nx = 0, nz = 1 }

	t.test("a walk through the door swings it away from the side it comes from", function()
		local fromSouth = { { x = 5, z = 3 }, { x = 5, z = 4.4 }, { x = 5, z = 5 }, { x = 5, z = 6 } }
		-- comes from -z: the leaf goes to the +z side, a negative angle
		t.near(TourDoors.plan(fromSouth, { door }).dr_a, -TourDoors.ANGLE)
		local fromNorth = { { x = 5, z = 7 }, { x = 5, z = 5.6 }, { x = 5, z = 5 }, { x = 5, z = 4 } }
		t.near(TourDoors.plan(fromNorth, { door }).dr_a, TourDoors.ANGLE)
	end)

	t.test("a door off the route stays shut", function()
		local far = { { x = 1, z = 1 }, { x = 2, z = 1 }, { x = 3, z = 2 } }
		t.eq(TourDoors.plan(far, { door }).dr_a, nil)
		t.eq(next(TourDoors.plan({}, { door })), nil)
	end)

	t.test("a route starting beside the door counts its first side", function()
		local pts = { { x = 5.2, z = 5.5 }, { x = 6, z = 7 } }
		t.near(TourDoors.plan(pts, { door }).dr_a, TourDoors.ANGLE)
	end)

	t.test("the leaf swings to the side the walk spends less time on", function()
		-- comes from -z, passes the door and lingers on +z: the leaf goes to the -z side (positive angle)
		local lingers =
			{ { x = 5, z = 3.5 }, { x = 5, z = 5 }, { x = 5, z = 5.8 }, { x = 5.5, z = 6.5 }, { x = 6, z = 7 } }
		t.near(TourDoors.plan(lingers, { door }).dr_a, TourDoors.ANGLE)
		-- the mirror: lingers on -z, the leaf goes to +z (negative angle)
		local mirror =
			{ { x = 5, z = 6.5 }, { x = 5, z = 5 }, { x = 5, z = 4.2 }, { x = 5.5, z = 3.5 }, { x = 6, z = 3 } }
		t.near(TourDoors.plan(mirror, { door }).dr_a, -TourDoors.ANGLE)
	end)

	t.test("a leaf near the camera is hidden", function()
		t.eq(TourDoors.hides(1.0), true)
		t.eq(TourDoors.hides(TourDoors.HIDE_NEAR), true)
		t.eq(TourDoors.hides(2.5), false)
	end)
end
