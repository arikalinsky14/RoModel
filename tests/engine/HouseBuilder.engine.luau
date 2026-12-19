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
local CeilingId = require(Shared.zones.CeilingId) :: any

local EPS = 1e-3
local GRID = Units.GRID
local PART_BUDGET = 600
local OVERHANG = 0.5 -- the roof eave past the exterior walls, as HouseBuilder builds it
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

-- A comparable description of every part (flaw marks excluded): path under the model, pose, size,
-- surface id and colour. Sorted, so two builds of the same house list identically.
local function describe(model: Instance): { string }
	local out: { string } = {}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Flaw" then
			local names: { string } = {}
			local cur: Instance? = d
			while cur ~= nil and cur ~= model do
				table.insert(names, 1, cur.Name)
				cur = cur.Parent
			end
			local c = { d.CFrame:GetComponents() }
			local nums: { string } = {}
			for _, v in c do
				table.insert(nums, ("%.2f"):format(v + 0)) -- + 0 folds -0
			end
			table.insert(
				out,
				("%s|%s|%.2f,%.2f,%.2f|%s|%d,%d,%d"):format(
					table.concat(names, "/"),
					table.concat(nums, ","),
					d.Size.X,
					d.Size.Y,
					d.Size.Z,
					tostring(d:GetAttribute("SurfaceId")),
					math.floor(d.Color.R * 255 + 0.5),
					math.floor(d.Color.G * 255 + 0.5),
					math.floor(d.Color.B * 255 + 0.5)
				)
			)
		end
	end
	table.sort(out)
	return out
end

-- Ceilings: tagged slabs under Ceilings/, underside at wallHeight, queryable, and together they
-- cover exactly the cells the floor pieces cover, each once.
local function checkCeilings(t: T.Api, room: Model, edits: any, label: string)
	local graph = RoomGraph.build(house, edits)
	local want: { [number]: number } = {}
	local wantCells = 0
	for _, list in graph.floorPieces do
		for _, piece in list do
			-- no ceiling over outdoor pieces (the deck, phase 7)
			if piece.outdoor ~= true then
				for _, r in piece.rects do
					for x = r.x0, r.x1 do
						for z = r.z0, r.z1 do
							want[Units.cellKey(x, z)] = 0
							wantCells += 1
						end
					end
				end
			end
		end
	end
	local folder = room:FindFirstChild("Ceilings")
	t.ok(folder ~= nil, label .. " Ceilings folder")
	if folder == nil then
		return
	end
	local extra, twice = 0, 0
	for _, p in folder:GetChildren() do
		if p:IsA("BasePart") then
			t.ok(CollectionService:HasTag(p, "Ceiling"), label .. " " .. p.Name .. " tagged")
			t.eq(p.CanQuery, true, label .. " " .. p.Name .. " CanQuery")
			t.ok(CeilingId.is(p:GetAttribute("SurfaceId")), label .. " " .. p.Name .. " SurfaceId")
			t.near(
				Units.toMeters(p.Position.Y - p.Size.Y / 2 - origin.Y),
				house.wallHeight,
				EPS,
				label .. " " .. p.Name .. " underside at wall height"
			)
			local cf = origin:ToObjectSpace(p.CFrame)
			local x0 = Units.toMeters(cf.X - p.Size.X / 2) / GRID
			local z0 = Units.toMeters(cf.Z - p.Size.Z / 2) / GRID
			local nx, nz = Units.toMeters(p.Size.X) / GRID, Units.toMeters(p.Size.Z) / GRID
			for i = 0, math.floor(nx + 0.5) - 1 do
				for j = 0, math.floor(nz + 0.5) - 1 do
					local key = Units.cellKey(math.floor(x0 + 0.5) + i, math.floor(z0 + 0.5) + j)
					if want[key] == nil then
						extra += 1
					else
						want[key] += 1
						if want[key] > 1 then
							twice += 1
						end
					end
				end
			end
		end
	end
	local missing = 0
	for _, n in want do
		if n == 0 then
			missing += 1
		end
	end
	t.eq(missing, 0, label .. " floor cells without ceiling (of " .. wantCells .. ")")
	t.eq(extra, 0, label .. " ceiling cells without floor")
	t.eq(twice, 0, label .. " cells covered twice")
end

local OUTDOOR_INSET = 0.4 -- metres: the deck rect tested for parts is this far inside its edge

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
		-- an outdoor room (the deck) is tested on its inset placement rect only: the exterior walls
		-- (their thickness reaches into its first row), the roof overhang and the rail and posts of the
		-- lot belong to the house, not to what stands on the deck. Indoor rooms stay strict.
		local outdoor = r.outdoor == true
		local inset = if outdoor then OUTDOOR_INSET else SHRINK
		for _, rc in r.rects do
			local sx, sz = (rc.x1 - rc.x0 + 1) * GRID - 2 * inset, (rc.z1 - rc.z0 + 1) * GRID - 2 * inset
			local cx, cz = (rc.x0 + rc.x1 + 1) / 2 * GRID, (rc.z0 + rc.z1 + 1) / 2 * GRID
			local box = origin * CFrame.new(studs(cx), studs((Y_LO + Y_HI) / 2), studs(cz))
			local size = Vector3.new(studs(sx), studs(Y_HI - Y_LO), studs(sz))
			for _, hit in workspace:GetPartBoundsInBox(box, size, params) do
				local structure = hit:GetAttribute("Structure") == true
					or (hit.Parent ~= nil and hit.Parent:GetAttribute("Structure") == true)
				-- frames stand FRAME_PROUD (3 cm) proud of the wall on both faces by design
				local frame = hit:GetAttribute("Trim") == true
				local houseShell = outdoor
					and (
						(hit.Parent ~= nil and hit.Parent.Name == "Roof")
						or (hit.Parent ~= nil and string.sub(hit.Parent.Name, 1, 8) == "Wall_ex_")
						or string.sub(hit.Name, 1, 4) == "Deck"
					)
				if not structure and not frame and not houseShell and hit.Name ~= "Flaw" then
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
	-- every exterior wall wears a siding skin, split like the wall, that lies wholly outside the house
	-- footprint (so never in a room), is not tappable and is not a paintable surface
	local fw, fd = house.cells.x * GRID, house.cells.z * GRID
	for _, wall in house.exterior do
		local m = room:FindFirstChild("Wall_" .. wall.id)
		local skins = 0
		if m ~= nil then
			for _, p in m:GetChildren() do
				if p:IsA("BasePart") and p:GetAttribute("Skin") == true then
					skins += 1
					t.ok(string.sub(p.Name, 1, 8) == "SkinFull" or string.sub(p.Name, 1, 8) == "SkinStub", p.Name)
					t.eq(p:GetAttribute("SurfaceId"), nil, label .. " " .. p:GetFullName() .. " is not a surface")
					t.eq(p.CanQuery, false, label .. " " .. p.Name .. " CanQuery")
					local cf = origin:ToObjectSpace(p.CFrame)
					local half = { 0, 0 }
					for axis, v in { cf.XVector, cf.YVector, cf.ZVector } do
						local size = if axis == 1 then p.Size.X elseif axis == 2 then p.Size.Y else p.Size.Z
						half[1] += math.abs(v.X) * size / 2
						half[2] += math.abs(v.Z) * size / 2
					end
					local cx, cz = Units.toMeters(cf.X), Units.toMeters(cf.Z)
					local hx, hz = Units.toMeters(half[1]), Units.toMeters(half[2])
					local outside = cx + hx <= EPS or cx - hx >= fw - EPS or cz + hz <= EPS or cz - hz >= fd - EPS
					t.ok(outside, label .. " " .. wall.id .. "/" .. p.Name .. " skin inside the footprint")
				end
			end
			t.ok(m:FindFirstChild("SkinFull") ~= nil, label .. " " .. wall.id .. " SkinFull")
			t.ok(m:FindFirstChild("SkinStub") ~= nil, label .. " " .. wall.id .. " SkinStub")
		end
	end
	checkCeilings(t, room, edits, label)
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
			for _, name in { "Lawn", "Driveway", "Path", "Street", "Garage", "FenceN", "DeckRailN" } do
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
		-- Each roof triangle: right angle P and the plan directions of its two legs (u, v), each as
		-- long as half the roof depth. Sampled at the centroid (1/3, 1/3) and at (2/3, 2/3) of the legs,
		-- which a wedge built mirrored would cover instead of the right place; neither is on a hip line.
		local t0 = house.wallThickness
		local ex0, ex1 = -t0 - OVERHANG, w + t0 + OVERHANG
		local ez0, ez1 = -t0 - OVERHANG, d + t0 + OVERHANG
		local half = (ez1 - ez0) / 2
		local zc = (ez0 + ez1) / 2
		local xa, xb = ex0 + half, ex1 - half
		local tris = {
			{ xa, ez0, -1, 0, 0, 1 },
			{ xb, ez0, 1, 0, 0, 1 },
			{ xa, ez1, -1, 0, 0, -1 },
			{ xb, ez1, 1, 0, 0, -1 },
			{ ex0, zc, 0, 1, 1, 0 },
			{ ex0, zc, 0, -1, 1, 0 },
			{ ex1, zc, 0, 1, -1, 0 },
			{ ex1, zc, 0, -1, -1, 0 },
		}
		for _, tri in tris do
			for _, f in { 1 / 3, 2 / 3 } do
				table.insert(samples, {
					tri[1] + f * half * (tri[3] + tri[5]),
					tri[2] + f * half * (tri[4] + tri[6]),
				})
			end
		end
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
		-- an added run is built like a start run: solid parts at full height, visible, before any cutaway
		local added = room:FindFirstChild("Wall_t_wall") :: Model
		local tallest, fullCount, stubCount = 0, 0, 0
		for _, p in added:GetChildren() do
			if p:IsA("BasePart") then
				t.ok(p.Transparency < 1, p.Name .. " is not transparent")
				t.near(p.LocalTransparencyModifier, 0, EPS, p.Name .. " starts uncut")
				if string.sub(p.Name, 1, 4) == "Full" then
					fullCount += 1
					tallest = math.max(tallest, p.Size.Y)
				elseif string.sub(p.Name, 1, 4) == "Stub" then
					stubCount += 1
				end
			end
		end
		t.ok(fullCount >= 1 and stubCount >= 1, "added run has Full and Stub parts")
		t.near(tallest, studs(house.wallHeight), EPS, "added run stands at wall height")
		t.eq(added:GetAttribute("Interior"), true, "added run is an interior wall")
		t.ok(#string.split(added:GetAttribute("Rooms") :: string, ",") >= 1, "added run names the rooms it faces")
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
		-- an incremental update lists exactly the parts a fresh build of the same edits does
		local fresh = Instance.new("Model")
		HouseBuilder.build(fresh, house, after, surfaceMap(), origin)
		local a, b = describe(room), describe(fresh)
		t.eq(#a, #b, "part count matches a fresh build")
		local diff: { string } = {}
		for i = 1, math.min(#a, #b) do
			if a[i] ~= b[i] then
				table.insert(diff, a[i] .. " vs " .. b[i])
				if #diff >= 3 then
					break
				end
			end
		end
		t.eq(#diff, 0, "parts match a fresh build: " .. table.concat(diff, " ; "))
		fresh:Destroy()
		t.ok(room:FindFirstChild("Wall_w_wing_a") == keepWall, "an untouched run keeps its model")
		local stillThere = false
		for _, p in floorsOf(room) do
			stillThere = stillThere or p == keepFloor
		end
		t.ok(stillThere, "an untouched floor keeps its part")
	end)

	t.test("update: a wall added back over the removed strip leaves no beam or post inside it", function()
		local walled = edited()
		table.insert(walled.added, { id = "t_cover", a = { x = 58, z = 29 }, b = { x = 58, z = 40 } })
		HouseBuilder.update(room, edited(), walled, surfaceMap())
		local graph = RoomGraph.build(house, walled)
		local beam = room:FindFirstChild("Beam_w_dining_kitchen")
		t.ok(beam ~= nil, "beam of the still open part")
		local covered = 0
		if beam ~= nil then
			for _, p in beam:GetChildren() do
				if p:IsA("BasePart") then
					-- every cell the part spans, from its centre outwards along the run (vertical run)
					local zc0 = Units.toMeters(p.Position.Z - origin.Z) - Units.toMeters(p.Size.Z) / 2
					local n = math.floor(Units.toMeters(p.Size.Z) / GRID + 0.5)
					local cx = math.floor(Units.toMeters(p.Position.X - origin.X) / GRID)
					for i = 0, n - 1 do
						local kind = CellMap.kindAt(graph.map, cx, math.floor(zc0 / GRID + i + 0.5))
						if kind == "wall" or kind == "door" then
							covered += 1
						end
					end
				end
			end
		end
		t.eq(covered, 0, "beam parts over wall cells")
		if beam ~= nil then
			t.ok(beam:FindFirstChild("Post_1") ~= nil and beam:FindFirstChild("Post_2") == nil, "one post left")
		end
		HouseBuilder.update(room, walled, edited(), surfaceMap())
	end)

	t.test("update: back to the start house restores the part count", function()
		local after = edited()
		HouseBuilder.update(room, after, empty, surfaceMap())
		checkInvariants(t, room, empty, "restored")
		t.ok(room:FindFirstChild("Beam_w_dining_kitchen") == nil, "beam removed")
		t.ok(room:FindFirstChild("Wall_t_wall") == nil, "new wall removed")
		t.eq(HouseBuilder.partCount(room), startCount, "part count")
	end)

	t.test("update: the edited house stays under the part budget", function()
		local after = edited()
		HouseBuilder.update(room, empty, after, surfaceMap())
		local n = HouseBuilder.partCount(room)
		HouseBuilder.update(room, after, empty, surfaceMap())
		t.ok(n < PART_BUDGET, "edited parts: " .. n)
	end)
end
