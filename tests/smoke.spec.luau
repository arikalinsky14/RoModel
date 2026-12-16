--!strict
local T = require("./T")

return function(t: T.Api)
	t.test("the runner runs", function()
		t.eq(1 + 1, 2)
		t.eq({ a = 1 }, { a = 1 })
		t.fails(function()
			error("boom")
		end)
	end)
end
