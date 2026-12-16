--!strict
-- Tiny test API for tests/run.luau. A spec file looks like:
--
--   return function(t: T.Api)
--       t.test("snaps to the nearest cell", function()
--           t.eq(Grid.snap(0.16), 1)
--       end)
--   end

export type Api = {
	test: (name: string, fn: () -> ()) -> (),
	eq: (actual: any, expected: any, label: string?) -> (),
	near: (actual: number, expected: number, eps: number?, label: string?) -> (),
	ok: (cond: any, label: string?) -> (),
	fails: (fn: () -> (), label: string?) -> (),
}

local T = {}

local function show(v: any): string
	if type(v) == "table" then
		local parts = {}
		for k, x in v do
			table.insert(parts, tostring(k) .. "=" .. show(x))
		end
		table.sort(parts)
		return "{" .. table.concat(parts, ", ") .. "}"
	end
	return tostring(v)
end

local function deepEq(a: any, b: any): boolean
	if type(a) ~= "table" or type(b) ~= "table" then
		return a == b
	end
	for k, v in a do
		if not deepEq(v, b[k]) then
			return false
		end
	end
	for k in b do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function T.runSpec(path: string, spec: (Api) -> ()): (number, number)
	local cases: { { name: string, fn: () -> () } } = {}
	local api: Api = {
		test = function(name, fn)
			table.insert(cases, { name = name, fn = fn })
		end,
		eq = function(actual, expected, label)
			if not deepEq(actual, expected) then
				error(
					string.format(
						"%sexpected %s, got %s",
						label and (label .. ": ") or "",
						show(expected),
						show(actual)
					),
					2
				)
			end
		end,
		near = function(actual, expected, eps, label)
			if math.abs(actual - expected) > (eps or 1e-6) then
				error(
					string.format(
						"%sexpected %s, got %s",
						label and (label .. ": ") or "",
						tostring(expected),
						tostring(actual)
					),
					2
				)
			end
		end,
		ok = function(cond, label)
			if not cond then
				error((label or "expected a truthy value"), 2)
			end
		end,
		fails = function(fn, label)
			if pcall(fn) then
				error((label or "expected an error"), 2)
			end
		end,
	}
	spec(api)

	local passed, failed = 0, 0
	for _, case in cases do
		local ok, err = pcall(case.fn)
		if ok then
			passed += 1
		else
			failed += 1
			print(string.format("FAIL %s > %s\n     %s", path, case.name, tostring(err)))
		end
	end
	print(string.format("%-48s %d passed%s", path, passed, failed > 0 and (", " .. failed .. " failed") or ""))
	return passed, failed
end

return T
