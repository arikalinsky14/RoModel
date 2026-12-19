--!strict
-- What a Clean preview draws is Look with the cleaned reno: where Clean is allowed, no flaw is left.
local T = require("../T")
local Ladder = require("../../src/shared/reno/Ladder")
local Look = require("../../src/shared/reno/Look")
local House = require("../../src/shared/house/House1994")

return function(t: T.Api)
	t.test("cleaning a worn surface drops its flaw and its darkening", function()
		local flawed = 0
		for _, s in House.startSurfaces or {} do
			if s.cond == "worn" and s.flaw ~= nil then
				local look = Look.surface({
					id = s.id,
					kind = s.kind,
					cond = s.cond,
					flaw = s.flaw,
					reno = Ladder.apply(nil, "clean", nil),
					color = s.color,
					material = s.material,
					materialId = s.materialId,
				})
				t.eq(look.flaw, nil, s.id)
				t.eq(look.color, s.color, s.id)
				flawed += 1
			end
		end
		t.ok(flawed > 0)
	end)
end
