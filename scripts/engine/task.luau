--!strict
-- Open Cloud Luau Execution task: runs the in-engine specs inside a real Roblox server.
-- scripts/engine_test.py sends this file as the task script. With --filter it swaps the
-- FILTER line below for one holding the filter text, so only specs whose name contains it run.
-- Specs live in tests/engine/*.engine.luau and are built into ServerStorage.EngineTests,
-- only in the test place. They use the same spec API as the Lune specs (tests/T.luau).
-- Results come back as the task's return value; FAIL lines come back in the task logs.

local ServerStorage = game:GetService("ServerStorage")

local FILTER: string? = nil -- engine_test.py: filter line

local kit = ServerStorage:FindFirstChild("EngineTests")
if kit == nil then
	error("ServerStorage.EngineTests is missing: was the place built from the engine test project?")
end

local T = require(kit:FindFirstChild("T") :: ModuleScript) :: any
local specsFolder = kit:FindFirstChild("specs")
if specsFolder == nil then
	error("ServerStorage.EngineTests.specs is missing")
end

local specs: { ModuleScript } = {}
for _, d in specsFolder:GetDescendants() do
	if d:IsA("ModuleScript") and string.sub(d.Name, -7) == ".engine" then
		table.insert(specs, d)
	end
end
table.sort(specs, function(a, b)
	local an: string, bn: string = a:GetFullName(), b:GetFullName()
	return an < bn
end)

local passed, failed, files = 0, 0, 0
local broken: { string } = {}
for _, m in specs do
	local name = string.sub(m.Name, 1, -8)
	if FILTER == nil or string.find(name, FILTER, 1, true) then
		files += 1
		local ok, spec = pcall(require, m)
		if not ok then
			print("FAIL " .. name .. ": " .. tostring(spec))
			table.insert(broken, name)
			failed += 1
		elseif type(spec) == "function" then
			local p, f = T.runSpec(name, spec)
			passed += p
			failed += f
		else
			passed += 1
		end
	end
end

print(string.format("%d passed, %d failed", passed, failed))
return {
	passed = passed,
	failed = failed,
	files = files,
	broken = broken,
}
