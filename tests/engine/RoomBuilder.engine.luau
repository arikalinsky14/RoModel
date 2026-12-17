--!strict
-- The test room's floor top sits at the room origin, and no wall reaches into the room.
-- Guards the phase 1 playtest bug where the floor sat inside the wall panels.
local T = require(script.Parent.Parent.T)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoomBuilder = require(ServerScriptService.Server.plots.RoomBuilder) :: any
local TestRoom = require(Shared.rooms.TestRoom) :: any
local Units = require(Shared.Units) :: any

local EPS = 1e-3

return function(t: T.Api)
	local origin = CFrame.new(100, 10, -50)
	local room = RoomBuilder.build(TestRoom, origin)
	-- Left in place: each task gets a fresh server, and cases run after this function returns.
	room.Parent = workspace

	t.test("floor top is level with the origin", function()
		local floor = room:FindFirstChild("Floor") :: BasePart
		t.ok(floor ~= nil, "Floor exists")
		t.near(floor.Position.Y + floor.Size.Y / 2, origin.Y, EPS, "floor top Y")
	end)

	t.test("one wall model per wall, each standing on the floor", function()
		for _, wall in TestRoom.walls do
			local m = room:FindFirstChild("Wall_" .. wall.id) :: Model
			t.ok(m ~= nil, "Wall_" .. wall.id)
			local full = m:FindFirstChild("Full") :: BasePart
			t.near(full.Position.Y - full.Size.Y / 2, origin.Y, EPS, wall.id .. " wall base Y")
		end
	end)

	t.test("no wall overlaps the inner floor area", function()
		local sx, sz = Units.toStuds(TestRoom.size.x), Units.toStuds(TestRoom.size.z)
		local inner = origin * CFrame.new(sx / 2, 1, sz / 2)
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { room }
		-- shrink by a hair so touching faces do not count
		local hits = workspace:GetPartBoundsInBox(inner, Vector3.new(sx - 0.02, 1, sz - 0.02), params)
		local names = {}
		for _, h in hits do
			table.insert(names, h:GetFullName())
		end
		t.eq(#hits, 0, "parts inside the room: " .. table.concat(names, ", "))
	end)
end
