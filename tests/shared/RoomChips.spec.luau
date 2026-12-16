--!strict
local T = require("../T")
local RoomChips = require("../../src/shared/ui/RoomChips")

local rooms = {
	{ id = "kitchen", name = "Kitchen", min = { x = 0, z = 0 }, size = { x = 4, z = 3 } },
	{ id = "dining", name = "Dining", min = { x = 4, z = 0 }, size = { x = 3, z = 3 } },
}

return function(t: T.Api)
	t.test("focus inside a room", function()
		t.eq(RoomChips.focusedRoom(rooms, { x = 1, z = 1 }), "kitchen")
		t.eq(RoomChips.focusedRoom(rooms, { x = 5.5, z = 2 }), "dining")
	end)
	t.test("focus outside picks the nearest room", function()
		t.eq(RoomChips.focusedRoom(rooms, { x = -3, z = 1 }), "kitchen")
		t.eq(RoomChips.focusedRoom(rooms, { x = 20, z = 9 }), "dining")
	end)
	t.test("shared edge goes to the first room, no rooms gives nil", function()
		t.eq(RoomChips.focusedRoom(rooms, { x = 4, z = 1 }), "kitchen")
		t.eq(RoomChips.focusedRoom({}, { x = 0, z = 0 }), nil)
	end)
	t.test("visibility rule", function()
		t.eq(RoomChips.visible("placing", 375), false)
		t.eq(RoomChips.visible("previewing", 375), false)
		t.eq(RoomChips.visible("selected", 375), true)
		t.eq(RoomChips.visible("idle", 375), true)
		t.eq(RoomChips.visible("placing", 1080), true)
		t.eq(RoomChips.visible("previewing", 1080), true)
	end)
end
