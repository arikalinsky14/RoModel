--!strict
-- A compact string for a house's wall edits, so the server can put each plot's edits on its Room as
-- one attribute and a viewer can rebuild that house's rooms for the showcase tour (phase 5 task
-- 16a). Entries are joined with "|", fields with ":". It names runs and cells only, never an owner,
-- so voting stays blind. Pure.
--   r:<runId>                     a removed start run
--   a:<runId>:ax,az,bx,bz[,L]     an added run (L when load bearing)
--   d:<doorId>:<runId>:<at>:<width>
--   c:<doorId>                    a closed start doorway

local Types = require("../Types")

local EditsCodec = {}

local MAX_ENTRIES = 400

-- Ids are plain words: letters, digits, underscore, at, dash, dot.
local function plainId(s: string): boolean
	return string.match(s, "^[%w_@%-%.]+$") ~= nil
end

local function sortedKeys(set: { [string]: boolean }): { string }
	local out: { string } = {}
	for id, on in set do
		if on then
			table.insert(out, id)
		end
	end
	table.sort(out)
	return out
end

-- The string for the edits ("" for no edits). Entries come out in a fixed order.
function EditsCodec.encode(e: Types.WallEdits): string
	local parts: { string } = {}
	for _, id in sortedKeys(e.removed) do
		table.insert(parts, "r:" .. id)
	end
	for _, r in e.added do
		table.insert(
			parts,
			("a:%s:%d,%d,%d,%d%s"):format(r.id, r.a.x, r.a.z, r.b.x, r.b.z, if r.loadBearing then ",L" else "")
		)
	end
	for _, d in e.doors do
		table.insert(parts, ("d:%s:%s:%d:%d"):format(d.id, d.run, d.at, d.width))
	end
	for _, id in sortedKeys(e.closed) do
		table.insert(parts, "c:" .. id)
	end
	return table.concat(parts, "|")
end

local function int(s: string): number?
	local n = tonumber(s)
	if n == nil or n ~= math.floor(n) or math.abs(n) > 100000 then
		return nil
	end
	return n
end

-- The edits for a string from the server, or nil when it is not well formed. Anything but a string
-- is nil; "" is no edits.
function EditsCodec.decode(s: any): Types.WallEdits?
	if type(s) ~= "string" or #s > 40000 then
		return nil
	end
	local out: Types.WallEdits = { removed = {}, added = {}, doors = {}, closed = {} }
	if s == "" then
		return out
	end
	local entries = string.split(s, "|")
	if #entries > MAX_ENTRIES then
		return nil
	end
	for _, entry in entries do
		local f = string.split(entry, ":")
		local kind = f[1]
		if kind == "r" and #f == 2 and plainId(f[2]) then
			out.removed[f[2]] = true
		elseif kind == "c" and #f == 2 and plainId(f[2]) then
			out.closed[f[2]] = true
		elseif kind == "a" and #f == 3 and plainId(f[2]) then
			local n = string.split(f[3], ",")
			local ax, az, bx, bz = int(n[1] or ""), int(n[2] or ""), int(n[3] or ""), int(n[4] or "")
			if ax == nil or az == nil or bx == nil or bz == nil or (#n ~= 4 and not (#n == 5 and n[5] == "L")) then
				return nil
			end
			table.insert(out.added, {
				id = f[2],
				a = { x = ax, z = az },
				b = { x = bx, z = bz },
				loadBearing = if #n == 5 then true else nil,
			})
		elseif kind == "d" and #f == 5 and plainId(f[2]) and plainId(f[3]) then
			local at, width = int(f[4]), int(f[5])
			if at == nil or width == nil then
				return nil
			end
			table.insert(out.doors, { id = f[2], run = f[3], at = at, width = width })
		else
			return nil
		end
	end
	return out
end

return EditsCodec
