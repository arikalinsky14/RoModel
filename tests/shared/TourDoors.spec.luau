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

	t.test("the leaf turns about its hinge and fades out near the camera", function()
		-- a door facing +z at (5, 5), hinge at x -0.3, swung 90 degrees
		local shut = TourDoors.leaf(5, 5, 0, -0.3, 0, 0.3, 0)
		t.near(shut.ax, 4.7)
		t.near(shut.bx, 5.3)
		local open = TourDoors.leaf(5, 5, 0, -0.3, 0, 0.3, TourDoors.ANGLE)
		t.near(open.bx, 4.7)
		t.near(open.bz, 4.4)
		t.near(TourDoors.distance(5.7, 4.7, open), 1)
		t.eq(TourDoors.fade(TourDoors.GONE), 1)
		t.eq(TourDoors.fade(TourDoors.CLEAR), 0)
		t.eq(TourDoors.fade(0), 1)
		t.eq(TourDoors.fade(5), 0)
	end)
end
