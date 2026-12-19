--!strict
local T = require("../T")
local LightPick = require("../../src/shared/lighting/LightPick")

local function c(id: string, x: number, z: number, room: string?): LightPick.Candidate
	return { id = id, x = x, y = 1, z = z, room = room }
end

return function(t: T.Api)
	local origin: LightPick.Focus = { x = 0, y = 1, z = 0 }

	t.test("caps at eight nearest", function()
		local list = {}
		for i = 1, 12 do
			table.insert(list, c("l" .. i, i, 0))
		end
		local got = LightPick.pick(list, origin)
		t.eq(#got, 8)
		t.eq(got[1], "l1")
		t.eq(got[8], "l8")
	end)

	t.test("ties break on id and input order does not matter", function()
		local a = LightPick.pick({ c("b", 1, 0), c("a", -1, 0), c("c", 0, 1) }, origin, 2)
		local b = LightPick.pick({ c("c", 0, 1), c("a", -1, 0), c("b", 1, 0) }, origin, 2)
		t.eq(a[1], "a")
		t.eq(a[2], "b")
		t.eq(b[1], "a")
		t.eq(b[2], "b")
	end)

	t.test("focus room comes first", function()
		local got = LightPick.pick(
			{ c("near", 1, 0, "hall"), c("far", 30, 0, "kitchen") },
			{ x = 0, y = 1, z = 0, room = "kitchen" },
			1
		)
		t.eq(got[1], "far")
	end)

	t.test("non finite positions and focus are safe", function()
		local got = LightPick.pick(
			{ c("nan", 0 / 0, 0), c("inf", math.huge, 0), c("ok", 2, 0) },
			{ x = 0 / 0, y = 0, z = 0 }
		)
		t.eq(#got, 1)
		t.eq(got[1], "ok")
		t.eq(#LightPick.pick({ c("a", 0, 0) }, origin, 0), 0)
		t.eq(#LightPick.pick({}, origin), 0)
	end)

	t.test("a lit light stays unless beaten by the margin", function()
		local list = { c("a", 1.0, 0), c("b", 0.8, 0) }
		t.eq(LightPick.pick(list, origin, 1)[1], "b")
		t.eq(LightPick.pick(list, origin, 1, { "a" }, 0.5)[1], "a")
		local far = { c("a", 2.0, 0), c("b", 0.8, 0) }
		t.eq(LightPick.pick(far, origin, 1, { "a" }, 0.5)[1], "b")
		t.eq(LightPick.pick(list, origin, 1, { "a" }, 0)[1], "b")
	end)

	t.test("focus point meets the floor plane", function()
		local f = LightPick.focusPoint(0, 10, 0, 0, -1, 1, 0)
		t.eq(f.y, 0)
		t.eq(f.z, 10)
		local g = LightPick.focusPoint(1, 1.6, 2, 0, 0.5, 1, 0)
		t.eq(g.x, 1)
		t.eq(g.z, 2)
		local h = LightPick.focusPoint(0 / 0, 1, 1, 0, -1, 0, 0)
		t.eq(h.x, 0)
	end)
end
