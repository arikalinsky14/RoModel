--!strict
local T = require("../T")
local PieceAssets = require("../../src/shared/furniture/PieceAssets")
local Pieces = require("../../src/shared/furniture/Pieces")

return function(t: T.Api)
	t.test("every piece asset id is a known piece with a positive integer id", function()
		for id, assetId in PieceAssets do
			t.ok(Pieces.byId[id] ~= nil, "unknown piece in PieceAssets: " .. id)
			t.ok(assetId > 0 and assetId == math.floor(assetId), "bad asset id for " .. id)
		end
	end)
end
