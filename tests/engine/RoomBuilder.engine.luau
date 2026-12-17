--!strict
-- Each zone's floor tops sit at the room origin, and no wall reaches into a room.
-- Guards the phase 1 playtest bug where the floor sat inside the wall panels.
local T = require(script.Parent.Parent.T)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoomBuilder = require(ServerScriptService.Server.plots.RoomBuilder) :: any
local Zones = require(Shared.zones.Zones) :: any
local Units = require(Shared.Units) :: any

local EPS = 1e-3

return function(t: T.Api)
	for i, zoneId in Zones.available() do
		local zone = Zones.get(zoneId)
		local origin = CFrame.new(100 + 200 * i, 10, -50)
		local room = RoomBuilder.build(zone, origin)
		-- Left in place: each task gets a fresh server, and cases run after this function returns.
		room.Parent = workspace

		t.test(zoneId .. ": floor tops are level with the origin", function()
			for _, rect in zone.rooms do
				local floor = room:FindFirstChild("Floor_" .. rect.id) :: BasePart
				t.ok(floor ~= nil, "Floor_" .. rect.id .. " exists")
				t.near(floor.Position.Y + floor.Size.Y / 2, origin.Y, EPS, rect.id .. " floor top Y")
			end
		end)

		t.test(zoneId .. ": one wall model per wall, each standing on the floor", function()
			for _, wall in zone.walls do
				local m = room:FindFirstChild("Wall_" .. wall.id) :: Model
				t.ok(m ~= nil, "Wall_" .. wall.id)
				local full = m:FindFirstChild("Full") :: BasePart
				t.near(full.Position.Y - full.Size.Y / 2, origin.Y, EPS, wall.id .. " wall base Y")
			end
		end)

		t.test(zoneId .. ": no wall overlaps a room's inner floor area", function()
			for _, rect in zone.rooms do
				local sx, sz = Units.toStuds(rect.size.x), Units.toStuds(rect.size.z)
				local cx = Units.toStuds(rect.min.x) + sx / 2
				local cz = Units.toStuds(rect.min.z) + sz / 2
				local inner = origin * CFrame.new(cx, 1, cz)
				local params = OverlapParams.new()
				params.FilterType = Enum.RaycastFilterType.Include
				params.FilterDescendantsInstances = { room }
				-- shrink by a hair so touching faces do not count
				local hits = workspace:GetPartBoundsInBox(inner, Vector3.new(sx - 0.02, 1, sz - 0.02), params)
				local names = {}
				for _, h in hits do
					table.insert(names, h:GetFullName())
				end
				t.eq(#hits, 0, rect.id .. " parts inside the room: " .. table.concat(names, ", "))
			end
		end)
	end
end
