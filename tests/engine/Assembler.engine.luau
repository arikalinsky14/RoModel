--!strict
-- Every catalog item assembles in the real engine and obeys load-speed rules 2 and 3:
-- at most 6 visible parts plus one hitbox, all anchored, no collision, no touch.
local T = require(script.Parent.Parent.T)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assembler = require(Shared.furniture.Assembler) :: any
local Catalog = require(Shared.furniture.Catalog) :: any

local MAX_VISIBLE_PARTS = 6

return function(t: T.Api)
	for _, item in Catalog.items do
		t.test(item.id .. " builds within the part cap", function()
			local model = Assembler.build(item.id, 1)
			local visible = 0
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					t.ok(d.Anchored, d.Name .. " Anchored")
					t.ok(not d.CanCollide, d.Name .. " CanCollide off")
					t.ok(not d.CanTouch, d.Name .. " CanTouch off")
					if d.Name ~= "Hitbox" then
						visible += 1
					end
				end
			end
			t.ok(visible >= 1, "has visible parts")
			t.ok(visible <= MAX_VISIBLE_PARTS, string.format("%d visible parts, cap %d", visible, MAX_VISIBLE_PARTS))
			t.ok(model.PrimaryPart ~= nil and model.PrimaryPart.Name == "Hitbox", "PrimaryPart is the hitbox")
			model:Destroy()
		end)
	end

	t.test("ghost builds cannot be hit by placement raycasts", function()
		local model = Assembler.build(Catalog.items[1].id, 1, { ghost = true })
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				t.ok(not d.CanQuery, d.Name .. " CanQuery off on a ghost")
			end
		end
		model:Destroy()
	end)

	t.test("unknown items are refused", function()
		t.fails(function()
			Assembler.build("no_such_item", 1)
		end)
	end)
end
