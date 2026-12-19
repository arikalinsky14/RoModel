--!strict
local T = require("../T")
local Types = require("../../src/shared/Types")
local House = require("../../src/shared/house/House1994")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local RoomGraph = require("../../src/shared/house/RoomGraph")
local CellMap = require("../../src/shared/house/CellMap")
local Grid = require("../../src/shared/placement/Grid")
local Recipe = require("../../src/shared/furniture/Recipe")
local Units = require("../../src/shared/Units")

local GRID = Units.GRID

local function edits(removed: { string }): Types.WallEdits
	local e = CellMap.noEdits()
	for _, id in removed do
		e.removed[id] = true
	end
	return e
end

local function rectsOf(geo: HouseGeo.Geo, roomId: string): { Types.RoomRect }
	local out: { Types.RoomRect } = {}
	for _, r in geo.zone.rooms do
		if r.id == roomId then
			table.insert(out, r)
		end
	end
	return out
end

local function wallIds(geo: HouseGeo.Geo): { string }
	local out: { string } = {}
	for _, w in geo.zone.walls do
		table.insert(out, w.id)
	end
	return out
end

local function box(cx: number, cz: number, w: number, d: number): { Types.Vec2 }
	return Grid.corners({ x = cx, z = cz }, { x = w, z = d }, 0)
end

return function(t: T.Api)
	t.test("geometry comes from the house: thicknesses, heights and zone id", function()
		local geo = HouseGeo.build(House)
		t.eq(geo.zone.wallThickness, House.wallThickness)
		t.eq(geo.zone.interiorThickness, House.interiorThickness)
		t.eq(geo.zone.stubHeight, House.stubHeight)
		t.eq(geo.zone.wallHeight, House.wallHeight)
		t.eq(geo.zone.zoneId, House.defaultScope)
		local other = table.clone(House)
		other.wallThickness = 0.2
		other.stubHeight = 0.3
		other.interiorThickness = 0.3
		other.defaultScope = "bath"
		local g2 = HouseGeo.build(other)
		t.eq(g2.zone.wallThickness, 0.2)
		t.eq(g2.zone.stubHeight, 0.3)
		t.eq(g2.zone.interiorThickness, 0.3)
		t.eq(g2.zone.zoneId, "bath")
	end)

	t.test("virtual wall ids are run/face/room/startCell and deterministic", function()
		local a, b = HouseGeo.build(House), HouseGeo.build(House)
		t.eq(wallIds(a), wallIds(b))
		local seen: { [string]: boolean } = {}
		local virtual = 0
		for _, w in a.zone.walls do
			t.ok(not seen[w.id], "unique " .. w.id)
			seen[w.id] = true
			if w.run ~= nil then
				virtual += 1
				t.eq(w.interior, nil)
				local startCell = if w.normal.z ~= 0 then w.a.x / GRID else w.a.z / GRID
				t.eq(w.id, ("%s/%s/%s/%d"):format(w.run, w.face :: string, w.room, math.floor(startCell + 0.5)))
			end
		end
		t.ok(virtual > 40, "run faces became walls")
		-- a stretch starts at the first cell after a doorway: w_dining_kitchen has a door at 11 to 16
		t.ok(seen["w_dining_kitchen/a/dining/29"])
		t.ok(seen["w_dining_kitchen/a/dining/46"])
		t.ok(seen["w_dining_kitchen/b/kitchen/29"])
	end)

	t.test("edits change the rooms and the wall ids", function()
		local plain = HouseGeo.build(House)
		t.eq(#rectsOf(plain, "kitchen"), 1)
		-- removing the living to dining bearing run joins them; the merged room takes the id of the
		-- first seed in house data order, which is dining
		local e = edits({ "w_ridge_dl" })
		local geo = HouseGeo.build(House, e)
		t.eq(#rectsOf(geo, "living"), 0, "living merged into dining")
		t.eq(#rectsOf(geo, "dining"), 2, "an L shaped room is two rects")
		-- no wall segment of the removed run remains and the plain ids are untouched
		for _, w in geo.zone.walls do
			t.ok(w.run ~= "w_ridge_dl", w.id)
		end
		t.eq(wallIds(HouseGeo.build(House, e)), wallIds(geo), "deterministic for (house, edits)")
		t.eq(wallIds(HouseGeo.build(House, CellMap.noEdits())), wallIds(plain), "no edits equals nil edits")
		-- an added wall adds virtual walls with its own run id
		local added = CellMap.noEdits()
		table.insert(added.added, { id = "n1", a = { x = 70, z = 40 }, b = { x = 70, z = 50 } })
		local g3 = HouseGeo.build(House, added)
		local has = false
		for _, w in g3.zone.walls do
			if w.run == "n1" then
				has = true
			end
		end
		t.ok(has)
	end)

	t.test("every doorway keeps 0.8 m clear on both sides, and closing one drops the strips", function()
		local geo = HouseGeo.build(House)
		t.eq(#(geo.zone.clearances :: { Types.Clearance }), #House.doors * 2)
		local closed = CellMap.noEdits()
		closed.closed["d_bath_hall"] = true
		local g2 = HouseGeo.build(House, closed)
		t.eq(#(g2.zone.clearances :: { Types.Clearance }), (#House.doors - 1) * 2)
		-- the d_bath_hall strips: 0.8 m deep each side of the wall at x = 3.0, door z 3.45 to 4.2
		local fp = { x = 0.4, z = 0.4 }
		local function hits(cx: number, cz: number): number
			local c = box(cx, cz, fp.x, fp.z)
			local corners = c
			return #Grid.blockingOpenings(
				geo.zone,
				{ id = "x", itemId = "x", swatch = 1, cellX = 0, cellZ = 0, rot = 0 },
				"floor",
				{ x = cx, z = cz },
				fp,
				corners,
				0.5,
				0
			)
		end
		t.ok(hits(2.6, 3.8) > 0, "bath side of the door")
		t.ok(hits(3.5, 3.8) > 0, "hall side of the door")
		t.eq(hits(1.2, 3.8), 0, "far from the door")
		t.eq(hits(2.6, 3.0 + 1.0), hits(2.6, 4.0), "same spot")
	end)

	t.test("a removed load bearing run leaves post cells that block items, a wall back over one frees it", function()
		local function supportsOf(e: Types.WallEdits): { HouseGeo.Support }
			return HouseGeo.supports(House, e, HouseGeo.build(House, e).graph.map)
		end
		t.eq(#supportsOf(CellMap.noEdits()), 0, "nothing removed, no supports")
		local removed = edits({ "w_dining_kitchen" })
		local sup = supportsOf(removed)
		t.eq(#sup, 2, "28 cells: two end posts, no column")
		t.eq(sup[1].x, 58)
		t.eq(sup[1].z, 29)
		t.eq(sup[2].z, 56)
		local geo = HouseGeo.build(House, removed)
		local function blocked(g: HouseGeo.Geo, cx: number, cz: number): boolean
			local fp = { x = 0.1, z = 0.1 }
			local hits = Grid.blockingOpenings(
				g.zone,
				{ id = "x", itemId = "x", swatch = 1, cellX = 0, cellZ = 0, rot = 0 },
				"floor",
				{ x = cx, z = cz },
				fp,
				box(cx, cz, fp.x, fp.z),
				0.5,
				0
			)
			return #hits > 0
		end
		t.ok(blocked(geo, 58.5 * GRID, 29.5 * GRID), "post cell")
		t.ok(blocked(geo, 58.5 * GRID, 56.5 * GRID), "far post cell")
		t.ok(not blocked(geo, 58.5 * GRID, 40.5 * GRID), "mid span stays free")
		-- a wall added over the first post cell takes that post away
		local walled = edits({ "w_dining_kitchen" })
		table.insert(walled.added, { id = "t_wall", a = { x = 58, z = 29 }, b = { x = 58, z = 40 } })
		local sup2 = supportsOf(walled)
		t.eq(#sup2, 1, "one post left")
		t.eq(sup2[1].z, 56)
		t.ok(not blocked(HouseGeo.build(House, walled), 58.5 * GRID, 29.5 * GRID), "walled cell is not a post")
		-- a run longer than 4.2 m gets a mid column
		local long = table.clone(House)
		local runs = table.clone(House.runs)
		for i, r in runs do
			if r.id == "w_ridge_dl" then
				local c = table.clone(r)
				c.b = { x = 60, z = r.b.z }
				runs[i] = c
			end
		end
		long.runs = runs
		local e2 = edits({ "w_ridge_dl" })
		local sup3 = HouseGeo.supports(long, e2, HouseGeo.build(long, e2).graph.map)
		local roles: { string } = {}
		for _, sp in sup3 do
			table.insert(roles, sp.role)
		end
		t.ok(table.find(roles, "column") ~= nil, "mid column on a long opening")
	end)

	t.test("Grid.inBounds takes a footprint that spans the rects of one merged room", function()
		local geo = HouseGeo.build(House, edits({ "w_ridge_dl" }))
		local z = geo.zone
		-- the old living room x 4.5 to 9.9, z 0 to 4.2 and the old dining x 4.5 to 8.7, z 4.2 to 8.55
		t.ok(Grid.inBounds(box(6.0, 4.2, 1.0, 1.0), z), "straddles the two rects")
		t.ok(Grid.inBounds(box(6.0, 2.0, 1.0, 1.0), z), "inside the first")
		t.ok(Grid.inBounds(box(6.0, 6.0, 1.0, 1.0), z), "inside the second")
		t.ok(not Grid.inBounds(box(9.3, 4.2, 1.0, 1.0), z), "the notch east of the old dining room")
		t.ok(not Grid.inBounds(box(4.0, 4.2, 1.0, 1.0), z), "through the west wall")
		-- kitchen is a different room: no footprint may cross into it
		t.ok(not Grid.inBounds(box(9.3, 6.0, 1.0, 1.0), z), "into the wall to the kitchen")
	end)

	t.test("Grid.inBounds rejects a footprint whose corners are inside but whose middle is not", function()
		-- a U: two columns joined by a bottom row, one room id
		local function rect(x: number, z: number, w: number, d: number): Types.RoomRect
			return { id = "u", name = "U", min = { x = x, z = z }, size = { x = w, z = d } }
		end
		local zone = {
			rooms = { rect(0, 0, 1, 3), rect(2, 0, 1, 3), rect(0, 0, 3, 1) },
			walls = {},
			interiorThickness = 0.15,
		}
		-- spans the hole at the top of the U
		t.ok(not Grid.inBounds(box(1.5, 2.5, 2.4, 0.6), zone), "across the hole")
		t.ok(Grid.inBounds(box(1.5, 0.5, 2.4, 0.6), zone), "along the bottom row")
		t.ok(Grid.inBounds(box(0.5, 1.5, 0.6, 2.4), zone), "up the left column")
		-- a turned footprint inside the bottom row stays in
		local turned = Grid.corners({ x = 1.5, z = 0.5 }, { x = 0.8, z = 0.2 }, 3)
		t.ok(Grid.inBounds(turned, zone), "turned in the row")
		t.ok(not Grid.inBounds({}, zone))
	end)

	t.test("a wall item resolves by run and face, or by virtual id", function()
		local geo = HouseGeo.build(House)
		local cab = Recipe.footprintOf("cab_base60_shaker") :: Types.Vec2
		-- kitchen side of the laundry to kitchen run, west stretch x 12.15 to 12.75
		local p: Types.Placement = {
			id = "p",
			itemId = "cab_base60_shaker",
			swatch = 1,
			cellX = 83,
			cellZ = 31,
			rot = 12,
			wall = "w_laundry_kitchen",
			face = "b",
		}
		local w = Grid.wallFor(geo.zone, p)
		t.ok(w ~= nil)
		t.eq((w :: Types.Wall).id, "w_laundry_kitchen/b/kitchen/81")
		t.eq(Grid.localise(geo.zone, p).wall, "w_laundry_kitchen/b/kitchen/81")
		t.eq(Grid.localise(geo.zone, p).face, nil)
		local c = Grid.center(p, cab, geo.zone) :: Types.Vec2
		local v = Grid.localise(geo.zone, p) :: Types.Placement
		local c2 = Grid.center(v, cab, geo.zone) :: Types.Vec2
		t.near(c.x, c2.x, 1e-9)
		t.near(c.z, c2.z, 1e-9)
		t.eq((Grid.check(geo.zone, Recipe.footprintOf, {}, p, nil, Recipe.mountInfo)), "ok")
		t.eq((Grid.check(geo.zone, Recipe.footprintOf, {}, v, nil, Recipe.mountInfo)), "ok")
		-- without a face a run id names nothing; the wrong face, a cell off the run and an unknown run fail
		local noFace = table.clone(p)
		noFace.face = nil
		t.eq(Grid.wallFor(geo.zone, noFace), nil)
		local wrong = table.clone(p)
		wrong.cellX = 140
		t.eq(Grid.wallFor(geo.zone, wrong), nil)
		local unknown = table.clone(p)
		unknown.wall = "w_nowhere"
		t.eq(Grid.wallFor(geo.zone, unknown), nil)
		-- exterior walls need no face
		local ext = Grid.wallFor(
			geo.zone,
			{ id = "e", itemId = "x", swatch = 1, cellX = 70, cellZ = 55, rot = 0, wall = "ex_n_kitchen" }
		)
		t.eq((ext :: Types.Wall).id, "ex_n_kitchen")
	end)

	t.test("RoomGraph.facePieces: one piece for one room, one per room for a split face", function()
		local g = RoomGraph.build(House, CellMap.noEdits())
		local one = RoomGraph.facePieces(g.faces["wall_w_east_b_a"])
		t.eq(#one, 1)
		t.eq(one[1].id, "wall_w_east_b_a")
		t.eq(one[1].room, "kitchen")
		local many = RoomGraph.facePieces(g.faces["wall_w_hall_south_a"])
		local ids: { string } = {}
		for _, piece in many do
			table.insert(ids, piece.id)
		end
		t.eq(ids, { "wall_w_hall_south_a@laundry", "wall_w_hall_south_a@closet_main", "wall_w_hall_south_a@ensuite" })
		-- removing the wall between bath and hall makes the tub wall face one room only
		local e = edits({ "w_bath_hall" })
		local g2 = RoomGraph.build(House, e)
		t.eq(#RoomGraph.facePieces(g2.faces["wall_w_baths_bed3_a"]), 1)
		t.eq(RoomGraph.facePieces(g2.faces["wall_w_baths_bed3_a"])[1].id, "wall_w_baths_bed3_a")
		t.eq(RoomGraph.thresholdPiece(g2, "d_bath_hall"), nil, "a removed run leaves no doorway")
	end)
end
