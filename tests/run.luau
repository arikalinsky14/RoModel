--!strict
-- Unit test runner for pure shared modules. Runs under Lune, outside Studio.
-- Each tests/**/*.spec.luau returns a function that receives the test API below.
-- Usage: lune run tests/run [name-filter]

local fs = require("@lune/fs")
local process = require("@lune/process")
local T = require("./T")

local filter = process.args[1]

local function collect(dir: string, out: { string })
	for _, name in fs.readDir(dir) do
		local path = dir .. "/" .. name
		if fs.isDir(path) then
			collect(path, out)
		elseif string.sub(name, -10) == ".spec.luau" then
			table.insert(out, path)
		end
	end
end

local specs: { string } = {}
collect("tests", specs)
table.sort(specs)

local passed, failed = 0, 0
for _, path in specs do
	if filter == nil or string.find(path, filter, 1, true) then
		local modulePath = "./" .. string.sub(string.sub(path, 7), 1, -6) -- strip "tests/" and ".luau"
		-- A spec either returns function(t) or is a script that errors on failure when required.
		local ok, spec = pcall(require :: any, modulePath)
		if not ok then
			print("FAIL " .. path .. ": " .. tostring(spec))
			failed += 1
		elseif type(spec) == "function" then
			local p, f = T.runSpec(path, spec)
			passed += p
			failed += f
		else
			passed += 1
		end
	end
end

print(string.format("%d passed, %d failed", passed, failed))
if failed > 0 or passed == 0 then
	process.exit(1)
end
