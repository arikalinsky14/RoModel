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
end
