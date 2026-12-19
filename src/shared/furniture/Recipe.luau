--!strict
-- Turns a catalog item into positioned parts, a footprint, a height and a price.
-- Pure: no Roblox globals.

local Types = require("../Types")
local Pieces = require("./Pieces")
local Catalog = require("./Catalog")
local deepFreeze = require("./Freeze")
local Palette = require("../reno/Palette")
local Units = require("../Units")

type CatalogItem = Types.CatalogItem
type Resolved = Types.Resolved
type PieceDef = Types.PieceDef
type PieceMap = { [string]: PieceDef }

local ALLOWED_MATERIALS: { [string]: boolean } = {
	Wood = true,
	WoodPlanks = true,
	SmoothPlastic = true,
	Plastic = true,
	Metal = true,
	Marble = true,
	Granite = true,
	Slate = true,
	Fabric = true,
	Plaster = true,
	CeramicTiles = true,
	Carpet = true,
}

local Recipe = {}

local cache: { [string]: Resolved } = {}

local function finite(n: any): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function isInt(n: any): boolean
	return finite(n) and n == math.floor(n)
end

-- True when t is a table whose keys are exactly 1..#t.
local function isArray(t: any): boolean
	if type(t) ~= "table" then
		return false
	end
	local n = 0
	for k in pairs(t) do
		if type(k) ~= "number" or not isInt(k) or k < 1 then
			return false
		end
		n += 1
	end
	return n == #t
end

local function vecOk(vec: any, positive: boolean): boolean
	if type(vec) ~= "table" then
		return false
	end
	for _, key in { "x", "y", "z" } do
		local c = vec[key]
		if not finite(c) or (positive and c <= 0) then
			return false
		end
	end
	return true
end

-- Returns the problems with one piece definition (used for every piece a recipe touches).
local function pieceProblems(def: any, label: string, out: { string })
	if type(def) ~= "table" then
		table.insert(out, label .. ": piece definition is not a table")
		return
	end
	if not vecOk(def.size, true) then
		table.insert(out, label .. ": size is not three finite positive numbers")
	end
	if type(def.slot) ~= "string" then
		table.insert(out, label .. ": slot is not a string")
	end
	if not finite(def.price) or def.price < 0 then
		table.insert(out, label .. ": price is not a finite non-negative number")
	end
	if type(def.sockets) ~= "table" then
		table.insert(out, label .. ": sockets is not a table")
	else
		for name, offset in def.sockets do
			if type(name) ~= "string" or not vecOk(offset, false) then
				table.insert(out, label .. ": socket " .. tostring(name) .. " is not a finite vector")
			end
		end
	end
end

function Recipe.validate(item: any, pieces: PieceMap?): { string }
	local defs = pieces or Pieces.byId
	local problems: { string } = {}
	local function add(msg: string)
		table.insert(problems, msg)
	end

	if type(item) ~= "table" then
		add("item is not a table")
		return problems
	end
	if type(item.id) ~= "string" or item.id == "" then
		add("item id is not a non-empty string")
	end
	local parts: any = item.parts
	if not isArray(parts) or #parts == 0 then
		add("parts is not a non-empty array")
		parts = {}
	end

	local usedSlots: { [string]: boolean } = {}
	local checkedPieces: { [string]: boolean } = {}
	for i, rawPart in ipairs(parts) do
		local label = "part " .. i
		local part: any = rawPart
		if type(part) ~= "table" then
			add(label .. ": not a table")
			continue
		end
		local def: any = nil
		if type(part.piece) ~= "string" then
			add(label .. ": piece is not a string")
		else
			def = defs[part.piece]
			if def == nil then
				add(label .. ": unknown piece " .. part.piece)
			elseif not checkedPieces[part.piece] then
				checkedPieces[part.piece] = true
				pieceProblems(def, label .. " (" .. part.piece .. ")", problems)
			end
		end
		if def ~= nil and type(def) == "table" and type(def.slot) == "string" then
			usedSlots[def.slot] = true
		end

		if part.at ~= nil and not vecOk(part.at, false) then
			add(label .. ": at is not a finite vector")
		end
		if i == 1 then
			if part.to ~= nil or part.socket ~= nil then
				add(label .. ": root must not have to or socket")
			end
		elseif part.at == nil then
			local to = part.to
			local parentDef: any = nil
			if not isInt(to) then
				add(label .. ": to is not an integer")
			elseif to < 1 or to >= i then
				add(label .. ": to " .. tostring(to) .. " must point at an earlier part")
			else
				local parent = parts[to]
				if type(parent) == "table" and type(parent.piece) == "string" then
					parentDef = defs[parent.piece]
				end
			end
			if type(part.socket) ~= "string" then
				add(label .. ": socket is not a string")
			elseif parentDef ~= nil then
				local sockets = if type(parentDef) == "table" then parentDef.sockets else nil
				if type(sockets) ~= "table" or not vecOk(sockets[part.socket], false) then
					add(label .. ": socket " .. part.socket .. " missing on parent")
				end
			end
		end
	end

	local decorTop: any = item.decorTop
	if decorTop ~= nil then
		if
			type(decorTop) ~= "table"
			or not finite(decorTop.cx)
			or not finite(decorTop.cz)
			or not finite(decorTop.y)
			or not finite(decorTop.sx)
			or not finite(decorTop.sz)
			or decorTop.sx <= 0
			or decorTop.sz <= 0
			or decorTop.y <= 0
		then
			add("decorTop is not a rect of finite numbers with positive sx, sz and y")
		end
	end
	if item.window ~= nil and (item.window ~= true or item.mount ~= "wall") then
		add("window is only valid as true on a wall mount")
	end

	local footprint: any = item.footprint
	if footprint ~= nil then
		local x, z = nil, nil
		if type(footprint) == "table" then
			x, z = footprint.x, footprint.z
		end
		if not finite(x) or not finite(z) or x <= 0 or z <= 0 then
			add("footprint is not two finite positive numbers")
		end
	end

	local swatches: any = item.swatches
	if not isArray(swatches) or #swatches == 0 then
		add("swatches is not a non-empty array")
		return problems
	end
	for si, rawSwatch in ipairs(swatches) do
		local label = "swatch " .. si
		local swatch: any = rawSwatch
		if type(swatch) ~= "table" then
			add(label .. ": not a table")
			continue
		end
		if type(swatch.name) ~= "string" or swatch.name == "" then
			add(label .. ": name is not a non-empty string")
		end
		local finishes: any = swatch.finishes
		if type(finishes) ~= "table" then
			add(label .. ": finishes is not a table")
			continue
		end
		for slot in usedSlots do
			if finishes[slot] == nil then
				add(label .. ": missing slot " .. slot)
			end
		end
		for slot, finish in finishes do
			local fl = label .. " slot " .. tostring(slot)
			if type(finish) ~= "table" then
				add(fl .. ": finish is not a table")
				continue
			end
			if type(finish.color) ~= "string" or string.match(finish.color, "^#%x%x%x%x%x%x$") == nil then
				add(fl .. ": color is not #RRGGBB")
			end
			if type(finish.material) ~= "string" or not ALLOWED_MATERIALS[finish.material] then
				add(fl .. ": material not allowed")
			end
			local tr: any = finish.transparency
			if tr ~= nil and (type(tr) ~= "number" or tr ~= tr or tr < 0 or tr > 1) then
				add(fl .. ": transparency not in 0..1")
			end
		end
	end
	return problems
end

-- Resolves a recipe. Errors if the item has problems.
function Recipe.resolve(item: CatalogItem, pieces: PieceMap?): Resolved
	local defs = pieces or Pieces.byId
	local problems = Recipe.validate(item, defs)
	if #problems > 0 then
		error("recipe " .. tostring((item :: any).id) .. " invalid: " .. problems[1])
	end
	local offsets: { Types.Vec3 } = {}
	local out: { Types.ResolvedPart } = {}
	local height, price = 0, 0
	for i, part in item.parts do
		local def = defs[part.piece]
		local offset: Types.Vec3 = { x = 0, y = 0, z = 0 }
		if part.at ~= nil then
			offset = { x = part.at.x, y = part.at.y, z = part.at.z }
		elseif i > 1 then
			local to = part.to :: number
			local parentDef = defs[item.parts[to].piece]
			local s = parentDef.sockets[part.socket :: string]
			local base = offsets[to]
			offset = { x = base.x + s.x, y = base.y + s.y, z = base.z + s.z }
		end
		offsets[i] = offset
		table.insert(out, {
			piece = def.id,
			offset = offset,
			size = { x = def.size.x, y = def.size.y, z = def.size.z },
			slot = def.slot,
		})
		height = math.max(height, offset.y + def.size.y)
		price += def.price
	end
	local root = defs[item.parts[1].piece]
	return {
		parts = out,
		footprint = if item.footprint ~= nil
			then { x = item.footprint.x, z = item.footprint.z }
			else { x = root.size.x, z = root.size.z },
		height = height,
		price = price,
	}
end

function Recipe.get(itemId: string): CatalogItem?
	return Catalog.byId[itemId]
end

-- Cached resolve by catalog id.
function Recipe.resolved(itemId: string): Resolved?
	local hit = cache[itemId]
	if hit then
		return hit
	end
	local item = Catalog.byId[itemId]
	if item == nil then
		return nil
	end
	local r = deepFreeze(Recipe.resolve(item))
	cache[itemId] = r
	return r
end

-- True when a front can replace the item's doors and handles: it has a door or handle piece and
-- every door is a 45 or 60 piece or the 90 door pair (applyFront maps doors by that suffix).
-- Appliances and the pantry have doors outside the mapping, so they take no front.
function Recipe.hasFronts(item: CatalogItem): boolean
	if type(item) ~= "table" or type(item.parts) ~= "table" then
		return false
	end
	local found = false
	for _, part in item.parts do
		local def = Pieces.byId[part.piece]
		if def ~= nil and def.kind == "door" then
			local width = string.match(part.piece, "_(%d+)$")
			if width ~= "45" and width ~= "60" and not string.find(part.piece, "_pair_90$") then
				return false
			end
			found = true
		elseif def ~= nil and def.kind == "handle" then
			found = true
		end
	end
	return found
end

-- Returns a copy of the item with every door and handle swapped for the front's pieces.
-- Doors map by width (the 45 or 60 suffix of the piece id, or the 90 pair). Nil for an unknown front, an item
-- without fronts, or a door whose width has no mapping.
function Recipe.applyFront(item: CatalogItem, frontId: string): CatalogItem?
	if type(frontId) ~= "string" or not Recipe.hasFronts(item) then
		return nil
	end
	local front = Palette.fronts.byId[frontId]
	if front == nil then
		return nil
	end
	local parts: { Types.RecipePart } = {}
	for _, part in item.parts do
		local def = Pieces.byId[part.piece]
		local piece = part.piece
		if def ~= nil and def.kind == "door" then
			local width = string.match(part.piece, "_(%d+)$")
			if string.find(part.piece, "_pair_90$") then
				piece = front.pair90
			elseif width == "45" then
				piece = front.door45
			elseif width == "60" then
				piece = front.door60
			else
				return nil
			end
		elseif def ~= nil and def.kind == "handle" then
			piece = front.handle
		end
		table.insert(parts, { piece = piece, to = part.to, socket = part.socket, at = part.at })
	end
	local copy: CatalogItem = table.clone(item)
	copy.parts = parts
	return deepFreeze(copy)
end

local mountCache: { [string]: Types.MountInfo } = {}

-- What the placement rules read about an item: its mount, the height of its bottom edge (wall
-- mounts), its height and, when the catalog flags it hostsDecor, its top rectangle. The top is the
-- item's highest `top` piece, or the root piece's footprint at full height for items without
-- one (console, bookshelf). Chairs, appliances and lamps are never hosts: the flag is data.
function Recipe.mountInfo(itemId: string): Types.MountInfo?
	local hit = mountCache[itemId]
	if hit then
		return hit
	end
	local item = Catalog.byId[itemId]
	local r = Recipe.resolved(itemId)
	if item == nil or r == nil then
		return nil
	end
	local lift = item.mountHeight or 0
	if item.mount == "ceiling" then
		lift = Units.WALL_HEIGHT - r.height -- the item bottom, so its top meets the ceiling at WALL_HEIGHT
	end
	local top: Types.TopRect? = nil
	local dt = item.decorTop
	if dt ~= nil then
		-- a seat or mattress top set by hand wins over the piece rule
		top = { cx = dt.cx, cz = dt.cz, sx = dt.sx, sz = dt.sz, y = lift + dt.y }
	elseif item.hostsDecor == true then
		local best: Types.ResolvedPart? = nil
		for i, part in r.parts do
			local def = Pieces.byId[item.parts[i].piece]
			if def.kind == "top" and (best == nil or part.offset.y + part.size.y > best.offset.y + best.size.y) then
				best = part
			end
		end
		if best then
			top = {
				cx = best.offset.x,
				cz = best.offset.z,
				sx = best.size.x,
				sz = best.size.z,
				y = lift + best.offset.y + best.size.y,
			}
		else
			top = { cx = 0, cz = 0, sx = r.footprint.x, sz = r.footprint.z, y = lift + r.height }
		end
	end
	local info: Types.MountInfo = {
		mount = item.mount or "floor",
		mountHeight = lift,
		height = r.height,
		top = top,
		fan = if item.mount == "ceiling" and item.fan == true then true else nil,
		window = if item.window == true then true else nil,
		outdoor = item.outdoor,
	}
	mountCache[itemId] = deepFreeze(info)
	return info
end

function Recipe.footprintOf(itemId: string): Types.Vec2?
	local r = Recipe.resolved(itemId)
	if r == nil then
		return nil
	end
	return r.footprint
end

return Recipe
