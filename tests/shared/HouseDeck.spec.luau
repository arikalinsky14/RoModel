--!strict
-- Phase 7 task 1: the deck is an outdoor room beside the grid. Everything that existed before it
-- (room ids, room cells, start items, start surfaces with condition and flaw, seeds, runs, doors,
-- exterior walls and openings, the living and bath scopes and the kitchen fixes) must stay as it
-- was: the fingerprints below were taken from the house before the deck was added.
local T = require("../T")
local Types = require("../../src/shared/Types")
local RoomGraph = require("../../src/shared/house/RoomGraph")
local House = require("../../src/shared/house/House1994")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local HouseCheck = require("../../src/shared/house/HouseCheck")
local CellMap = require("../../src/shared/house/CellMap")
local Catalog = require("../../src/shared/furniture/Catalog")
local Zones = require("../../src/shared/zones/Zones")
local HouseState = require("../../src/shared/house/HouseState")
local TourShot = require("../../src/shared/round/TourShot")
local BotPlanner = require("../../src/shared/round/BotPlanner")

local function copy(v: any): any
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in v do
		out[k] = copy(x)
	end
	return out
end

local function hash(parts: { string }): number
	local h = 5381
	for _, s in parts do
		for i = 1, #s do
			h = (h * 33 + string.byte(s, i)) % 2147483629
		end
		h = (h * 33 + 124) % 2147483629
	end
	return h
end
local function fingerprint()
	local geo = HouseGeo.build(House)
	local g = geo.graph
	local rooms = {}
	for _, r in g.rooms do
		if r.id ~= "deck" then
			table.insert(rooms, r.id .. ":" .. #r.cells)
		end
	end
	table.sort(rooms)
	local cells = {}
	for z = 0, House.cells.z - 1 do
		for x = 0, House.cells.x - 1 do
			table.insert(cells, RoomGraph.roomAt(g, x, z) or "-")
		end
	end
	local items = {}
	for _, p in House.startItems do
		table.insert(items, p.id .. "=" .. p.itemId .. "@" .. p.cellX .. "," .. p.cellZ)
	end
	local surfaces = {}
	for _, s in House.startSurfaces do
		if s.id ~= "floor_deck" then
			table.insert(
				surfaces,
				table.concat({
					s.id,
					s.kind,
					s.ref,
					s.color,
					s.material,
					tostring(s.materialId),
					s.cond,
					tostring(s.flaw),
				}, "=")
			)
		end
	end
	table.sort(surfaces)
	local seeds = {}
	for _, s in House.seeds do
		if s.id ~= "deck" then
			table.insert(seeds, s.id .. "@" .. s.cell.x .. "," .. s.cell.z)
		end
	end
	local runs = {}
	for _, r in House.runs do
		table.insert(runs, r.id .. ":" .. r.a.x .. "," .. r.a.z .. "," .. r.b.x .. "," .. r.b.z)
	end
	local ext = {}
	for _, e in House.exterior do
		table.insert(ext, e.id .. ":" .. e.a.x .. "," .. e.a.z .. "," .. e.b.x .. "," .. e.b.z .. "," .. e.room)
	end
	local doors = {}
	for _, d in House.doors do
		table.insert(doors, d.id .. ":" .. d.run .. "," .. d.at .. "," .. d.width)
	end
	local openings = {}
	for _, e in House.exterior do
		for _, o in e.openings or {} do
			table.insert(
				openings,
				table.concat({ e.id, o.kind, o.along, o.width, o.sill, o.height, tostring(o.frosted) }, ",")
			)
		end
	end
	-- every scope except the kitchen's seeds, reference and deck fix, which the deck changed on purpose
	local scopes = {}
	for _, id in { "kitchen", "living", "bath" } do
		local sc = House.scopes[id :: Types.ScopeId]
		table.insert(scopes, id .. ":" .. sc.scopeId .. ":" .. sc.icon)
		if id ~= "kitchen" then
			table.insert(scopes, table.concat(sc.seeds, ",") .. ":" .. sc.reference)
		end
		for _, f in sc.fixes do
			if f.id ~= "deck" then
				table.insert(scopes, f.id .. "=" .. f.target .. "=" .. tostring(f.part) .. "=" .. f.icon)
			end
		end
	end
	return {
		doors = hash(doors),
		openings = hash(openings),
		nOpenings = #openings,
		scopes = hash(scopes),
		rooms = hash(rooms),
		cells = hash(cells),
		items = hash(items),
		surfaces = hash(surfaces),
		seeds = hash(seeds),
		runs = hash(runs),
		exterior = hash(ext),
		nRooms = #rooms,
		nItems = #items,
		nSurfaces = #surfaces,
	}
end

local BASELINE = {
	cells = 1014464271,
	doors = 206879359,
	exterior = 196744810,
	items = 579270161,
	nItems = 87,
	nOpenings = 14,
	nRooms = 13,
	nSurfaces = 84,
	openings = 1979936773,
	rooms = 691066211,
	runs = 423721937,
	scopes = 2001827490,
	seeds = 1821458852,
	-- popcorn on every start ceiling (kitchen, bath and laundry were smooth)
	surfaces = 1116958044,
}

return function(t: T.Api)
	t.test("nothing that existed before the deck changed", function()
		local f = fingerprint()
		for k, want in BASELINE do
			t.eq((f :: any)[k], want, "fingerprint " .. k)
		end
	end)

	t.test("the deck is an outdoor room of 56 x 20 cells north of the grid", function()
		local geo = HouseGeo.build(House)
		local deck: Types.RoomInfo? = nil
		for _, r in geo.graph.rooms do
			if r.id == "deck" then
				deck = r
			end
		end
		t.ok(deck ~= nil, "deck room")
		local d = deck :: Types.RoomInfo
		t.eq(d.outdoor, true)
		t.eq(#d.cells, 56 * 20)
		t.eq(d.rects, { { x0 = 30, z0 = 57, x1 = 85, z1 = 76 } })
		t.eq(RoomGraph.roomAt(geo.graph, 30, 57), "deck")
		t.eq(RoomGraph.roomAt(geo.graph, 85, 76), "deck")
		t.eq(RoomGraph.roomAt(geo.graph, 29, 57), nil)
		t.eq(RoomGraph.roomAt(geo.graph, 86, 57), nil)
		t.eq(RoomGraph.roomAt(geo.graph, 30, 77), nil)
		t.eq(RoomGraph.roomAt(geo.graph, 44, 56), "dining")
		t.eq(RoomGraph.patchAt(geo.graph, 60, 70), "floor_deck")
		-- the zone sees it as a category "deck" room rect, the grid keeps its size
		local rect: Types.RoomRect? = nil
		for _, r in geo.zone.rooms do
			if r.id == "deck" then
				rect = r
			end
		end
		t.ok(rect ~= nil and rect.category == "deck")
		t.near((rect :: Types.RoomRect).min.z, 57 * 0.15, 1e-9)
		t.near((rect :: Types.RoomRect).size.z, 3.0, 1e-9)
		t.near((rect :: Types.RoomRect).size.x, 8.4, 1e-9)
		t.eq(geo.zone.size.z, 57 * 0.15)
		t.eq(House.cells.z, 57)
		-- it matches the lot footprint
		t.near(House.lot.deck.x, 30 * 0.15, 1e-9)
		t.near(House.lot.deck.z, 57 * 0.15, 1e-9)
		t.near(House.lot.deck.w, 56 * 0.15, 1e-9)
		t.near(House.lot.deck.d, 20 * 0.15, 1e-9)
	end)

	t.test("the deck has a floor piece and surface but no ceiling", function()
		local geo = HouseGeo.build(House)
		local pieces = geo.graph.floorPieces["deck"]
		t.eq(#pieces, 1)
		t.eq(pieces[1].id, "floor_deck")
		t.eq(pieces[1].outdoor, true)
		local floor: Types.StartSurface? = nil
		for _, s in House.startSurfaces do
			t.ok(s.id ~= "ceiling_deck", "no ceiling surface")
			if s.id == "floor_deck" then
				floor = s
			end
		end
		local s = floor :: Types.StartSurface
		t.eq(s.kind, "floor")
		t.eq(s.ref, "deck")
		t.eq(s.materialId, "deck_boards")
		t.eq(s.cond, "worn")
		local info = HouseGeo.surfaceInfo(House, geo)
		t.ok(info["floor_deck"] ~= nil)
		t.near(info["floor_deck"].area, 25.2, 1e-6)
		t.eq(info["ceiling_deck"], nil)
	end)

	t.test("no wall touches the deck and wall edits leave it alone", function()
		for _, r in House.runs do
			t.ok(math.max(r.a.z, r.b.z) < 57, "run " .. r.id .. " is inside the grid")
		end
		local edits = CellMap.noEdits()
		edits.removed["w_dining_kitchen"] = true
		edits.removed["w_ridge_dl"] = true
		local geo = HouseGeo.build(House, edits)
		t.eq(RoomGraph.roomAt(geo.graph, 50, 60), "deck")
		t.eq(#geo.graph.floorPieces["deck"], 1)
		for _, list in geo.graph.floorPieces do
			for _, p in list do
				if p.outdoor ~= true then
					t.ok(p.id ~= "floor_deck")
				end
			end
		end
	end)

	t.test("the kitchen scope owns the deck", function()
		local scope = House.scopes.kitchen
		t.eq(scope.seeds, { "kitchen", "dining", "deck" })
		t.eq(scope.reference, 10000)
		local fix: Types.FixDef? = nil
		for _, f in scope.fixes do
			if f.id == "deck" then
				fix = f
			end
		end
		t.ok(fix ~= nil)
		t.eq((fix :: Types.FixDef).target, "floor_deck")
		t.eq((fix :: Types.FixDef).icon, "floor")
		local geo = HouseGeo.build(House)
		t.ok(table.find(HouseGeo.scopeRooms(geo, scope.seeds), "deck") ~= nil)
		t.eq(table.find(HouseGeo.scopeRooms(geo, House.scopes.living.seeds), "deck"), nil)
		t.eq(table.find(HouseGeo.scopeRooms(geo, House.scopes.bath.seeds), "deck"), nil)
	end)

	t.test("HouseCheck rejects a bad outdoor seed", function()
		t.eq(HouseCheck.problems(House), {})
		local bad = copy(House) :: Types.HouseDef
		for _, s in bad.seeds do
			if s.id == "deck" then
				s.rect = { x0 = 30, z0 = 50, x1 = 85, z1 = 76 } -- overlaps the grid
			end
		end
		t.ok(#HouseCheck.problems(bad) > 0)
		local bad2 = copy(House) :: Types.HouseDef
		for _, s in bad2.seeds do
			if s.id == "deck" then
				s.cell = { x = 2, z = 2 } -- outside its rect
			end
		end
		t.ok(#HouseCheck.problems(bad2) > 0)
	end)

	t.test("only patio items and floor plants are outdoor", function()
		local want: { [string]: string } = {
			patio_armchair = "only",
			fire_pit_table = "only",
			patio_side_table = "only",
			plant_fiddle = "also",
			plant_snake = "also",
			plant_stand_tiered = "also",
		}
		for _, item in Catalog.items do
			t.eq(item.outdoor, want[item.id], item.id)
		end
	end)

	t.test("the zone rect of the deck is flagged outdoor, indoor rects are not", function()
		local geo = HouseGeo.build(House)
		for _, r in geo.zone.rooms do
			t.eq(r.outdoor, if r.id == "deck" then true else nil, r.id)
		end
	end)

	t.test("adding a wall beside or on the deck is refused as before", function()
		local zone = Zones.get("kitchen")
		local s = HouseState.new(zone, zone, nil, Zones.house)
		s:unlock()
		t.eq(s:editWall("add", 31, 56, 40, 56).reason, "out_of_scope")
		t.eq(s:editWall("add", 31, 58, 40, 58).reason, "out_of_bounds")
	end)

	t.test("the tour focus skips the deck", function()
		local geo = HouseGeo.build(House)
		local rooms = HouseGeo.scopeRooms(geo, House.scopes.kitchen.seeds)
		local f = TourShot.focusPoint(geo.zone.rooms, rooms)
		t.ok(f ~= nil)
		-- the deck centre is north of the grid; the focus must be inside the house
		t.ok((f :: Types.Vec2).z < House.cells.z * 0.15)
		t.eq(TourShot.focusPoint(geo.zone.rooms, { "deck" }), nil)
	end)

	t.test("bots never place indoor items on the deck", function()
		local zone = Zones.get("kitchen")
		local deckZ = House.cells.z * 0.15
		for seed = 1, 20 do
			local st = seed * 7919
			local rng = {
				NextNumber = function(_self: any): number
					st = (st * 1103515245 + 12345) % 2147483648
					return st / 2147483648
				end,
				NextInteger = function(self: any, a: number, b: number): number
					return a + math.floor(self:NextNumber() * (b - a + 1))
				end,
			}
			local p = BotPlanner.personality(rng)
			for _, a in BotPlanner.plan(zone, p, rng, 480) do
				if a.op == "place" and (a.args[4] :: number) * 0.15 >= deckZ then
					local item = Catalog.byId[a.args[1] :: string]
					t.ok(item.outdoor ~= nil, "outdoor item on the deck (seed " .. seed .. ")")
					t.ok(item.mount == nil or item.mount == "floor", "floor item on the deck")
				end
			end
		end
	end)
end
