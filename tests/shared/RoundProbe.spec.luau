--!strict
local T = require("../T")
local RoundProbe = require("../../src/shared/round/RoundProbe")
local HouseState = require("../../src/shared/house/HouseState")
local Zones = require("../../src/shared/zones/Zones")
local Types = require("../../src/shared/Types")

local SEEDS = { 1, 2, 3 }

local function fresh(zoneId: Types.ZoneId)
	local zone = Zones.get(zoneId)
	return HouseState.new(zone, zone, nil, Zones.house)
end

local function run(state: HouseState.State, steps: { RoundProbe.Step }): (boolean, string)
	for i, step in steps do
		local res = (state :: any)[step.op](state, table.unpack(step.args, 1, 10))
		if not res.ok then
			return false, ("step %d %s %s refused: %s"):format(i, step.kind, step.op, res.reason)
		end
	end
	return true, ""
end

local function kindsOf(steps: { RoundProbe.Step }): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, s in steps do
		out[s.kind] = true
	end
	return out
end

local function signature(steps: { RoundProbe.Step }): string
	local parts: { string } = {}
	for _, s in steps do
		local args: { string } = {}
		for i = 1, 10 do
			table.insert(args, tostring(s.args[i]))
		end
		table.insert(parts, s.kind .. ":" .. s.op .. "(" .. table.concat(args, ",") .. ")")
	end
	return table.concat(parts, ";")
end

return function(t: T.Api)
	t.test("every step succeeds in order on a fresh house of every zone", function()
		for _, zoneId in Zones.available() do
			for _, seed in SEEDS do
				local steps = RoundProbe.plan(zoneId, Zones.get(zoneId).reference, seed)
				t.ok(#steps > 0, zoneId .. " has steps")
				local ok, why = run(fresh(zoneId), steps)
				t.ok(ok, zoneId .. " seed " .. seed .. ": " .. why)
			end
		end
	end)

	t.test("kinds produced plus missing are the whole kind list", function()
		for _, zoneId in Zones.available() do
			for _, seed in SEEDS do
				local made = kindsOf(RoundProbe.plan(zoneId, Zones.get(zoneId).reference, seed))
				local gone = RoundProbe.missing(zoneId)
				local seen: { [string]: boolean } = {}
				for k in made do
					seen[k] = true
				end
				for _, k in gone do
					t.ok(not made[k], zoneId .. " lists missing " .. k .. " but makes it")
					seen[k] = true
				end
				for _, k in RoundProbe.KINDS do
					t.ok(seen[k], zoneId .. " seed " .. seed .. " neither makes nor misses " .. k)
				end
			end
		end
	end)

	t.test("kitchen and living produce every kind", function()
		for _, zoneId in { "kitchen", "living" } :: { Types.ZoneId } do
			t.eq(#RoundProbe.missing(zoneId), 0, zoneId .. " missing")
			for _, seed in SEEDS do
				local made = kindsOf(RoundProbe.plan(zoneId, Zones.get(zoneId).reference, seed))
				for _, k in RoundProbe.KINDS do
					t.ok(made[k], zoneId .. " seed " .. seed .. " lacks " .. k)
				end
			end
		end
	end)

	t.test("check finds nothing after the steps", function()
		for _, zoneId in Zones.available() do
			for _, seed in SEEDS do
				local steps = RoundProbe.plan(zoneId, Zones.get(zoneId).reference, seed)
				local state = fresh(zoneId)
				run(state, steps)
				local problems = RoundProbe.check(state:snapshot(), steps)
				t.eq(#problems, 0, zoneId .. " seed " .. seed .. ": " .. table.concat(problems, "; "))
			end
		end
	end)

	t.test("check names each kind whose step was left out of the run", function()
		for _, zoneId in { "kitchen", "living" } :: { Types.ZoneId } do
			local steps = RoundProbe.plan(zoneId, Zones.get(zoneId).reference, 2)
			for _, kind in RoundProbe.KINDS do
				if kind ~= "undo" and kind ~= "redo" then
					local state = fresh(zoneId)
					local partial: { RoundProbe.Step } = {}
					for _, s in steps do
						if s.kind ~= kind then
							table.insert(partial, s)
						end
					end
					for _, s in partial do
						(state :: any)[s.op](state, table.unpack(s.args, 1, 10))
					end
					local named = false
					-- removing a run takes its doorway with it, so the door is judged alone
					local judged = steps
					if kind == "door" then
						judged = { steps[1] }
					end
					for _, p in RoundProbe.check(state:snapshot(), judged) do
						if string.sub(p, 1, #kind + 1) == kind .. ":" then
							named = true
						end
					end
					t.ok(named, zoneId .. " check names " .. kind)
				end
			end
		end
	end)

	t.test("check names an undo without its redo and a redo without its undo", function()
		local steps = RoundProbe.plan("kitchen", Zones.get("kitchen").reference, 1)
		local state = fresh("kitchen")
		run(state, steps)
		local noRedo: { RoundProbe.Step } = {}
		local noUndo: { RoundProbe.Step } = {}
		for _, s in steps do
			if s.kind ~= "redo" then
				table.insert(noRedo, s)
			end
			if s.kind ~= "undo" then
				table.insert(noUndo, s)
			end
		end
		local snap = state:snapshot()
		t.ok(table.concat(RoundProbe.check(snap, noRedo), ";"):find("undo:", 1, true) ~= nil)
		t.ok(table.concat(RoundProbe.check(snap, noUndo), ";"):find("redo:", 1, true) ~= nil)
	end)

	t.test("the same seed gives the same plan, other seeds differ somewhere", function()
		for _, zoneId in Zones.available() do
			local ref = Zones.get(zoneId).reference
			t.eq(signature(RoundProbe.plan(zoneId, ref, 7)), signature(RoundProbe.plan(zoneId, ref, 7)), zoneId)
		end
		local a = signature(RoundProbe.plan("kitchen", 9000, 1))
		local differs = false
		for seed = 2, 8 do
			differs = differs or signature(RoundProbe.plan("kitchen", 9000, seed)) ~= a
		end
		t.ok(differs, "seeds change the plan")
	end)

	t.test("undo is immediately followed by redo of the same action", function()
		for _, zoneId in Zones.available() do
			for _, seed in SEEDS do
				local steps = RoundProbe.plan(zoneId, Zones.get(zoneId).reference, seed)
				for i, s in steps do
					if s.kind == "undo" then
						t.ok(i > 1, "an action comes first")
						t.eq(s.op, "undo")
						t.eq(#s.args, 0)
						t.ok(steps[i + 1] ~= nil and steps[i + 1].kind == "redo" and steps[i + 1].op == "redo")
						t.eq(#steps[i + 1].args, 0)
					end
				end
				-- the pair changes nothing: state after the whole plan equals one without the pair
				local plain: { RoundProbe.Step } = {}
				for _, s in steps do
					if s.kind ~= "undo" and s.kind ~= "redo" then
						table.insert(plain, s)
					end
				end
				local a, b = fresh(zoneId), fresh(zoneId)
				run(a, steps)
				run(b, plain)
				t.eq(a:snapshot().spent, b:snapshot().spent, zoneId .. " spend")
			end
		end
	end)

	t.test("wall edits come first, the removal comes last", function()
		for _, zoneId in { "kitchen", "living" } :: { Types.ZoneId } do
			local steps = RoundProbe.plan(zoneId, Zones.get(zoneId).reference, 1)
			t.eq(steps[#steps].kind, "remove")
			t.eq(steps[1].kind, "door")
			local sawSurface = false
			for _, s in steps do
				if s.kind == "paint" or s.kind == "refinishFloor" or s.kind == "ceiling" then
					sawSurface = true
				end
				if s.kind == "door" or s.kind == "wallRemove" then
					t.ok(not sawSurface, zoneId .. " wall edit after a surface")
				end
			end
		end
	end)
end
