--!strict
-- HouseBuilder on House1994: floor tops are level with the origin, nothing but floors, the
-- foundation and structure parts (beam, posts, column) enters a room cell, every run has wall
-- parts, the roof is built and tagged and its surface matches the hip roof math. Then a load
-- bearing wall comes out and a short wall with a doorway goes into the living room, through update.
local T = require(script.Parent.Parent.T)
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local HouseBuilder = require(ServerScriptService.Server.plots.HouseBuilder) :: any
local Zones = require(Shared.zones.Zones) :: any
local CellMap = require(Shared.house.CellMap) :: any
local RoomGraph = require(Shared.house.RoomGraph) :: any
local Units = require(Shared.Units) :: any

local EPS = 1e-3
local GRID = Units.GRID
local PART_BUDGET = 600
local SHRINK = 0.02 -- metres, so touching faces do not count
local Y_LO, Y_HI = 0.05, 2.3 -- the room volume, metres above the floor

local house = Zones.house
local origin = CFrame.new(100, 10, -50)

local function studs(m: number): number
	return Units.toStuds(m)
end

local function surfaceMap(): { [string]: any }
	local out: { [string]: any } = {}
	for _, ss in house.startSurfaces do
		out[ss.id] = ss
	end
	return out
end

local function edited(): any
	local e = CellMap.noEdits()
	e.removed["w_dining_kitchen"] = true
	table.insert(e.added, { id = "t_wall", a = { x = 40, z = 5 }, b = { x = 40, z = 15 } })
	table.insert(e.doors, { id = "t_door", run = "t_wall", at = 2, width = 6 })
	return e
end

local function floorsOf(room: Model): { BasePart }
	local out: { BasePart } = {}
	local folder = room:FindFirstChild("Floors")
	if folder then
		for _, p in folder:GetChildren() do
			if p:IsA("BasePart") then
				table.insert(out, p)
			end
		end
	end
	return out
end

local function checkInvariants(t: T.Api, room: Model, edits: any, label: string)
	local graph = RoomGraph.build(house, edits)
	for _, p in floorsOf(room) do
		t.near(p.Position.Y + p.Size.Y / 2, origin.Y, EPS, label .. " " .. p.Name .. " top Y")
	end
	-- no part but a floor, the foundation or structure enters a room cell
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { room }
	local bad: { string } = {}
	for _, r in graph.rooms do
		for _, rc in r.rects do
			local sx, sz = (rc.x1 - rc.x0 + 1) * GRID - 2 * SHRINK, (rc.z1 - rc.z0 + 1) * GRID - 2 * SHRINK
			local cx, cz = (rc.x0 + rc.x1 + 1) / 2 * GRID, (rc.z0 + rc.z1 + 1) / 2 * GRID
			local box = origin * CFrame.new(studs(cx), studs((Y_LO + Y_HI) / 2), studs(cz))
			local size = Vector3.new(studs(sx), studs(Y_HI - Y_LO), studs(sz))
			for _, hit in workspace:GetPartBoundsInBox(box, size, params) do
				local structure = hit:GetAttribute("Structure") == true
					or (hit.Parent ~= nil and hit.Parent:GetAttribute("Structure") == true)
				if not structure and hit.Name ~= "Flaw" then
					table.insert(bad, r.id .. ": " .. hit:GetFullName())
				end
			end
		end
	end
	t.eq(#bad, 0, label .. " parts inside rooms: " .. table.concat(bad, ", "))
	-- every run has wall parts: a Wall_ model with Full and Stub, or a Run_ model
	for _, run in graph.map.runs do
		local wall = room:FindFirstChild("Wall_" .. run.id) or room:FindFirstChild("Run_" .. run.id)
		t.ok(wall ~= nil, label .. " model for run " .. run.id)
		if wall ~= nil and wall.Name == "Wall_" .. run.id then
			t.ok(wall:FindFirstChild("Full") ~= nil, label .. " Full of " .. run.id)
			t.ok(wall:FindFirstChild("Stub") ~= nil, label .. " Stub of " .. run.id)
			t.eq(wall:GetAttribute("Interior"), true, label .. " Interior of " .. run.id)
		end
	end
	for _, wall in house.exterior do
		local m = room:FindFirstChild("Wall_" .. wall.id)
		t.ok(m ~= nil and m:FindFirstChild("Full") ~= nil and m:FindFirstChild("Stub") ~= nil, label .. " " .. wall.id)
	end
	local roof = room:FindFirstChild("Roof")
	t.ok(roof ~= nil, label .. " roof exists")
	if roof ~= nil then
		t.ok(CollectionService:HasTag(roof, "Roof"), label .. " roof is tagged")
		t.eq(roof:GetAttribute("Roof"), true, label .. " roof attribute")
	end
end

return function(t: T.Api)
	local room = Instance.new("Model")
	room.Name = "Room"
	local empty = CellMap.noEdits()
	HouseBuilder.build(room, house, empty, surfaceMap(), origin)
	-- Left in place: each task gets a fresh server, and cases run after this function returns.
	room.Parent = workspace
	local startCount = HouseBuilder.partCount(room)
	print(("HouseBuilder: %d parts for the empty house and lot"):format(startCount))

	t.test("start house: floors level, nothing in rooms, runs, exterior and roof present", function()
		checkInvariants(t, room, empty, "start")
	end)

	t.test("start house: part budget", function()
		t.ok(startCount < PART_BUDGET, "parts: " .. startCount)
	end)

	t.test("start house: lot parts exist", function()
		local lot = room:FindFirstChild("Lot")
		t.ok(lot ~= nil, "Lot folder")
		if lot ~= nil then
			for _, name in { "Lawn", "Driveway", "Path", "Street", "Garage", "FenceN", "Deck" } do
				t.ok(lot:FindFirstChild(name) ~= nil, name)
			end
		end
	end)

	t.test("start house: roof surface follows the hip roof math", function()
		local roof = room:FindFirstChild("Roof") :: Model
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { roof }
		local w, d = house.cells.x * GRID, house.cells.z * GRID
		local samples = {
			{ w / 2, -0.1 },
			{ w / 2, d + 0.1 },
			{ -0.1, d / 2 },
			{ w + 0.1, d / 2 },
			{ w / 2, d / 2 },
			{ 0.5, 0.5 },
			{ w - 0.5, d - 0.5 },
		}
		for _, s in samples do
			local expected = HouseBuilder.roofSurfaceY(house, s[1], s[2])
			t.ok(expected ~= nil, "inside the eaves")
			local from = origin * CFrame.new(studs(s[1]), 100, studs(s[2]))
			local hit = workspace:Raycast(from.Position, Vector3.new(0, -200, 0), params)
			t.ok(hit ~= nil, ("roof hit at %.2f, %.2f"):format(s[1], s[2]))
			if hit ~= nil and expected ~= nil then
				t.near(
					Units.toMeters(hit.Position.Y - origin.Y),
					expected,
					0.06,
					("roof height at %.2f, %.2f"):format(s[1], s[2])
				)
			end
		end
	end)

	t.test("update: remove the load bearing wall, add a short wall with a doorway", function()
		local keepWall = room:FindFirstChild("Wall_w_wing_a")
		local keepFloor = nil
		for _, p in floorsOf(room) do
			if p:GetAttribute("SurfaceId") == "floor_bed_2" then
				keepFloor = p
			end
		end
		t.ok(keepWall ~= nil and keepFloor ~= nil, "untouched parts found")
		local after = edited()
		local touched = HouseBuilder.update(room, empty, after, surfaceMap())
		t.ok(next(touched) ~= nil, "something was rebuilt")
		checkInvariants(t, room, after, "edited")
		t.ok(room:FindFirstChild("Wall_w_dining_kitchen") == nil, "removed run has no wall")
		t.ok(room:FindFirstChild("Wall_t_wall") ~= nil, "new run has a wall")
		local floors = room:FindFirstChild("Floors") :: Folder
		t.ok(floors:FindFirstChild("Threshold_t_door") ~= nil, "new doorway has a threshold")
		t.ok(floors:FindFirstChild("Threshold_d_dining_kitchen") == nil, "removed doorway is gone")
		local beam = room:FindFirstChild("Beam_w_dining_kitchen")
		t.ok(beam ~= nil, "header beam")
		if beam ~= nil then
			t.ok(beam:FindFirstChild("Beam") ~= nil, "beam part")
			t.ok(beam:FindFirstChild("Post_1") ~= nil and beam:FindFirstChild("Post_2") ~= nil, "end posts")
			t.ok(beam:FindFirstChild("Column") == nil, "28 cells is not longer than 4.2 m")
			local b = beam:FindFirstChild("Beam") :: BasePart
			t.near(
				Units.toMeters(b.Position.Y + b.Size.Y / 2 - origin.Y),
				house.wallHeight,
				EPS,
				"beam top at ceiling height"
			)
		end
		local strip = false
		for _, p in floorsOf(room) do
			local id = p:GetAttribute("SurfaceId")
			if
				type(id) == "string"
				and string.sub(id, 1, #"floor_strip_w_dining_kitchen") == "floor_strip_w_dining_kitchen"
			then
				strip = true
			end
		end
		t.ok(strip, "the removed wall left a floor strip")
		t.ok(room:FindFirstChild("Wall_w_wing_a") == keepWall, "an untouched run keeps its model")
		local stillThere = false
		for _, p in floorsOf(room) do
			stillThere = stillThere or p == keepFloor
		end
		t.ok(stillThere, "an untouched floor keeps its part")
	end)

	t.test("update: back to the start house restores the part count", function()
		local after = edited()
		HouseBuilder.update(room, after, empty, surfaceMap())
		checkInvariants(t, room, empty, "restored")
		t.ok(room:FindFirstChild("Beam_w_dining_kitchen") == nil, "beam removed")
		t.ok(room:FindFirstChild("Wall_t_wall") == nil, "new wall removed")
		t.eq(HouseBuilder.partCount(room), startCount, "part count")
	end)
end
