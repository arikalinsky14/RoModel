--!strict
-- Wall surface ids (phase 5, decisions 7 and 7a). Pure.
--
-- A run face piece is `wall_<runId>_<side>` or, when the face borders several rooms,
-- `wall_<runId>_<side>@<roomId>`. An exterior wall is `wall_<wallId>`. The client needs the run and
-- side behind a piece id to find the Wall_<runId> model (cutaway) and to select a face. Run ids hold
-- underscores themselves, so the split only trusts a `_a` or `_b` suffix when what is left is a
-- known run id.

local Types = require("../Types")

export type Parsed = {
	id: string, -- the id given
	base: string, -- without the @room part
	room: string?, -- the @room part
	run: string, -- run id (or the exterior wall id): the Wall_<run> model name without the prefix
	side: ("a" | "b")?, -- nil for an exterior wall
	exterior: boolean,
}

local WallFace = {}

-- The id without its `@room` part (floor pieces too).
function WallFace.base(id: string): string
	local at = string.find(id, "@", 1, true)
	if at == nil then
		return id
	end
	return string.sub(id, 1, at - 1)
end

-- Every run id of a house with its edits (removed runs included: their faces simply never exist).
function WallFace.runSet(house: { runs: { Types.RunDef } }, edits: Types.WallEdits?): { [string]: boolean }
	local out: { [string]: boolean } = {}
	for _, r in house.runs do
		out[r.id] = true
	end
	if edits ~= nil then
		for _, r in edits.added do
			out[r.id] = true
		end
	end
	return out
end

-- Nil for anything that is not a wall surface id.
function WallFace.parse(sid: string, runs: { [string]: boolean }): Parsed?
	if type(sid) ~= "string" or string.sub(sid, 1, 5) ~= "wall_" then
		return nil
	end
	local base = WallFace.base(sid)
	local rest = string.sub(base, 6)
	if rest == "" then
		return nil
	end
	local at = string.find(sid, "@", 1, true)
	local room: string? = if at ~= nil then string.sub(sid, at + 1) else nil
	local tail = string.sub(rest, -2)
	if tail == "_a" or tail == "_b" then
		local run = string.sub(rest, 1, -3)
		if runs[run] == true then
			return {
				id = sid,
				base = base,
				room = room,
				run = run,
				side = if tail == "_a" then "a" else "b",
				exterior = false,
			}
		end
	end
	return { id = sid, base = base, room = room, run = rest, side = nil, exterior = true }
end

return WallFace
