--!strict
local T = require("../T")
local RoundTuning = require("../../src/shared/round/RoundTuning")

return function(t: T.Api)
	t.test("normal lengths match decision 1 and 13", function()
		t.eq(RoundTuning.normal, {
			lobby = 30,
			brief = 12,
			renovate = 480,
			showcaseLead = 2,
			showcasePerHouse = 15,
			showcaseBefore = 3,
			showcaseUnlock = 5,
			results = 40,
		})
	end)

	t.test("fast lengths match decision 2", function()
		t.eq(RoundTuning.fast, {
			lobby = 5,
			brief = 3,
			renovate = 30,
			showcaseLead = 1,
			showcasePerHouse = 6,
			showcaseBefore = 1,
			showcaseUnlock = 2,
			results = 12,
		})
	end)

	t.test("fast and normal have the same keys", function()
		for k in RoundTuning.normal :: any do
			t.ok((RoundTuning.fast :: any)[k] ~= nil, k)
		end
		for k in RoundTuning.fast :: any do
			t.ok((RoundTuning.normal :: any)[k] ~= nil, k)
		end
	end)

	t.test("lengths picks the table", function()
		t.eq(RoundTuning.lengths(true), RoundTuning.fast)
		t.eq(RoundTuning.lengths(false), RoundTuning.normal)
	end)

	t.test("house counts", function()
		t.eq(RoundTuning.MIN_HOUSES, 4)
		t.eq(RoundTuning.MAX_SLOTS, 12)
	end)

	t.test("bot names are 12 unique non-empty strings", function()
		t.eq(#RoundTuning.BOT_NAMES, 12)
		local seen: { [string]: boolean } = {}
		for _, name in RoundTuning.BOT_NAMES do
			t.eq(type(name), "string")
			t.ok(#name > 0)
			t.ok(string.match(name, "^[%w_]+$") ~= nil, "bad characters in " .. name)
			t.ok(not seen[name], "duplicate " .. name)
			seen[name] = true
		end
	end)

	t.test("slotX spaces plots by SLOT_SPACING", function()
		t.eq(RoundTuning.SLOT_SPACING, 520) -- phase 5 decision 12: a whole house and lot per plot
		t.eq(RoundTuning.slotX(0), 0)
		t.eq(RoundTuning.slotX(3), 3 * RoundTuning.SLOT_SPACING)
	end)

	t.test("showcase offsets satisfy before < unlock < length", function()
		for _, l in { RoundTuning.normal, RoundTuning.fast } do
			t.ok(l.showcaseLead > 0 and l.showcaseLead < l.showcasePerHouse)
			t.ok(l.showcaseBefore > 0)
			t.ok(l.showcaseBefore < l.showcaseUnlock)
			t.ok(l.showcaseUnlock < l.showcasePerHouse)
		end
	end)

	t.test("the roof is hidden in renovate only", function()
		t.eq(RoundTuning.roofShown("renovate"), false)
		for _, phase in { "lobby", "brief", "showcase", "results" } do
			t.eq(RoundTuning.roofShown(phase), true, phase)
		end
	end)

	t.test("the toured plot's roof is off while the showcase orbits it, other roofs stay", function()
		for _, phase in { "lobby", "brief", "showcase", "results" } do
			local shown = RoundTuning.roofShown(phase)
			t.eq(RoundTuning.roofVisible(shown, false), true, phase)
		end
		-- the tour exists only in the showcase: that plot hides, the others do not
		t.eq(RoundTuning.roofVisible(RoundTuning.roofShown("showcase"), true), false)
		t.eq(RoundTuning.roofVisible(RoundTuning.roofShown("showcase"), false), true)
		-- the dollhouse view stays roofless either way
		t.eq(RoundTuning.roofVisible(RoundTuning.roofShown("renovate"), false), false)
		t.eq(RoundTuning.roofVisible(RoundTuning.roofShown("renovate"), true), false)
	end)

	t.test("plots are shared with everyone except early in renovate", function()
		local pre = RoundTuning.PRELOAD_SECONDS
		t.eq(RoundTuning.plotsShared("renovate", 480), false)
		t.eq(RoundTuning.plotsShared("renovate", pre + 1), false)
		t.eq(RoundTuning.plotsShared("renovate", pre), true)
		t.eq(RoundTuning.plotsShared("renovate", 0), true)
		for _, phase in { "lobby", "brief", "showcase", "results" } do
			t.eq(RoundTuning.plotsShared(phase, 999), true, phase)
		end
	end)

	t.test("stale debug attributes are cleared unless a Studio test flag keeps them", function()
		local set = { RoundFast = true, RenovateSeconds = true }
		local function has(name: string): boolean
			return set[name] == true
		end
		t.eq(RoundTuning.staleDebugAttributes(has, false, false), { "RoundFast", "RenovateSeconds" })
		t.eq(RoundTuning.staleDebugAttributes(has, true, false), { "RoundFast", "RenovateSeconds" })
		t.eq(RoundTuning.staleDebugAttributes(has, true, true), {})
		-- a live server ignores the flag
		t.eq(RoundTuning.staleDebugAttributes(has, false, true), { "RoundFast", "RenovateSeconds" })
		t.eq(
			RoundTuning.staleDebugAttributes(function()
				return false
			end, false, false),
			{}
		)
	end)
end
