--!strict
-- Builds the whole house and lot of one plot from a HouseDef and the player's wall edits
-- (phase 5 task 6, decision 13). Replaces RoomBuilder.
--
-- Everything is plain Parts and WedgeParts (no CSG, no unions, no meshes). Layout of the Room model:
--   Foundation            one slab under the house, the plot's replication focus
--   Floors/               Floor_<pieceId>_<i>, one Part per greedy rectangle of a floor piece
--                         Threshold_<doorId>, one Part per doorway, painted as the larger neighbour
--   Ceilings/             Ceiling_<pieceId>_<i>, one thin slab per greedy rectangle of a ceiling piece
--                         (the floor patches again), underside at wallHeight, tagged "Ceiling" (the
--                         client hides them in the dollhouse, see CeilingGuard)
--   Wall_<runId>          a model per interior run (Full, Full_n, Stub, Stub_n, Trim), the contract
--                         Cutaway reads; a run face is a half cell thick slab per face piece span,
--                         so each face takes its own colour. Runs with no stub are named Run_<id>.
--   Wall_<exteriorId>     exterior walls with openings, trim, glass (phase 4 splitting)
--   Beam_<runId>          header beam, end posts and a mid column for a removed load bearing run
--   Roof                  hip roof and garage roof; tagged "Roof" and attribute Roof = true so the
--                         client can hide it while renovating (the toggle is task 8)
--   Lot/                  lawn, driveway, path, sidewalk, street, fence, deck, garage
--
-- Invariants (engine spec): floor tops sit at the origin, nothing but floors, Foundation and the
-- Structure parts (beam, posts, column) enters a room cell, walls sit exactly on their cells.
--
-- update() rebuilds only the runs, floor pieces, thresholds and beams whose signature changed and
-- returns the surface ids whose parts were recreated, so the caller repaints exactly those.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local Units = require(Shared.Units)
local Openings = require(Shared.zones.Openings)
local Grid = require(Shared.placement.Grid)
local CellMap = require(Shared.house.CellMap)
local RoomGraph = require(Shared.house.RoomGraph)
local HouseGeo = require(Shared.house.HouseGeo)
local CeilingId = require(Shared.zones.CeilingId)
local Look = require(Shared.reno.Look)
local SurfacePainter = require(Shared.reno.SurfacePainter)
local Materials = require(Shared.reno.Materials)

local G = Units.GRID

local WALL_COLOR = Color3.fromRGB(226, 220, 208)
local FLOOR_COLOR = Color3.fromRGB(150, 118, 86)
local TRIM_COLOR = Color3.fromRGB(232, 222, 200) -- almond, the era trim
local GLASS_COLOR = Color3.fromRGB(190, 215, 225)
local FROSTED_COLOR = Color3.fromRGB(240, 245, 248)
local DOOR_COLOR = Color3.fromRGB(201, 142, 75) -- honey oak
local OAK = Color3.fromRGB(201, 142, 75)
local WHITE = Color3.fromRGB(240, 238, 232)
local LAWN_COLOR = Color3.fromRGB(104, 138, 78)
local ASPHALT = Color3.fromRGB(68, 68, 72)
local CONCRETE = Color3.fromRGB(176, 174, 168)
local FENCE_COLOR = Color3.fromRGB(150, 112, 78)
local SIDING = Color3.fromRGB(205, 196, 176)
local ROOF_COLOR = Color3.fromRGB(86, 78, 74)

local SKIN = 0.02 -- the siding skin on the outside face of a house wall, metres
local FRAME = 0.06 -- exterior frame bar width, metres
local FRAME_PROUD = 0.03
local GLASS_THICK = 0.03
local DOOR_THICK = 0.05
local GLASS_TRANSPARENCY = 0.6
local FROSTED_TRANSPARENCY = 0.08

local CEILING_T = 0.05 -- ceiling slab thickness, metres; the underside is at wallHeight
local CEILING_COLOR = Color3.fromRGB(245, 243, 238)
local FLOOR_T = 0.05 -- floor slab thickness, metres; the top is at the origin
local FOUND_DEPTH = 0.3
local LAWN_TOP = -0.1
local DOORWAY_HEIGHT = 2.0 -- interior doorways; the lintel fills the rest
local CASING = Grid.DOOR_CASING -- jamb and head bar width inside the opening, metres
local BEAM_DEPTH = 0.3
local OVERHANG = 0.5 -- roof eave past the exterior walls
local ROOF_THICK = 0.1
local ROOF_RISE = 0.4 -- rise over half depth
local FENCE_HEIGHT = 1.8
local STREET_WIDTH = 4
local SIDEWALK_WIDTH = 2
local PATH_WIDTH = 1.2

type Surfaces = { [string]: Types.StartSurface }
type Slab = { kind: string, side: string, from: number, to: number, piece: string? }
type Plan = { slabs: { Slab }, doorGroups: { { from: number, to: number } }, pieces: { string }, sig: string }
type State = {
	house: Types.HouseDef,
	origin: CFrame,
	surfaces: Surfaces,
	floors: Folder,
	floorSig: { [string]: string },
	floorParts: { [string]: { BasePart } },
	ceilings: Folder,
	ceilingSig: { [string]: string },
	ceilingParts: { [string]: { BasePart } },
	thresholdSig: { [string]: string },
	thresholdParts: { [string]: { BasePart } },
	thresholdPiece: { [string]: string? },
	runSig: { [string]: string },
	runInst: { [string]: Instance },
	runPieces: { [string]: { string } },
	beamSig: { [string]: string },
	beamInst: { [string]: Instance },
	-- exterior walls: the room edge cuts each one was built with, and its model
	extSig: { [string]: string },
	extInst: { [string]: Model },
}

local HouseBuilder = {}

-- Strong keys on purpose: a weak-keyed table lost entries when the engine collected the Lua wrapper
-- of a Room nobody else held a reference to, and HouseBuilder.update then refused a model it had
-- built ("model was not built by HouseBuilder.build"). Entries are dropped when the model is destroyed.
local states: { [Model]: State } = {}

local function studs(m: number): number
	return Units.toStuds(m)
end

local function makePart(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanTouch = false
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	return p
end

-- Puts an exterior texture on a part (phase 5 task 12 maps). Only when the map is uploaded (it has a
-- colour map in MaterialAssets); until then the part keeps its plain colour and base material.
-- The variant's base material is the part's material for every id used here.
local function texture(part: BasePart, materialId: string): BasePart
	local variant = Materials.variantName(materialId)
	if variant ~= nil then
		part.MaterialVariant = variant
	end
	return part
end

-- Which exterior map a lot part takes, by name; nil keeps the plain colour.
local function lotTexture(name: string): string?
	if name == "Lawn" then
		return "lawn_grass"
	elseif name == "Sidewalk" or name == "Path" or name == "Driveway" then
		return "concrete_drive"
	elseif name == "Street" then
		return "asphalt_street"
	elseif string.sub(name, 1, 5) == "Fence" then
		return "fence_cedar"
	elseif name == "Deck" then
		return "deck_boards"
	end
	return nil
end

-- An axis aligned box from room-local metre bounds.
local function box(
	parent: Instance?,
	origin: CFrame,
	name: string,
	x0: number,
	x1: number,
	y0: number,
	y1: number,
	z0: number,
	z1: number,
	color: Color3,
	material: Enum.Material
): Part
	local p = makePart(
		name,
		Vector3.new(studs(x1 - x0), studs(y1 - y0), studs(z1 - z0)),
		origin * CFrame.new(studs((x0 + x1) / 2), studs((y0 + y1) / 2), studs((z0 + z1) / 2)),
		color,
		material
	)
	p.Parent = parent
	return p
end

local function surfaceSig(s: Types.StartSurface?): string
	if s == nil then
		return "-"
	end
	return ("%s/%s/%s/%s/%s"):format(s.color, s.material, s.cond, tostring(s.flaw), tostring(s.materialId))
end

local function editsSig(e: Types.WallEdits): string
	local parts: { string } = {}
	for id in e.removed do
		table.insert(parts, "r:" .. id)
	end
	for _, r in e.added do
		table.insert(parts, ("a:%s:%d,%d,%d,%d"):format(r.id, r.a.x, r.a.z, r.b.x, r.b.z))
	end
	for _, d in e.doors do
		table.insert(parts, ("d:%s:%s:%d:%d"):format(d.id, d.run, d.at, d.width))
	end
	for id in e.closed do
		table.insert(parts, "c:" .. id)
	end
	table.sort(parts)
	return table.concat(parts, "|")
end

function HouseBuilder.editsKey(e: Types.WallEdits): string
	return editsSig(e)
end

-- Colour and material of a surface from its start look (flaw marks come from SurfacePainter).
local function paint(parts: { BasePart }, s: Types.StartSurface?, normal: Vector3?)
	if s == nil or #parts == 0 then
		return
	end
	local look = Look.surface({
		id = s.id,
		kind = s.kind,
		cond = s.cond,
		flaw = s.flaw,
		reno = {},
		color = s.color,
		material = s.material,
		materialId = s.materialId,
	})
	SurfacePainter.apply(parts, look, if normal ~= nil then { normal = normal } else nil)
end

-- Floors ------------------------------------------------------------------------------------------

local function rectsSig(rects: { Types.CellRect }): string
	local out: { string } = {}
	for _, r in rects do
		table.insert(out, ("%d,%d,%d,%d"):format(r.x0, r.z0, r.x1, r.z1))
	end
	return table.concat(out, ";")
end

local function buildFloorPiece(st: State, id: string, rects: { Types.CellRect }, outdoor: boolean)
	local parts: { BasePart } = {}
	for i, r in rects do
		-- an outdoor rect that starts on the grid's north line begins past the exterior wall
		local zStart = r.z0 * G
		if outdoor and r.z0 == st.house.cells.z then
			zStart += st.house.wallThickness
		end
		local p = box(
			st.floors,
			st.origin,
			("Floor_%s_%d"):format(id, i),
			r.x0 * G,
			(r.x1 + 1) * G,
			-FLOOR_T,
			0,
			zStart,
			(r.z1 + 1) * G,
			FLOOR_COLOR,
			Enum.Material.WoodPlanks
		)
		p:SetAttribute("SurfaceId", id)
		table.insert(parts, p)
	end
	paint(parts, st.surfaces[id], nil)
	st.floorParts[id] = parts
end

-- Ceilings ----------------------------------------------------------------------------------------

local function buildCeilingPiece(st: State, id: string, rects: { Types.CellRect })
	local parts: { BasePart } = {}
	local h = st.house.wallHeight
	for i, r in rects do
		local p = box(
			st.ceilings,
			st.origin,
			("Ceiling_%s_%d"):format(id, i),
			r.x0 * G,
			(r.x1 + 1) * G,
			h,
			h + CEILING_T,
			r.z0 * G,
			(r.z1 + 1) * G,
			CEILING_COLOR,
			Enum.Material.SmoothPlastic
		)
		p.CastShadow = false
		p:SetAttribute("SurfaceId", id)
		CollectionService:AddTag(p, "Ceiling")
		table.insert(parts, p)
	end
	paint(parts, st.surfaces[id], nil)
	st.ceilingParts[id] = parts
end

-- One bounding rectangle of door cells per door id.
local function doorRects(map: CellMap.Map): { [string]: Types.CellRect }
	local out: { [string]: Types.CellRect } = {}
	for idx, id in map.doorOf do
		local f = idx - 1
		local x, z = f % map.w, f // map.w
		local r = out[id]
		if r == nil then
			out[id] = { x0 = x, z0 = z, x1 = x, z1 = z }
		else
			r.x0, r.z0, r.x1, r.z1 = math.min(r.x0, x), math.min(r.z0, z), math.max(r.x1, x), math.max(r.z1, z)
		end
	end
	return out
end

local function buildThreshold(st: State, doorId: string, r: Types.CellRect, pieceId: string?)
	local p = box(
		st.floors,
		st.origin,
		"Threshold_" .. doorId,
		r.x0 * G,
		(r.x1 + 1) * G,
		-FLOOR_T,
		0,
		r.z0 * G,
		(r.z1 + 1) * G,
		FLOOR_COLOR,
		Enum.Material.WoodPlanks
	)
	if pieceId ~= nil then
		p:SetAttribute("SurfaceId", pieceId)
		paint({ p }, st.surfaces[pieceId], nil)
	end
	st.thresholdParts[doorId] = { p }
end

local function destroyAll(list: { any }?)
	for _, inst in list or {} do
		inst:Destroy()
	end
end

-- Walls of runs ------------------------------------------------------------------------------------

-- The first run covering a wall cell owns it, so two runs crossing never overlap.
local function ownersOf(map: CellMap.Map): { [number]: string }
	local owner: { [number]: string } = {}
	for _, run in map.runs do
		for i = 0, CellMap.runLength(run) - 1 do
			local x = if run.horizontal then run.x0 + i else run.x0
			local z = if run.horizontal then run.z0 else run.z0 + i
			if CellMap.kindAt(map, x, z) == "wall" then
				local key = Units.cellKey(x, z)
				if owner[key] == nil then
					owner[key] = run.id
				end
			end
		end
	end
	return owner
end

local SIDES = { "a", "b" }

local function planOf(
	graph: RoomGraph.Graph,
	owner: { [number]: string },
	run: CellMap.EffRun,
	surfaces: Surfaces
): Plan
	local map = graph.map
	local len = CellMap.runLength(run)
	local state: { [number]: string } = {}
	for i = 0, len - 1 do
		local x = if run.horizontal then run.x0 + i else run.x0
		local z = if run.horizontal then run.z0 else run.z0 + i
		local kind = CellMap.kindAt(map, x, z)
		if kind == "wall" and owner[Units.cellKey(x, z)] == run.id then
			state[i] = "w"
		elseif kind == "door" then
			state[i] = "d"
		else
			state[i] = "n"
		end
	end
	local pieceAt: { [string]: { [number]: string } } = { a = {}, b = {} }
	local pieces: { string } = {}
	for _, side in SIDES do
		local face = graph.faces["wall_" .. run.id .. "_" .. side]
		if face ~= nil then
			for _, piece in RoomGraph.facePieces(face) do
				table.insert(pieces, piece.id)
				for _, sp in piece.spans do
					for i = sp.from, sp.to do
						pieceAt[side][i] = piece.id
					end
				end
			end
		end
	end
	local slabs: { Slab } = {}
	-- the model's RoomId attribute comes from the bordering rooms, so they are part of the signature
	local sig: { string } = {
		("%s:%d,%d,%d,%d"):format(run.id, run.x0, run.z0, run.x1, run.z1),
		"rooms:" .. table.concat(RoomGraph.roomsBorderingRun(graph, run.id), ","),
	}
	local function group(side: string, want: string, kinds: { string })
		local pa = pieceAt[side]
		local i = 0
		while i < len do
			if state[i] == want then
				local j = i
				while j + 1 < len and state[j + 1] == want and pa[j + 1] == pa[i] do
					j += 1
				end
				for _, kind in kinds do
					table.insert(slabs, { kind = kind, side = side, from = i, to = j, piece = pa[i] })
					table.insert(
						sig,
						("%s%s%d-%d:%s:%s"):format(kind, side, i, j, tostring(pa[i]), surfaceSig(surfaces[pa[i] or ""]))
					)
				end
				i = j + 1
			else
				i += 1
			end
		end
	end
	for _, side in SIDES do
		group(side, "w", { "full", "stub" })
		group(side, "d", { "lintel" })
	end
	local doorGroups: { { from: number, to: number } } = {}
	local i = 0
	while i < len do
		if state[i] == "d" then
			local j = i
			while j + 1 < len and state[j + 1] == "d" do
				j += 1
			end
			table.insert(doorGroups, { from = i, to = j })
			table.insert(sig, ("door%d-%d"):format(i, j))
			i = j + 1
		else
			i += 1
		end
	end
	return { slabs = slabs, doorGroups = doorGroups, pieces = pieces, sig = table.concat(sig, "|") }
end

local function nameAfter(base: string, n: number): string
	return if n == 1 then base else base .. "_" .. n
end

-- Builds Wall_<runId> (or Run_<runId> when nothing could be a stub) under `root` and returns the
-- model. Its surface ids are in the plan (`plan.pieces`), not returned here.
local function buildRun(st: State, root: Model, graph: RoomGraph.Graph, run: CellMap.EffRun, plan: Plan): Instance
	local origin = st.origin
	local house = st.house
	local h = house.wallHeight
	local horizontal = run.horizontal
	local model = Instance.new("Model")
	local trim = Instance.new("Model")
	trim.Name = "Trim"
	local fulls: { BasePart } = {}
	local stubs: { BasePart } = {}
	local bySurface: { [string]: { BasePart } } = {}

	-- metre bounds of cells from..to on one side of the run
	local function bounds(side: string, from: number, to: number): (number, number, number, number)
		local a0, a1
		local c0, c1
		if horizontal then
			a0, a1 = (run.x0 + from) * G, (run.x0 + to + 1) * G
			c0 = run.z0 * G + (if side == "a" then 0 else G / 2)
			c1 = c0 + G / 2
		else
			a0, a1 = (run.z0 + from) * G, (run.z0 + to + 1) * G
			c0 = run.x0 * G + (if side == "a" then 0 else G / 2)
			c1 = c0 + G / 2
		end
		return a0, a1, c0, c1
	end
	local function sideNormal(side: string): Vector3
		local s = if side == "a" then 1 else -1
		local local3 = if horizontal then Vector3.new(0, 0, s) else Vector3.new(s, 0, 0)
		return (origin:VectorToWorldSpace(local3))
	end
	local function slab(kind: string, s: Slab, y0: number, y1: number, material: Enum.Material): BasePart
		local a0, a1, c0, c1 = bounds(s.side, s.from, s.to)
		local p
		if horizontal then
			p = box(nil, origin, kind, a0, a1, y0, y1, c0, c1, WALL_COLOR, material)
		else
			p = box(nil, origin, kind, c0, c1, y0, y1, a0, a1, WALL_COLOR, material)
		end
		local n = sideNormal(s.side)
		p:SetAttribute("NormalX", n.X)
		p:SetAttribute("NormalZ", n.Z)
		p:SetAttribute("Face", s.side)
		if s.piece ~= nil then
			p:SetAttribute("SurfaceId", s.piece)
			local list = bySurface[s.piece]
			if list == nil then
				list = {}
				bySurface[s.piece] = list
			end
			table.insert(list, p)
		end
		return p
	end
	for _, s in plan.slabs do
		if s.kind == "full" then
			table.insert(fulls, slab("Full", s, 0, h, Enum.Material.SmoothPlastic))
		elseif s.kind == "lintel" then
			table.insert(fulls, slab("Full", s, DOORWAY_HEIGHT, h, Enum.Material.SmoothPlastic))
		else
			table.insert(stubs, slab("Stub", s, 0, house.stubHeight, Enum.Material.SmoothPlastic))
		end
	end
	-- the biggest solid piece is Full, the rest Full_2 ...; Cutaway and RevealEffect rely on it
	local biggest = 1
	for i, p in fulls do
		local a, b = p.Size, fulls[biggest].Size
		if a.X * a.Y * a.Z > b.X * b.Y * b.Z then
			biggest = i
		end
	end
	local n = 1
	for i, p in fulls do
		if i == biggest then
			p.Name = "Full"
		else
			n += 1
			p.Name = nameAfter("Full", n)
		end
		p.Parent = model
	end
	for i, p in stubs do
		p.Name = nameAfter("Stub", i)
		p.Parent = model
	end
	-- casing: jambs and a head bar inside the doorway cells only
	for gi, g in plan.doorGroups do
		local a0, a1 =
			(if horizontal then run.x0 else run.z0) + g.from, (if horizontal then run.x0 else run.z0) + g.to + 1
		a0, a1 = a0 * G, a1 * G
		local c0, c1 = (if horizontal then run.z0 else run.x0) * G, ((if horizontal then run.z0 else run.x0) + 1) * G
		local function bar(tag: string, u0: number, u1: number, y0: number, y1: number)
			local p
			if horizontal then
				p = box(
					nil,
					origin,
					("Casing_%d_%s"):format(gi, tag),
					u0,
					u1,
					y0,
					y1,
					c0,
					c1,
					TRIM_COLOR,
					Enum.Material.SmoothPlastic
				)
			else
				p = box(
					nil,
					origin,
					("Casing_%d_%s"):format(gi, tag),
					c0,
					c1,
					y0,
					y1,
					u0,
					u1,
					TRIM_COLOR,
					Enum.Material.SmoothPlastic
				)
			end
			p:SetAttribute("Trim", true)
			p.CanQuery = false
			p.Parent = trim
		end
		bar("JambL", a0, a0 + CASING, 0, DOORWAY_HEIGHT - CASING)
		bar("JambR", a1 - CASING, a1, 0, DOORWAY_HEIGHT - CASING)
		bar("Head", a0, a1, DOORWAY_HEIGHT - CASING, DOORWAY_HEIGHT)
	end
	if #trim:GetChildren() > 0 then
		trim.Parent = model
	else
		trim:Destroy()
	end
	if #fulls == 0 or #stubs == 0 then
		-- no wall to cut away: still built (lintels and casing), but not scanned by Cutaway
		model.Name = "Run_" .. run.id
		model.Parent = root
		for id, list in bySurface do
			paint(list, st.surfaces[id], nil)
		end
		return model
	end
	model.Name = "Wall_" .. run.id
	local normal = origin:VectorToWorldSpace(if horizontal then Vector3.new(0, 0, 1) else Vector3.new(1, 0, 0))
	model:SetAttribute("NormalX", normal.X)
	model:SetAttribute("NormalZ", normal.Z)
	model:SetAttribute("Interior", true)
	model:SetAttribute("MidX", (run.x0 + run.x1 + 1) / 2 * G)
	model:SetAttribute("MidZ", (run.z0 + run.z1 + 1) / 2 * G)
	local roomId = ""
	local bordering = RoomGraph.roomsBorderingRun(graph, run.id)
	if #bordering > 0 then
		roomId = bordering[1]
	end
	model:SetAttribute("RoomId", roomId)
	-- every room the faces look into: Cutaway keeps a wall that only the focused room sees standing
	model:SetAttribute("Rooms", table.concat(bordering, ","))
	model.PrimaryPart = fulls[biggest]
	model.Parent = root
	for id, list in bySurface do
		table.sort(list, function(a: BasePart, b: BasePart): boolean
			return a.Name < b.Name
		end)
		-- the painter wants the direction from the surface into its room
		local nx, nz = list[1]:GetAttribute("NormalX"), list[1]:GetAttribute("NormalZ")
		local into = if type(nx) == "number" and type(nz) == "number" then -Vector3.new(nx, 0, nz) else nil
		paint(list, st.surfaces[id], into)
	end
	return model
end

-- A removed load bearing run leaves a header beam, an end post at each end and, for an opening
-- longer than 4.2 m, a column at mid span. Plain Parts inside the run's cells, tagged Structure.
-- Cells a wall or doorway covers again (added over the strip) get no beam, post or column; the
-- posts and column come from HouseGeo.supports, the same list that keeps items out of them.
local function freeCells(def: Types.RunDef, map: CellMap.Map): (CellMap.EffRun, { boolean })
	local run = CellMap.normalise(def, true)
	local free: { boolean } = {}
	for i = 0, CellMap.runLength(run) - 1 do
		local x = if run.horizontal then run.x0 + i else run.x0
		local z = if run.horizontal then run.z0 else run.z0 + i
		local kind = CellMap.kindAt(map, x, z)
		free[i + 1] = kind ~= "wall" and kind ~= "door"
	end
	return run, free
end

local function beamSigOf(def: Types.RunDef, map: CellMap.Map, supports: { HouseGeo.Support }): string
	local _, free = freeCells(def, map)
	local mask: { string } = {}
	for _, f in free do
		table.insert(mask, if f then "1" else "0")
	end
	local sup: { string } = {}
	for _, sp in supports do
		if sp.run == def.id then
			table.insert(sup, ("%s%d,%d"):format(sp.role, sp.x, sp.z))
		end
	end
	return ("%d,%d,%d,%d|%s|%s"):format(def.a.x, def.a.z, def.b.x, def.b.z, table.concat(mask), table.concat(sup, ";"))
end

local function buildBeam(
	st: State,
	root: Model,
	def: Types.RunDef,
	map: CellMap.Map,
	supports: { HouseGeo.Support }
): Instance
	local run, free = freeCells(def, map)
	local origin = st.origin
	local h = st.house.wallHeight
	local model = Instance.new("Model")
	model.Name = "Beam_" .. run.id
	local len = CellMap.runLength(run)
	local function part(name: string, from: number, to: number, y0: number, y1: number, color: Color3)
		local a0 = (if run.horizontal then run.x0 else run.z0) + from
		local a1 = (if run.horizontal then run.x0 else run.z0) + to + 1
		local p
		if run.horizontal then
			p = box(
				model,
				origin,
				name,
				a0 * G,
				a1 * G,
				y0,
				y1,
				run.z0 * G,
				(run.z0 + 1) * G,
				color,
				Enum.Material.SmoothPlastic
			)
		else
			p = box(
				model,
				origin,
				name,
				run.x0 * G,
				(run.x0 + 1) * G,
				y0,
				y1,
				a0 * G,
				a1 * G,
				color,
				Enum.Material.SmoothPlastic
			)
		end
		p:SetAttribute("Structure", true)
		return p
	end
	-- the beam spans each stretch of cells no wall covers
	local n = 0
	local i = 0
	while i < len do
		if free[i + 1] then
			local j = i
			while j + 1 < len and free[j + 2] do
				j += 1
			end
			n += 1
			part(nameAfter("Beam", n), i, j, h - BEAM_DEPTH, h, OAK)
			i = j + 1
		else
			i += 1
		end
	end
	local posts = 0
	for _, sp in supports do
		if sp.run == def.id then
			local at = if run.horizontal then sp.x - run.x0 else sp.z - run.z0
			if sp.role == "column" then
				part("Column", at, at, 0, h - BEAM_DEPTH, WHITE)
			else
				posts += 1
				part("Post_" .. posts, at, at, 0, h - BEAM_DEPTH, WHITE)
			end
		end
	end
	model:SetAttribute("Structure", true)
	model.Parent = root
	return model
end

-- Exterior walls ----------------------------------------------------------------------------------

-- A z normal wall grows by the exterior thickness where its end is a house corner, so the outer
-- corner closes; ends meeting another exterior segment stop at the segment boundary.
local function endExtension(house: Types.HouseDef, wall: Types.Wall, x: number): number
	if wall.normal.x ~= 0 then
		return 0
	end
	local w = house.cells.x * G
	if x <= 1e-6 or x >= w - 1e-6 then
		return house.wallThickness
	end
	return 0
end

local PLINTH = FLOOR_T -- exterior walls reach down to the foundation top

-- Wall-local positions (metres from the a end) where a room next to this exterior wall starts or
-- ends, so the wall is cut into one stretch per room and the cutaway can drop only the stretch in
-- front of the room in view. Taken from the rooms at build time.
local function roomCuts(graph: RoomGraph.Graph, wall: Types.Wall, tangent: Vector3, length: number): { number }
	local cuts: { number } = {}
	local tol = 0.3
	local horizontal = math.abs(tangent.X) > 0.5
	for _, room in graph.rooms do
		for _, r in room.rects do
			local c0, c1, u0, u1
			if horizontal then
				c0, c1, u0, u1 = r.z0 * G, (r.z1 + 1) * G, r.x0 * G, (r.x1 + 1) * G
			else
				c0, c1, u0, u1 = r.x0 * G, (r.x1 + 1) * G, r.z0 * G, (r.z1 + 1) * G
			end
			local line = if horizontal then wall.a.z else wall.a.x
			if math.abs(c0 - line) <= tol or math.abs(c1 - line) <= tol then
				local base = if horizontal then wall.a.x else wall.a.z
				local sign = if horizontal then tangent.X else tangent.Z
				for _, u in { u0, u1 } do
					local along = (u - base) * sign
					if along > 0.05 and along < length - 0.05 then
						table.insert(cuts, along)
					end
				end
			end
		end
	end
	return cuts
end

-- The room edge cuts of an exterior wall as a string: what its split depends on, so an update can
-- tell whether rooms changed along it.
local function exteriorSig(wall: Types.Wall, graph: RoomGraph.Graph): string
	local dx, dz = wall.b.x - wall.a.x, wall.b.z - wall.a.z
	local length = math.sqrt(dx * dx + dz * dz)
	local cuts = roomCuts(graph, wall, Vector3.new(dx / length, 0, dz / length), length)
	table.sort(cuts)
	local out: { string } = {}
	for _, c in cuts do
		table.insert(out, ("%.3f"):format(c))
	end
	return table.concat(out, ",")
end

local function buildExterior(st: State, root: Model, wall: Types.Wall, graph: RoomGraph.Graph): Model
	local origin = st.origin
	local house = st.house
	local t = house.wallThickness
	local dx, dz = wall.b.x - wall.a.x, wall.b.z - wall.a.z
	local length = math.sqrt(dx * dx + dz * dz)
	local tangent = Vector3.new(dx / length, 0, dz / length)
	local extA = endExtension(house, wall, wall.a.x)
	local extB = endExtension(house, wall, wall.b.x)
	local shift = (extB - extA) / 2
	local mx = (wall.a.x + wall.b.x) / 2 + wall.normal.x * t / 2 + tangent.X * shift
	local mz = (wall.a.z + wall.b.z) / 2 + wall.normal.z * t / 2 + tangent.Z * shift
	local basis = CFrame.fromMatrix(Vector3.new(studs(mx), 0, studs(mz)), tangent, Vector3.yAxis)
	local thickStuds = studs(t)
	local wallModel = Instance.new("Model")
	wallModel.Name = "Wall_" .. wall.id
	local worldNormal = origin:VectorToWorldSpace(Vector3.new(wall.normal.x, 0, wall.normal.z))
	wallModel:SetAttribute("NormalX", worldNormal.X)
	wallModel:SetAttribute("NormalZ", worldNormal.Z)
	wallModel:SetAttribute("RoomId", wall.room)
	wallModel:SetAttribute("Interior", false)
	local centreU = length / 2 + shift
	local list = wall.openings
	local cuts = roomCuts(graph, wall, tangent, length)
	local fullPieces = Openings.split(Openings.pieces(length, extA, extB, house.wallHeight, list), cuts)
	local stubPieces = Openings.split(Openings.pieces(length, extA, extB, house.stubHeight, list), cuts)
	local biggest = 1
	for i, piece in fullPieces do
		if Openings.area(piece) > Openings.area(fullPieces[biggest]) then
			biggest = i
		end
	end
	local function place(name: string, piece: Openings.Piece): Part
		local y0 = if piece.y0 <= 1e-6 then -PLINTH else piece.y0
		return texture(
			makePart(
				name,
				Vector3.new(studs(piece.x1 - piece.x0), studs(piece.y1 - y0), thickStuds),
				origin * basis * CFrame.new(studs((piece.x0 + piece.x1) / 2 - centreU), studs((y0 + piece.y1) / 2), 0),
				SIDING,
				Enum.Material.SmoothPlastic
			),
			"siding_vinyl"
		) :: Part
	end
	-- the outer skin: a thin siding slab on the outside face of every piece, split around openings
	-- like the wall. The wall slab keeps the interior paint on its inside; the skin shows siding
	-- from outside. Skins carry no SurfaceId (SurfacePainter and RevealEffect skip them), no query
	-- (taps hit the wall) and the Skin attribute, which Cutaway cuts together with the wall.
	local outward = if basis.ZVector:Dot(Vector3.new(wall.normal.x, 0, wall.normal.z)) >= 0 then 1 else -1
	local skinOffset = outward * studs(t / 2 + SKIN / 2)
	local function skin(name: string, piece: Openings.Piece)
		local y0 = if piece.y0 <= 1e-6 then -PLINTH else piece.y0
		local sk = texture(
			makePart(
				name,
				Vector3.new(studs(piece.x1 - piece.x0), studs(piece.y1 - y0), studs(SKIN)),
				origin
					* basis
					* CFrame.new(studs((piece.x0 + piece.x1) / 2 - centreU), studs((y0 + piece.y1) / 2), skinOffset),
				SIDING,
				Enum.Material.SmoothPlastic
			),
			"siding_vinyl"
		) :: Part
		sk.CanQuery = false
		sk:SetAttribute("Skin", true)
		sk.Parent = wallModel
	end
	local full: Part? = nil
	local n = 1
	local surfaceParts: { BasePart } = {}
	for i, piece in fullPieces do
		skin(if i == biggest then "SkinFull" else "SkinFull_" .. i, piece)
	end
	for i, piece in stubPieces do
		skin(if i == 1 then "SkinStub" else "SkinStub_" .. i, piece)
	end
	for i, piece in fullPieces do
		local name = "Full"
		if i ~= biggest then
			n += 1
			name = "Full_" .. n
		end
		local part = place(name, piece)
		part:SetAttribute("SurfaceId", "wall_" .. wall.id)
		part.Parent = wallModel
		table.insert(surfaceParts, part)
		if i == biggest then
			full = part
		end
	end
	for i, piece in stubPieces do
		local stubPart = place(if i == 1 then "Stub" else "Stub_" .. i, piece)
		stubPart:SetAttribute("SurfaceId", "wall_" .. wall.id)
		stubPart.Parent = wallModel
		table.insert(surfaceParts, stubPart)
	end
	local trimModel = Instance.new("Model")
	trimModel.Name = "Trim"
	for i, o in Openings.sorted(list) do
		local lo, hi = o.along - o.width / 2, o.along + o.width / 2
		local head = math.min(Openings.head(o), house.wallHeight)
		local depth = t + 2 * FRAME_PROUD
		local function slab(tag: string, u0: number, u1: number, y0: number, y1: number, t2: number, color: Color3)
			local sp = makePart(
				("Trim_%d_%s"):format(i, tag),
				Vector3.new(studs(u1 - u0), studs(y1 - y0), studs(t2)),
				origin * basis * CFrame.new(studs((u0 + u1) / 2 - centreU), studs((y0 + y1) / 2), 0),
				color,
				Enum.Material.SmoothPlastic
			)
			sp.Parent = trimModel
			sp:SetAttribute("Trim", true)
			sp.CanQuery = false
			return sp
		end
		local function bar(tag: string, u0: number, u1: number, y0: number, y1: number)
			slab(tag, u0, u1, y0, y1, depth, TRIM_COLOR)
		end
		bar("Head", lo, hi, head - FRAME, head)
		bar("JambL", lo, lo + FRAME, o.sill, head - FRAME)
		bar("JambR", hi - FRAME, hi, o.sill, head - FRAME)
		if o.kind == "window" then
			bar("Sill", lo + FRAME, hi - FRAME, o.sill, o.sill + FRAME)
			local glass = slab(
				"Glass",
				lo + FRAME,
				hi - FRAME,
				o.sill + FRAME,
				head - FRAME,
				GLASS_THICK,
				if o.frosted == true then FROSTED_COLOR else GLASS_COLOR
			)
			glass.Material = if o.frosted == true then Enum.Material.SmoothPlastic else Enum.Material.Glass
			glass.Transparency = if o.frosted == true then FROSTED_TRANSPARENCY else GLASS_TRANSPARENCY
			glass.CastShadow = false
		else
			slab("Door", lo + FRAME, hi - FRAME, o.sill, head - FRAME, DOOR_THICK, DOOR_COLOR)
		end
	end
	if #trimModel:GetChildren() > 0 then
		trimModel.Parent = wallModel
	else
		trimModel:Destroy()
	end
	wallModel:SetAttribute("MidX", (wall.a.x + wall.b.x) / 2 + tangent.X * shift)
	wallModel:SetAttribute("MidZ", (wall.a.z + wall.b.z) / 2 + tangent.Z * shift)
	assert(full ~= nil, "wall " .. wall.id .. " has no solid piece")
	wallModel.PrimaryPart = full
	wallModel.Parent = root
	paint(surfaceParts, st.surfaces["wall_" .. wall.id], -worldNormal)
	return wallModel
end

-- Roof --------------------------------------------------------------------------------------------

type RoofShape = { ex0: number, ex1: number, ez0: number, ez1: number, yE: number, rise: number, half: number }

local function roofShape(house: Types.HouseDef): RoofShape
	local t = house.wallThickness
	local w, d = house.cells.x * G, house.cells.z * G
	local ex0, ex1 = -t - OVERHANG, w + t + OVERHANG
	local ez0, ez1 = -t - OVERHANG, d + t + OVERHANG
	local half = (ez1 - ez0) / 2
	assert(ex1 - ex0 > 2 * half, "HouseBuilder: hip roof needs a house longer than it is deep")
	-- The plate underside meets the wall tops at the outer wall face (OVERHANG in from the eave),
	-- so no slot shows round the house. The plate's vertical thickness is ROOF_THICK over the
	-- cosine of the slope; the slope is ROOF_RISE rise per metre in.
	local yE = house.wallHeight - ROOF_RISE * OVERHANG + ROOF_THICK * math.sqrt(1 + ROOF_RISE * ROOF_RISE)
	return { ex0 = ex0, ex1 = ex1, ez0 = ez0, ez1 = ez1, yE = yE, rise = ROOF_RISE * half, half = half }
end

-- Height (metres above the house origin) of the roof's top surface over (x, z), nil outside the
-- eaves. The hip roof is the lowest of its four planes.
function HouseBuilder.roofSurfaceY(house: Types.HouseDef, x: number, z: number): number?
	local r = roofShape(house)
	if x < r.ex0 or x > r.ex1 or z < r.ez0 or z > r.ez1 then
		return nil
	end
	local d = math.min(x - r.ex0, r.ex1 - x, z - r.ez0, r.ez1 - z)
	return r.yE + r.rise * math.min(d, r.half) / r.half
end

local function toStuds3(v: Vector3): Vector3
	return v / Units.METERS_PER_STUD
end

-- A flat plate on a roof plane: x along the eave, n the outward normal, vLen the slope length.
local function roofRect(
	parent: Instance,
	origin: CFrame,
	name: string,
	topMid: Vector3,
	xLen: number,
	vLen: number,
	n: Vector3
)
	local pos = topMid - n * (ROOF_THICK / 2)
	local p = makePart(
		name,
		Vector3.new(studs(xLen), studs(ROOF_THICK), studs(vLen)),
		origin * CFrame.fromMatrix(toStuds3(pos), Vector3.xAxis, n),
		ROOF_COLOR,
		Enum.Material.SmoothPlastic
	)
	texture(p, "shingle_asphalt")
	p.Parent = parent
end

-- A right triangle plate in a roof plane: the right angle at P, legs along u (uLen) and v (vLen),
-- both metres and perpendicular. Built from a thin WedgePart: its profile is the right triangle
-- with the right angle at the bottom back (verified analytically against the WedgePart's
-- orientation; the engine spec raycasts the roof as a second check).
local function roofTri(
	parent: Instance,
	origin: CFrame,
	name: string,
	P: Vector3,
	u: Vector3,
	uLen: number,
	v: Vector3,
	vLen: number
)
	local n = u:Cross(v)
	local pos = P + v * (vLen / 2) + u * (uLen / 2)
	local down = if n.Y >= 0 then -n else n
	pos += down * (ROOF_THICK / 2)
	local w = Instance.new("WedgePart")
	w.Name = name
	w.Anchored = true
	w.CanTouch = false
	w.Size = Vector3.new(studs(ROOF_THICK), studs(vLen), studs(uLen))
	w.CFrame = origin * CFrame.fromMatrix(toStuds3(pos), n, v, -u)
	w.Color = ROOF_COLOR
	w.Material = Enum.Material.SmoothPlastic
	texture(w, "shingle_asphalt")
	w.Parent = parent
end

local function buildRoof(st: State, root: Model): Model
	local house = st.house
	local origin = st.origin
	local r = roofShape(house)
	local roof = Instance.new("Model")
	roof.Name = "Roof"
	roof:SetAttribute("Roof", true)
	CollectionService:AddTag(roof, "Roof")
	local zc = (r.ez0 + r.ez1) / 2
	local half, rise, yE = r.half, r.rise, r.yE
	local s = math.sqrt(half * half + rise * rise)
	-- two long slopes: a rectangle between the hip lines, plus a triangle at each end
	for _, south in { true, false } do
		local sign = if south then 1 else -1
		local tag = if south then "S" else "N"
		local zEave = if south then r.ez0 else r.ez1
		local v = Vector3.new(0, rise, sign * half) / s
		local n = Vector3.new(0, half, -sign * rise) / s
		local xa, xb = r.ex0 + half, r.ex1 - half
		local mid = Vector3.new((xa + xb) / 2, yE + rise / 2, (zEave + zc) / 2)
		roofRect(roof, origin, "Slope" .. tag, mid, xb - xa, s, n)
		roofTri(roof, origin, "Corner" .. tag .. "W", Vector3.new(xa, yE, zEave), -Vector3.xAxis, half, v, s)
		roofTri(roof, origin, "Corner" .. tag .. "E", Vector3.new(xb, yE, zEave), Vector3.xAxis, half, v, s)
	end
	-- hip ends: two right triangles each, right angle at the middle of the eave
	local vWest = Vector3.new(half, rise, 0) / s
	local vEast = Vector3.new(-half, rise, 0) / s
	roofTri(roof, origin, "HipWN", Vector3.new(r.ex0, yE, zc), Vector3.zAxis, half, vWest, s)
	roofTri(roof, origin, "HipWS", Vector3.new(r.ex0, yE, zc), -Vector3.zAxis, half, vWest, s)
	roofTri(roof, origin, "HipEN", Vector3.new(r.ex1, yE, zc), Vector3.zAxis, half, vEast, s)
	roofTri(roof, origin, "HipES", Vector3.new(r.ex1, yE, zc), -Vector3.zAxis, half, vEast, s)
	roof.Parent = root
	return roof
end

-- Lot ---------------------------------------------------------------------------------------------

-- The garage's east edge: flush with the house's outer east face when it lines up with the house.
local function garageEastX(house: Types.HouseDef, garage: Types.LotRect): number
	local east = garage.x + garage.w
	if math.abs(east - house.cells.x * G) < 1e-6 then
		return east + house.wallThickness
	end
	return east
end

local function buildLot(st: State, root: Model)
	local house = st.house
	local origin = st.origin
	local lot = house.lot
	local t = house.wallThickness
	local w = house.cells.x * G
	local houseX = lot.houseX or (lot.width - w) / 2
	local x0, x1 = -houseX, lot.width - houseX
	local zFront, zBack = -lot.frontYard, lot.depth - lot.frontYard
	local folder = Instance.new("Folder")
	folder.Name = "Lot"
	local function lb(
		name: string,
		ax0: number,
		ax1: number,
		y0: number,
		y1: number,
		az0: number,
		az1: number,
		color: Color3,
		material: Enum.Material
	): Part
		local part = box(folder, origin, name, ax0, ax1, y0, y1, az0, az1, color, material)
		local id = lotTexture(name)
		if id ~= nil then
			texture(part, id)
		end
		return part
	end
	lb("Lawn", x0, x1, LAWN_TOP - 0.3, LAWN_TOP, zFront, zBack, LAWN_COLOR, Enum.Material.Grass)
	-- street and sidewalk past the front yard
	lb(
		"Sidewalk",
		x0,
		x1,
		LAWN_TOP - 0.3,
		LAWN_TOP + 0.04,
		zFront - SIDEWALK_WIDTH,
		zFront,
		CONCRETE,
		Enum.Material.Concrete
	)
	lb(
		"Street",
		x0,
		x1,
		LAWN_TOP - 0.3,
		LAWN_TOP + 0.02,
		zFront - SIDEWALK_WIDTH - STREET_WIDTH,
		zFront - SIDEWALK_WIDTH,
		ASPHALT,
		Enum.Material.Asphalt
	)
	-- path to the front door (the exterior door on the south side)
	-- the first street side door that is not the garage door
	local doorX: number? = nil
	for _, wall in house.exterior do
		if wall.normal.z < 0 then
			for _, o in wall.openings or {} do
				local ox = wall.a.x + (if wall.b.x >= wall.a.x then o.along else -o.along)
				local inGarage = lot.garage ~= nil and ox >= lot.garage.x and ox <= lot.garage.x + lot.garage.w
				if o.kind == "door" and doorX == nil and not inGarage then
					doorX = ox
				end
			end
		end
	end
	if doorX ~= nil then
		lb(
			"Path",
			doorX - PATH_WIDTH / 2,
			doorX + PATH_WIDTH / 2,
			LAWN_TOP - 0.3,
			LAWN_TOP + 0.04,
			zFront,
			-t,
			CONCRETE,
			Enum.Material.Concrete
		)
	end
	local garage = lot.garage
	if garage ~= nil then
		-- driveway from the garage door to the street edge
		lb(
			"Driveway",
			garage.x,
			garage.x + garage.w,
			LAWN_TOP - 0.3,
			LAWN_TOP + 0.04,
			zFront,
			garage.z,
			CONCRETE,
			Enum.Material.Concrete
		)
		-- closed shell: side walls, a front wall with the door panel, floor and roof
		local gm = Instance.new("Model")
		gm.Name = "Garage"
		local gx0, gx1 = garage.x, garageEastX(house, garage)
		local gz0, gz1 = garage.z, -t
		local function gp(
			name: string,
			ax0: number,
			ax1: number,
			y0: number,
			y1: number,
			az0: number,
			az1: number,
			color: Color3
		)
			local part = box(gm, origin, name, ax0, ax1, y0, y1, az0, az1, color, Enum.Material.SmoothPlastic)
			if color == SIDING then
				texture(part, "siding_vinyl")
			end
		end
		local top = house.wallHeight
		gp("WallW", gx0, gx0 + t, -PLINTH, top, gz0, gz1, SIDING)
		gp("WallE", gx1 - t, gx1, -PLINTH, top, gz0, gz1, SIDING)
		local openW, openH = math.min(4.8, garage.w - 2 * t - 0.4), 2.1
		local cx = (gx0 + gx1) / 2
		local o0, o1 = cx - openW / 2, cx + openW / 2
		gp("FrontL", gx0 + t, o0, -PLINTH, top, gz0, gz0 + t, SIDING)
		gp("FrontR", o1, gx1 - t, -PLINTH, top, gz0, gz0 + t, SIDING)
		gp("FrontHead", o0, o1, openH, top, gz0, gz0 + t, SIDING)
		gp("DoorPanel", o0, o1, -PLINTH, openH, gz0 + t / 4, gz0 + t * 3 / 4, WHITE)
		gp("Floor", gx0 + t, gx1 - t, -FOUND_DEPTH, -0.04, gz0 + t, gz1, CONCRETE)
		gm.Parent = folder
	end
	-- fence around the side and back yard
	local fenceT = 0.05
	lb("FenceW", x0 - fenceT, x0, LAWN_TOP, FENCE_HEIGHT, 0, zBack, FENCE_COLOR, Enum.Material.WoodPlanks)
	lb("FenceE", x1, x1 + fenceT, LAWN_TOP, FENCE_HEIGHT, 0, zBack, FENCE_COLOR, Enum.Material.WoodPlanks)
	lb(
		"FenceN",
		x0 - fenceT,
		x1 + fenceT,
		LAWN_TOP,
		FENCE_HEIGHT,
		zBack,
		zBack + fenceT,
		FENCE_COLOR,
		Enum.Material.WoodPlanks
	)
	lb(
		"FenceRailW",
		x0 - 2 * fenceT,
		x0 + fenceT,
		FENCE_HEIGHT,
		FENCE_HEIGHT + 0.06,
		0,
		zBack,
		FENCE_COLOR,
		Enum.Material.WoodPlanks
	)
	lb(
		"FenceRailE",
		x1 - fenceT,
		x1 + 2 * fenceT,
		FENCE_HEIGHT,
		FENCE_HEIGHT + 0.06,
		0,
		zBack,
		FENCE_COLOR,
		Enum.Material.WoodPlanks
	)
	lb(
		"FenceRailN",
		x0 - 2 * fenceT,
		x1 + 2 * fenceT,
		FENCE_HEIGHT,
		FENCE_HEIGHT + 0.06,
		zBack - fenceT,
		zBack + 2 * fenceT,
		FENCE_COLOR,
		Enum.Material.WoodPlanks
	)
	-- deck behind the dining room, with a rail on its three open sides
	local deck = lot.deck
	if deck ~= nil then
		local dz0 = deck.z + t
		local dz1 = deck.z + deck.d
		-- the boards are the floor_deck floor piece (top at y 0), built with the other floors
		local rt, rh = 0.06, 0.95
		lb("DeckRailN", deck.x, deck.x + deck.w, rh - rt, rh, dz1 - rt, dz1, WHITE, Enum.Material.SmoothPlastic)
		lb("DeckRailW", deck.x, deck.x + rt, rh - rt, rh, dz0, dz1, WHITE, Enum.Material.SmoothPlastic)
		lb(
			"DeckRailE",
			deck.x + deck.w - rt,
			deck.x + deck.w,
			rh - rt,
			rh,
			dz0,
			dz1,
			WHITE,
			Enum.Material.SmoothPlastic
		)
		local pt = Units.DECK_RAIL
		for i, px in { deck.x, deck.x + deck.w - pt } do
			lb("DeckPostN" .. i, px, px + pt, 0, rh, dz1 - pt, dz1, WHITE, Enum.Material.SmoothPlastic)
			lb("DeckPostS" .. i, px, px + pt, 0, rh, dz0, dz0 + pt, WHITE, Enum.Material.SmoothPlastic)
		end
	end
	folder.Parent = root
end

local function buildGarageRoof(st: State, roof: Model)
	local garage = st.house.lot.garage
	if garage == nil then
		return
	end
	local t = st.house.wallHeight
	local p = box(
		roof,
		st.origin,
		"GarageRoof",
		garage.x - OVERHANG / 2,
		garageEastX(st.house, garage) + OVERHANG / 2,
		t,
		t + 0.15,
		garage.z - OVERHANG,
		-st.house.wallThickness,
		ROOF_COLOR,
		Enum.Material.SmoothPlastic
	)
	p.Name = "GarageRoof"
	texture(p, "shingle_asphalt")
end

-- Build and update ----------------------------------------------------------------------------------

local function surfacesOf(list: Surfaces?): Surfaces
	return list or {}
end

local function sync(st: State, root: Model, graph: RoomGraph.Graph, edits: Types.WallEdits): { [string]: boolean }
	local touched: { [string]: boolean } = {}
	local house = st.house

	-- floors and thresholds
	local wanted: { [string]: { Types.CellRect } } = {}
	local outdoorOf: { [string]: boolean? } = {}
	for _, list in graph.floorPieces do
		for _, piece in list do
			wanted[piece.id] = piece.rects
			outdoorOf[piece.id] = piece.outdoor
		end
	end
	for id in st.floorSig do
		if wanted[id] == nil then
			destroyAll(st.floorParts[id])
			st.floorParts[id] = nil
			st.floorSig[id] = nil
			touched[id] = true
		end
	end
	for id, rects in wanted do
		local sig = rectsSig(rects) .. "#" .. surfaceSig(st.surfaces[id])
		if st.floorSig[id] ~= sig then
			destroyAll(st.floorParts[id])
			buildFloorPiece(st, id, rects, outdoorOf[id] == true)
			st.floorSig[id] = sig
			touched[id] = true
		end
	end
	-- ceilings: one piece above every floor piece, same rectangles
	local wantedCeilings: { [string]: { Types.CellRect } } = {}
	for id, rects in wanted do
		local ceilingId = if outdoorOf[id] == true then nil else CeilingId.fromFloor(id)
		if ceilingId ~= nil then
			wantedCeilings[ceilingId] = rects
		end
	end
	for id in st.ceilingSig do
		if wantedCeilings[id] == nil then
			destroyAll(st.ceilingParts[id])
			st.ceilingParts[id] = nil
			st.ceilingSig[id] = nil
			touched[id] = true
		end
	end
	for id, rects in wantedCeilings do
		local sig = rectsSig(rects) .. "#" .. surfaceSig(st.surfaces[id])
		if st.ceilingSig[id] ~= sig then
			destroyAll(st.ceilingParts[id])
			buildCeilingPiece(st, id, rects)
			st.ceilingSig[id] = sig
			touched[id] = true
		end
	end
	local doors = doorRects(graph.map)
	for doorId in st.thresholdSig do
		if doors[doorId] == nil then
			destroyAll(st.thresholdParts[doorId])
			st.thresholdParts[doorId] = nil
			st.thresholdSig[doorId] = nil
			local old = st.thresholdPiece[doorId]
			if old ~= nil then
				touched[old] = true
			end
			st.thresholdPiece[doorId] = nil
		end
	end
	for doorId, r in doors do
		local pieceId = RoomGraph.thresholdPiece(graph, doorId)
		local sig = rectsSig({ r }) .. "#" .. tostring(pieceId) .. "#" .. surfaceSig(st.surfaces[pieceId or ""])
		if st.thresholdSig[doorId] ~= sig then
			destroyAll(st.thresholdParts[doorId])
			buildThreshold(st, doorId, r, pieceId)
			st.thresholdSig[doorId] = sig
			st.thresholdPiece[doorId] = pieceId
			if pieceId ~= nil then
				touched[pieceId] = true
			end
		end
	end

	-- runs
	local owner = ownersOf(graph.map)
	local seen: { [string]: boolean } = {}
	for _, run in graph.map.runs do
		seen[run.id] = true
		local p = planOf(graph, owner, run, st.surfaces)
		if st.runSig[run.id] ~= p.sig then
			local old = st.runInst[run.id]
			if old ~= nil then
				old:Destroy()
			end
			for _, id in st.runPieces[run.id] or {} do
				touched[id] = true
			end
			st.runInst[run.id] = buildRun(st, root, graph, run, p)
			st.runSig[run.id] = p.sig
			st.runPieces[run.id] = p.pieces
			for _, id in p.pieces do
				touched[id] = true
			end
		end
	end
	for id in st.runSig do
		if not seen[id] then
			local old = st.runInst[id]
			if old ~= nil then
				old:Destroy()
			end
			for _, pid in st.runPieces[id] or {} do
				touched[pid] = true
			end
			st.runInst[id] = nil
			st.runSig[id] = nil
			st.runPieces[id] = nil
		end
	end

	-- beams of removed load bearing start runs
	local beams: { [string]: Types.RunDef } = {}
	for _, def in house.runs do
		if def.loadBearing == true and edits.removed[def.id] == true then
			beams[def.id] = def
		end
	end
	local supports = HouseGeo.supports(house, edits, graph.map)
	for id in st.beamSig do
		if beams[id] == nil then
			destroyAll({ st.beamInst[id] })
			st.beamInst[id] = nil
			st.beamSig[id] = nil
		end
	end
	for id, def in beams do
		local sig = beamSigOf(def, graph.map, supports)
		if st.beamSig[id] ~= sig then
			destroyAll({ st.beamInst[id] })
			st.beamInst[id] = buildBeam(st, root, def, graph.map, supports)
			st.beamSig[id] = sig
		end
	end
	return touched
end

-- Builds the whole house and lot into `model` (an empty Model, normally parented to the plot).
-- surfaces maps surface ids to their start looks (the house's startSurfaces plus strips); parts
-- are painted from it at creation. origin is the plot origin, house cell (0, 0) at its corner.
function HouseBuilder.build(
	model: Model,
	house: Types.HouseDef,
	edits: Types.WallEdits,
	surfaces: Surfaces?,
	origin: CFrame?
)
	assert(states[model] == nil, "HouseBuilder.build: model already built")
	local at = origin or CFrame.new()
	local floors = Instance.new("Folder")
	floors.Name = "Floors"
	local ceilings = Instance.new("Folder")
	ceilings.Name = "Ceilings"
	local st: State = {
		house = house,
		origin = at,
		surfaces = surfacesOf(surfaces),
		floors = floors,
		floorSig = {},
		floorParts = {},
		ceilings = ceilings,
		ceilingSig = {},
		ceilingParts = {},
		thresholdSig = {},
		thresholdParts = {},
		thresholdPiece = {},
		runSig = {},
		runInst = {},
		runPieces = {},
		beamSig = {},
		beamInst = {},
		extSig = {},
		extInst = {},
	}
	states[model] = st
	model.Destroying:Once(function()
		states[model] = nil
	end)
	local t = house.wallThickness
	local w, d = house.cells.x * G, house.cells.z * G
	local foundation =
		box(model, at, "Foundation", -t, w + t, -FOUND_DEPTH, -FLOOR_T, -t, d + t, CONCRETE, Enum.Material.Concrete)
	foundation:SetAttribute("Foundation", true)
	floors.Parent = model
	ceilings.Parent = model
	local graph = RoomGraph.build(house, edits)
	sync(st, model, graph, edits)
	for _, wall in house.exterior do
		st.extInst[wall.id] = buildExterior(st, model, wall, graph)
		st.extSig[wall.id] = exteriorSig(wall, graph)
	end
	local roof = buildRoof(st, model)
	buildGarageRoof(st, roof)
	buildLot(st, model)
end

-- Rebuilds what changed between two edit sets. Returns the surface ids whose parts were recreated
-- (the caller repaints those from the state's surfaces). surfaces, when given, replaces the start
-- looks, so floor pieces and faces whose look changed are recreated too.
-- oldEdits is kept for the caller's symmetry and not read: the state remembers what it built.
-- graph, when given, must be RoomGraph.build(house, newEdits) (HouseGeo.build(...).graph), so the
-- caller that already has the geometry does not build the room graph twice.
function HouseBuilder.update(
	model: Model,
	_oldEdits: Types.WallEdits,
	newEdits: Types.WallEdits,
	surfaces: Surfaces?,
	graph: RoomGraph.Graph?
): { [string]: boolean }
	local st = states[model]
	assert(st ~= nil, "HouseBuilder.update: model was not built by HouseBuilder.build")
	if surfaces ~= nil then
		st.surfaces = surfaces
	end
	local g = graph or RoomGraph.build(st.house, newEdits)
	local touched = sync(st, model, g, newEdits)
	-- exterior walls are split at the edges of the rooms along them: rebuild the ones whose rooms
	-- changed, so an update equals a fresh build
	for _, wall in st.house.exterior do
		local sig = exteriorSig(wall, g)
		if st.extSig[wall.id] ~= sig then
			local old = st.extInst[wall.id]
			if old ~= nil then
				old:Destroy()
			end
			st.extInst[wall.id] = buildExterior(st, model, wall, g)
			st.extSig[wall.id] = sig
			touched["wall_" .. wall.id] = true
		end
	end
	return touched
end

-- Number of BasePart descendants of a built model (the part budget).
function HouseBuilder.partCount(model: Instance): number
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name ~= "Flaw" then
			n += 1
		end
	end
	return n
end

return HouseBuilder
