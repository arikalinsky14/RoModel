--!strict
local T = require("../T")
local CutawayMath = require("../../src/shared/camera/CutawayMath")
local CameraMath = require("../../src/shared/camera/CameraMath")
local TestZone = require("../fixtures/TestZone")
local Types = require("../../src/shared/Types")
local Zones = require("../../src/shared/zones/Zones")
local ZoneView = require("../../src/shared/zones/ZoneView")
local HouseGeo = require("../../src/shared/house/HouseGeo")
local CellMap = require("../../src/shared/house/CellMap")
local Units = require("../../src/shared/Units")

-- The phase 1 single room, kept to prove the exterior rule is unchanged.
local W, D = 5.4, 4.2
local oneRoom: Types.ZoneDef = {
	id = "r",
	size = { x = W, z = D },
	rooms = { { id = "r", name = "R", min = { x = 0, z = 0 }, size = { x = W, z = D } } },
	wallHeight = 2.4,
	wallThickness = 0.12,
	interiorThickness = 0.15,
	stubHeight = 0.45,
	walls = {
		{ id = "S", a = { x = 0, z = 0 }, b = { x = W, z = 0 }, normal = { x = 0, z = -1 }, room = "r" },
		{ id = "N", a = { x = 0, z = D }, b = { x = W, z = D }, normal = { x = 0, z = 1 }, room = "r" },
		{ id = "W", a = { x = 0, z = 0 }, b = { x = 0, z = D }, normal = { x = -1, z = 0 }, room = "r" },
		{ id = "E", a = { x = W, z = 0 }, b = { x = W, z = D }, normal = { x = 1, z = 0 }, room = "r" },
	},
}

local function infos(zone: Types.ZoneDef): { CutawayMath.WallInfo }
	local list = {}
	for _, w in zone.walls do
		local mx, mz = (w.a.x + w.b.x) / 2, (w.a.z + w.b.z) / 2
		table.insert(list, {
			id = w.id,
			midX = mx,
			midZ = mz,
			borders = CutawayMath.borders(zone.rooms, mx, mz),
			normalX = w.normal.x,
			normalZ = w.normal.z,
			interior = w.interior,
		})
	end
	return list
end

local function walls(): { CutawayMath.WallInfo }
	return infos(oneRoom)
end

local NAN = 0 / 0

-- One WallInfo per interior run, as HouseBuilder names them on the Wall_<runId> model: MidX and MidZ
-- are the run's middle (house-local metres), the normal is +z for a horizontal run and +x for a
-- vertical one.
local function runInfos(edits: Types.WallEdits): { CutawayMath.WallInfo }
	local geo = HouseGeo.build(Zones.house, edits)
	local list: { CutawayMath.WallInfo } = {}
	for _, run in geo.graph.map.runs do
		table.insert(list, {
			id = run.id,
			midX = (run.x0 + run.x1 + 1) / 2 * Units.GRID,
			midZ = (run.z0 + run.z1 + 1) / 2 * Units.GRID,
			normalX = if run.horizontal then 0 else 1,
			normalZ = if run.horizontal then 1 else 0,
			interior = true,
		})
	end
	return list
end

local function roomRects(zone: Types.ZoneDef): { CutawayMath.RoomRect }
	local out: { CutawayMath.RoomRect } = {}
	for _, r in zone.rooms do
		table.insert(out, { id = r.id, min = r.min, size = r.size })
	end
	return out
end

-- Eye on the floor plane for a camera state (see the convention at the top of CameraMath).
local function eyeFor(yaw: number): (number, number)
	local s = CameraMath.default(oneRoom)
	local e = CameraMath.pose({ yaw = yaw, pitch = s.pitch, distance = s.distance, focus = s.focus })
	return e.x, e.z
end

local function names(set: { [string]: boolean }): string
	local out = {}
	for id, cut in set do
		if cut then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return table.concat(out, ",")
end

return function(t: T.Api)
	t.test("each default view cuts exactly two walls", function()
		local expected = { [45] = "S,W", [135] = "N,W", [225] = "E,N", [315] = "E,S" }
		for yaw, want in expected do
			local x, z = eyeFor(yaw)
			t.eq(names(CutawayMath.cutSet(walls(), x, z)), want, "yaw " .. yaw)
		end
	end)

	t.test("every wall gets an entry", function()
		local set = CutawayMath.cutSet(walls(), NAN, 0)
		local n = 0
		for _ in set do
			n += 1
		end
		t.eq(n, 4)
	end)

	t.test("NaN or infinite eye cuts no exterior wall", function()
		t.eq(names(CutawayMath.cutSet(walls(), NAN, 1)), "")
		t.eq(names(CutawayMath.cutSet(walls(), 1, NAN)), "")
		t.eq(names(CutawayMath.cutSet(walls(), math.huge, -math.huge)), "")
	end)

	t.test("eye inside the room cuts nothing", function()
		t.eq(names(CutawayMath.cutSet(walls(), 2.7, 2.1)), "")
	end)

	t.test("no focused room keeps F12: interior walls always cut, from any eye", function()
		local z = infos(TestZone)
		t.eq(names(CutawayMath.cutSet(z, 3, 2)), "KD_1,KD_2", "eye west")
		t.eq(names(CutawayMath.cutSet(z, 12, 2)), "D_E,KD_1,KD_2", "eye east")
		t.eq(names(CutawayMath.cutSet(z, NAN, NAN)), "KD_1,KD_2", "eye NaN")
		local bad: CutawayMath.Focus = { id = "kitchen", cx = NAN, cz = 0 }
		t.eq(names(CutawayMath.cutSet(z, 3, 2, bad)), "KD_1,KD_2", "non-finite focus")
	end)

	t.test("walls know the rooms they border", function()
		local z = infos(TestZone)
		local byId: { [string]: { string } } = {}
		for _, w in z do
			local b = table.clone(w.borders :: { string })
			table.sort(b)
			byId[w.id] = b
		end
		t.eq(byId.KD_1, { "dining", "kitchen" })
		t.eq(byId.KD_2, { "dining", "kitchen" })
		t.eq(byId.K_S, { "kitchen" })
		t.eq(byId.D_E, { "dining" })
	end)

	t.test("kitchen focus: the shared wall stands behind the kitchen, is cut in front of it", function()
		local z = infos(TestZone)
		local kitchen = CutawayMath.focusOf(TestZone.rooms, "kitchen")
		-- camera on the kitchen side, looking over the kitchen at the shared wall
		-- (the eye is south of the house, so both south faces are cut too)
		t.eq(names(CutawayMath.cutSet(z, 1, -3, kitchen)), "D_S,K_S", "behind")
		-- camera on the dining side: the wall is between the eye and the kitchen
		t.eq(names(CutawayMath.cutSet(z, 9, -3, kitchen)), "D_S,KD_1,KD_2,K_S", "in front")
	end)

	t.test("dining focus cuts the same shared wall from the same eye", function()
		local z = infos(TestZone)
		local dining = CutawayMath.focusOf(TestZone.rooms, "dining")
		t.eq(names(CutawayMath.cutSet(z, 1, -3, dining)), "D_S,KD_1,KD_2,K_S", "kitchen side eye")
		t.eq(names(CutawayMath.cutSet(z, 9, -3, dining)), "D_S,K_S", "dining side eye")
	end)

	t.test("a non-bordering interior wall is oriented away from the focused room", function()
		local far: { CutawayMath.WallInfo } = {
			{ id = "X", midX = 20, midZ = 2, normalX = -1, normalZ = 0, interior = true, borders = {} },
		}
		local focus: CutawayMath.Focus = { id = "kitchen", cx = 2.7, cz = 2.1 }
		-- stored normal points at the focused room; flipped it points away, eye at 30 is in front
		t.eq(names(CutawayMath.cutSet(far, 30, 2, focus)), "X")
		t.eq(names(CutawayMath.cutSet(far, 10, 2, focus)), "")
	end)

	t.test("a wall only the focused room looks into stands, whichever side the eye is on", function()
		local focus: CutawayMath.Focus = { id = "kitchen", cx = 2.7, cz = 2.1 }
		-- a free standing wall in the camera side half of the room: it was cut to a stub before
		local stray: { CutawayMath.WallInfo } = {
			{ id = "S", midX = 2.7, midZ = 3.5, normalX = 0, normalZ = 1, interior = true, rooms = { "kitchen" } },
			{
				id = "T",
				midX = 2.7,
				midZ = 3.5,
				normalX = 0,
				normalZ = 1,
				interior = true,
				rooms = { "kitchen", "dining" },
			},
		}
		t.eq(names(CutawayMath.cutSet(stray, 2.7, 20, focus)), "T", "only the shared wall is cut")
		t.eq(names(CutawayMath.cutSet(stray, 2.7, -20, focus)), "", "nothing in front from behind")
		-- another room's stray wall is still cut like any wall in front
		t.eq(names(CutawayMath.cutSet(stray, 2.7, 20, { id = "dining", cx = 2.7, cz = 0 })), "S,T")
	end)

	t.test("focus with a non-finite eye cuts no wall", function()
		local z = infos(TestZone)
		local kitchen = CutawayMath.focusOf(TestZone.rooms, "kitchen")
		t.eq(names(CutawayMath.cutSet(z, NAN, 0, kitchen)), "")
	end)

	t.test("exterior walls ignore the focus", function()
		local z = infos(TestZone)
		local dining = CutawayMath.focusOf(TestZone.rooms, "dining")
		local kitchen = CutawayMath.focusOf(TestZone.rooms, "kitchen")
		for _, f in { dining, kitchen } do
			local with = CutawayMath.cutSet(z, 3, -2, f)
			local without = CutawayMath.cutSet(z, 3, -2)
			for _, id in { "K_S", "K_N", "K_W", "D_S", "D_N", "D_E" } do
				t.eq(with[id], without[id], id)
			end
		end
	end)

	t.test("focusedRoom picks the room the focus is well inside", function()
		local r = TestZone.rooms
		t.eq(CutawayMath.focusedRoom(r, 2.7, 2.1, nil), "kitchen")
		t.eq(CutawayMath.focusedRoom(r, 7.6, 2.1, nil), "dining")
		t.eq(CutawayMath.focusedRoom(r, 7.6, 2.1, "kitchen"), "dining")
	end)

	t.test("focusedRoom hysteresis: switch only 0.75 m inside the new room", function()
		local r = TestZone.rooms
		-- dining starts at x 5.55: 0.5 m in is not enough, 0.8 m is
		t.eq(CutawayMath.focusedRoom(r, 6.05, 2.1, "kitchen"), "kitchen", "0.5 in")
		t.eq(CutawayMath.focusedRoom(r, 6.35, 2.1, "kitchen"), "dining", "0.8 in")
		-- and back the other way
		t.eq(CutawayMath.focusedRoom(r, 5.0, 2.1, "dining"), "dining", "0.4 in kitchen")
		t.eq(CutawayMath.focusedRoom(r, 4.5, 2.1, "dining"), "kitchen", "0.9 in kitchen")
		-- the 0.15 m gap at the doorway keeps the previous room
		t.eq(CutawayMath.focusedRoom(r, 5.48, 2.1, "kitchen"), "kitchen", "gap")
		t.eq(CutawayMath.focusedRoom(r, 5.48, 2.1, "dining"), "dining", "gap")
	end)

	t.test("focusedRoom is nil outside every room and survives bad input", function()
		local r = TestZone.rooms
		t.eq(CutawayMath.focusedRoom(r, 30, 30, "kitchen"), nil)
		t.eq(CutawayMath.focusedRoom(r, 30, 30, nil), nil)
		t.eq(CutawayMath.focusedRoom(r, NAN, 1, "dining"), "dining")
		t.eq(CutawayMath.focusedRoom(r, 1, math.huge, nil), nil)
		t.eq(CutawayMath.focusOf(r, "nope"), nil)
	end)

	t.test("House1994: the kitchen scope opens on the kitchen and keeps the run to the dining room cut", function()
		local zone = Zones.get("kitchen")
		local rects = roomRects(zone)
		local s = CameraMath.default(zone)
		local e = CameraMath.pose(s)
		local id = CutawayMath.focusedRoom(rects, s.focus.x, s.focus.z, nil)
		t.eq(id, "kitchen")
		local cut = CutawayMath.cutSet(runInfos(CellMap.noEdits()), e.x, e.z, CutawayMath.focusOf(rects, id))
		-- the eye is south west: the run between dining and kitchen is in front of the kitchen
		t.eq(cut.w_dining_kitchen, true)
		-- the kitchen's own east wall stands behind it
		t.eq(cut.w_east_b, false)
	end)

	t.test("House1994: rooms outside the scope keep the cutaway rule", function()
		local zone = Zones.get("kitchen")
		t.ok(table.find(zone.scopeRooms :: { string }, "bed_main") == nil, "bed_main is out of the kitchen scope")
		local rects = roomRects(zone)
		local bedMain = CutawayMath.focusOf(rects, "bed_main")
		assert(bedMain, "bed_main has a focus")
		local all = runInfos(CellMap.noEdits())
		-- the camera south of the house: the run along the south of the bedroom is in front of it and
		-- cut, the run along its west side is behind it and stands. Same rule, scope or not.
		local cut = CutawayMath.cutSet(all, 30, -20, bedMain)
		t.eq(cut.w_main_suite, true)
		t.eq(cut.w_east_b, false)
		-- the scope does not enter the math: the same call for every scope view gives the same set
		for _, scopeId in Zones.ids do
			local other =
				CutawayMath.cutSet(all, 30, -20, CutawayMath.focusOf(roomRects(Zones.get(scopeId)), "bed_main"))
			t.eq(other, cut, scopeId)
		end
	end)

	t.test("House1994: every run gets a decision and a removed run is gone", function()
		local all = runInfos(CellMap.noEdits())
		local cut = CutawayMath.cutSet(all, 9, -10, nil)
		local n = 0
		for _, w in all do
			t.eq(cut[w.id], true, w.id .. " is cut with no focused room")
			n += 1
		end
		t.ok(n >= 15)
		local edits = CellMap.noEdits()
		edits.removed.w_dining_kitchen = true
		local fewer = runInfos(edits)
		t.eq(#fewer, n - 1)
		for _, w in fewer do
			t.ok(w.id ~= "w_dining_kitchen")
		end
	end)

	t.test("House1994: a merged room is one focus with the weighted centre of its rects", function()
		local edits = CellMap.noEdits()
		edits.removed.w_dining_kitchen = true
		local view = ZoneView.build("kitchen", edits)
		assert(view, "view")
		local rects = roomRects(view)
		local f = CutawayMath.focusOf(rects, "kitchen")
		assert(f, "kitchen focus")
		-- the merged room spans the dining room (x 4.5 to 8.7) and the kitchen (8.85 to 14.25)
		t.ok(f.cx > 8.7 and f.cx < 11.5, "centre between the old centres, nearer the bigger half")
		t.eq(CutawayMath.focusedRoom(rects, 6.5, 6.4, nil), "kitchen")
		t.eq(CutawayMath.focusedRoom(rects, 12, 6.4, "kitchen"), "kitchen")
		-- walking from the old dining room into the kitchen does not change the focused room
		t.eq(CutawayMath.focusedRoom(rects, 8.8, 6.4, "kitchen"), "kitchen")
	end)
	t.test("cutSpans: a long run is cut only in front of the focused room", function()
		local rooms: { CutawayMath.RoomRect } = {
			{ id = "living", min = { x = 0, z = 0 }, size = { x = 5, z = 4 } },
			{ id = "kitchen", min = { x = 5, z = 0 }, size = { x = 4, z = 4 } },
			{ id = "den", min = { x = 9, z = 0 }, size = { x = 3, z = 4 } },
		}
		-- a back wall split at the room boundaries: three spans
		local spans: { CutawayMath.Range } = { { lo = 0, hi = 5 }, { lo = 5, hi = 9 }, { lo = 9, hi = 12 } }
		local ranges = CutawayMath.rangesOf(rooms, "kitchen", true)
		local cut = CutawayMath.cutSpans(spans, true, ranges)
		t.eq(cut[1], false)
		t.eq(cut[2], true)
		t.eq(cut[3], false)
		-- a run that is not cut stays whole
		local none = CutawayMath.cutSpans(spans, false, ranges)
		t.ok(not none[1] and not none[2] and not none[3])
		-- no focused room: the whole run is cut
		local all = CutawayMath.cutSpans(spans, true, CutawayMath.rangesOf(rooms, nil, true))
		t.ok(all[1] and all[2] and all[3])
		-- along z the kitchen covers 0 to 4
		t.ok(CutawayMath.inRanges(2, CutawayMath.rangesOf(rooms, "kitchen", false)))
		t.ok(not CutawayMath.inRanges(6, CutawayMath.rangesOf(rooms, "kitchen", false)))
	end)

	t.test("rangesOf: an L shaped room gives one range per rect", function()
		local rooms: { CutawayMath.RoomRect } = {
			{ id = "l", min = { x = 0, z = 0 }, size = { x = 4, z = 2 } },
			{ id = "l", min = { x = 6, z = 0 }, size = { x = 2, z = 2 } },
		}
		local r = CutawayMath.rangesOf(rooms, "l", true)
		assert(r, "ranges")
		t.eq(#r, 2)
		t.ok(not CutawayMath.inRanges(5, r))
		t.eq(CutawayMath.rangesOf(rooms, "nope", true), nil)
	end)
end
