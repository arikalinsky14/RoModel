--!strict
-- The zone the player's plot currently shows. The server names it in the brief and in the
-- plot hand-off; anything else is ignored, so a bad payload cannot swap the room.
--
-- `get()` is the LIVE zone (phase 5 task 8): the scope on the house after the player's wall edits,
-- rebuilt from `snapshot.walls` by `setWalls`. Ghosts, snapping, room checks and the camera read
-- it, so they see the rooms the server sees.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage.Shared.Types)
local Zones = require(ReplicatedStorage.Shared.zones.Zones)
local StartLooks = require(ReplicatedStorage.Shared.zones.StartLooks)
local ZoneView = require(ReplicatedStorage.Shared.zones.ZoneView)

local ZoneClient = {}

local currentId: Types.ZoneId = "kitchen"
local listeners: { [number]: (Types.ZoneDef) -> () } = {}
local geometryListeners: { [number]: (Types.ZoneDef) -> () } = {}
local nextId = 0
local walls: Types.WallEdits = ZoneView.noEdits()
local wallsKey = ZoneView.key(walls)
local live: Types.ZoneDef? = nil -- nil until a view differs from the start one
local startExtra: { Types.StartSurface } = {} -- start looks of surfaces the wall edits created
local looks: { [string]: Types.StartSurface }? = nil -- start looks by id, built on first use

local function rebuild()
	if wallsKey == ZoneView.key(ZoneView.noEdits()) then
		live = nil
		return
	end
	live = ZoneView.build(currentId, walls)
end

local function fire(set: { [number]: (Types.ZoneDef) -> () }, what: string)
	local def = ZoneClient.get()
	for _, fn in table.clone(set) do
		local ok, err = pcall(fn, def)
		if not ok then
			warn("ZoneClient " .. what .. " listener failed: " .. tostring(err))
		end
	end
end

function ZoneClient.get(): Types.ZoneDef
	return live or Zones.get(currentId)
end

-- Takes the snapshot's start looks for edited surfaces (anything but a list is ignored).
function ZoneClient.setStartExtra(raw: any)
	startExtra = StartLooks.clean(raw)
	looks = nil
end

-- The start look of a surface of this house, including pieces a wall edit created; nil when unknown.
function ZoneClient.startLook(id: string): Types.StartSurface?
	if looks == nil then
		looks = StartLooks.byId(currentId, startExtra)
	end
	return (looks :: { [string]: Types.StartSurface })[id]
end

function ZoneClient.id(): Types.ZoneId
	return currentId
end

-- Accepts any value; returns true when the zone changed.
function ZoneClient.apply(id: any): boolean
	if not Zones.isZoneId(id) or id == currentId or table.find(Zones.available(), id) == nil then
		return false
	end
	currentId = id :: Types.ZoneId
	looks = nil
	rebuild()
	fire(listeners, "zone")
	return true
end

-- Takes the snapshot's wall edits. Returns true when the geometry changed (rooms, walls and scope
-- rooms are new then); the geometry listeners run. Bad edits keep the old geometry.
function ZoneClient.setWalls(edits: any): boolean
	if type(edits) ~= "table" or type(edits.removed) ~= "table" or type(edits.added) ~= "table" then
		return false
	end
	if type(edits.doors) ~= "table" or type(edits.closed) ~= "table" then
		return false
	end
	local ok, key = pcall(ZoneView.key, edits :: Types.WallEdits)
	if not ok or key == wallsKey then
		return false
	end
	local before = live
	local previousWalls, previousKey = walls, wallsKey
	walls, wallsKey = edits :: Types.WallEdits, key
	rebuild()
	if wallsKey ~= ZoneView.key(ZoneView.noEdits()) and live == nil then
		warn("ZoneClient: could not build the house from the wall edits, keeping the old rooms")
		walls, wallsKey, live = previousWalls, previousKey, before
		return false
	end
	fire(geometryListeners, "geometry")
	return true
end

function ZoneClient.onChanged(fn: (Types.ZoneDef) -> ()): () -> ()
	nextId += 1
	local key = nextId
	listeners[key] = fn
	return function()
		listeners[key] = nil
	end
end

-- Runs after setWalls changed the geometry, with the new live zone.
function ZoneClient.onGeometry(fn: (Types.ZoneDef) -> ()): () -> ()
	nextId += 1
	local key = nextId
	geometryListeners[key] = fn
	return function()
		geometryListeners[key] = nil
	end
end

return ZoneClient
