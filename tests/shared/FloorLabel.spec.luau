--!strict
local T = require("../T")
local FloorLabel = require("../../src/shared/camera/FloorLabel")

return function(t: T.Api)
	t.test("room centred on its own floor is 0.5, 0.5", function()
		local x, y = FloorLabel.scalePos({ x = 5, z = 3 }, { x = 4, z = 2 }, { x = 5, z = 3 })
		t.near(x, 0.5)
		t.near(y, 0.5)
	end)

	t.test("floor running under walls shifts the label inward", function()
		-- room x 0..5, floor x -0.2..5.1 (centre 2.45, width 5.3), room z 0..4, floor z -0.2..4.2
		local x, y = FloorLabel.scalePos({ x = 2.45, z = 2 }, { x = 5.3, z = 4.4 }, { x = 2.5, z = 2 })
		t.near(x, 2.7 / 5.3)
		t.near(y, 0.5)
	end)

	t.test("larger z maps to larger gui y", function()
		local _, y = FloorLabel.scalePos({ x = 0, z = 0 }, { x = 2, z = 2 }, { x = 0, z = 0.5 })
		t.near(y, 0.75)
	end)

	t.test("rotation for the default yaw", function()
		t.near(FloorLabel.rotationForYaw(45), 225)
		t.near(FloorLabel.rotationForYaw(135), 135)
		t.near(FloorLabel.rotationForYaw(300), 330)
	end)

	t.test("text width is half the room when large enough", function()
		t.near(FloorLabel.textWidth(8, 4), 4)
	end)

	t.test("text width grows for a far camera and is capped at 90 percent", function()
		-- distance 10: min height 1.25 m, width 5 m
		t.near(FloorLabel.textWidth(6, 10), 5)
		t.near(FloorLabel.textWidth(4, 10), 3.6)
	end)

	t.test("label moves toward the camera, clamped inside the room", function()
		-- yaw 0 looks along +Z, camera at -Z: label shifts to smaller z by 25 percent of depth
		local x, z = FloorLabel.nearPos({ x = 5, z = 5 }, { x = 8, z = 8 }, 0, 2, 0)
		t.near(x, 5)
		t.near(z, 3)
		-- tiny room depth: clamp keeps the text inside (half height 0.75, room half depth 1)
		local _, z2 = FloorLabel.nearPos({ x = 0, z = 0 }, { x = 8, z = 2 }, 0, 6, 0)
		t.near(z2, -0.25)
	end)

	t.test("yaw 45 shifts both axes toward the camera", function()
		local x, z = FloorLabel.nearPos({ x = 0, z = 0 }, { x = 10, z = 10 }, 45, 2, 0)
		t.ok(x < 0 and z < 0)
		t.near(x, z)
	end)
end
