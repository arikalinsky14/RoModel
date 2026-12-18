--!strict
-- Ceiling surface ids (phase 6, decision 1). Pure.
--
-- A ceiling piece follows its floor patch: `ceiling_<patchId>` or, when the patch spans rooms,
-- `ceiling_<patchId>@<roomId>`. A patch id is the text of the matching floor piece id after
-- `floor_`, so `floor_strip_<runId>` gives `ceiling_strip_<runId>`.

local PREFIX = "ceiling_"

export type Parsed = {
	id: string, -- the id given
	base: string, -- without the @room part
	patch: string, -- patch id (text after `ceiling_`, before `@`)
	room: string?, -- the @room part
}

local CeilingId = {}

CeilingId.PREFIX = PREFIX

function CeilingId.is(id: any): boolean
	return type(id) == "string" and string.sub(id, 1, #PREFIX) == PREFIX
end

-- `ceiling_<patchId>` or `ceiling_<patchId>@<roomId>`. Both parts must be non-empty.
function CeilingId.format(patchId: string, roomId: string?): string
	if roomId ~= nil then
		return PREFIX .. patchId .. "@" .. roomId
	end
	return PREFIX .. patchId
end

-- Nil for anything that is not a ceiling surface id.
function CeilingId.parse(id: any): Parsed?
	if not CeilingId.is(id) then
		return nil
	end
	local sid = id :: string
	local at = string.find(sid, "@", 1, true)
	local base = if at ~= nil then string.sub(sid, 1, at - 1) else sid
	local room: string? = if at ~= nil then string.sub(sid, at + 1) else nil
	local patch = string.sub(base, #PREFIX + 1)
	if patch == "" or room == "" or (room ~= nil and string.find(room, "@", 1, true) ~= nil) then
		return nil
	end
	return { id = sid, base = base, patch = patch, room = room }
end

-- The floor piece id a ceiling piece mirrors, nil for other ids.
function CeilingId.floorId(id: any): string?
	local parsed = CeilingId.parse(id)
	if parsed == nil then
		return nil
	end
	return "floor_" .. parsed.patch .. if parsed.room ~= nil then "@" .. parsed.room else ""
end

-- The ceiling piece id above a floor piece id (`floor_<patch>[@room]`), nil for other ids.
function CeilingId.fromFloor(floorId: any): string?
	if type(floorId) ~= "string" or string.sub(floorId, 1, 6) ~= "floor_" or #floorId == 6 then
		return nil
	end
	return PREFIX .. string.sub(floorId, 7)
end

return CeilingId
