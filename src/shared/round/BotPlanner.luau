--!strict
-- Pure bot planning (phase 3 decision 9). A bot draws a personality, then builds a plan by
-- simulating on a scratch HouseState: every action in the plan returned ok there, so the same
-- actions on a fresh house of the same zone all succeed. Spend is steered toward a target drawn
-- from the personality (thrifty bots stay well under budget, lavish ones go over).
-- Actions carry the times a player would plausibly act, spread over the renovate phase.
-- Content (targets, options, items) is read from the zone, Catalog, Palette and Ladder.
-- Zone fixes and ids are never hard-coded. No Roblox globals, so Lune can test it.
-- Phase 4 task 19: bots furnish each room with items of its category (light and decor anywhere,
-- entry and hall get decor and lights only), build joined counter runs, reupholster, and aim at the
-- drawn round budget (a little over is allowed, like people do).

local Types = require("../Types")
local HouseState = require("../house/HouseState")
local Ladder = require("../reno/Ladder")
local Palette = require("../reno/Palette")
local Catalog = require("../furniture/Catalog")
local Recipe = require("../furniture/Recipe")
local Pieces = require("../furniture/Pieces")
local CounterJoin = require("../furniture/CounterJoin")
local RoomFit = require("./RoomFit")
local Grid = require("../placement/Grid")
local PlaceMath = require("../placement/PlaceMath")
local Scope = require("../zones/Scope")
local Budget = require("../reno/Budget")
local Zones = require("../zones/Zones")
local HouseGeo = require("../house/HouseGeo")
local CellMap = require("../house/CellMap")
local WallEdit = require("../house/WallEdit")

type ZoneDef = Types.ZoneDef
type Vec2 = Types.Vec2

export type Rng = {
	NextNumber: (self: Rng) -> number,
	NextInteger: (self: Rng, a: number, b: number) -> number,
}

export type Personality = {
	thrift: number, -- 0 lavish to 1 thrifty
	care: number, -- 0 misses fixes to 1 finds every one
	family: string, -- Palette paint group the bot paints from
	appetite: number, -- 0 to 3 catalog items it wants to buy
	tinker: number, -- 0 to 2 colours tried and undone before settling
	accent: boolean, -- one wall in a second colour of the family
	pace: number, -- 0 to 1: how much of the phase the bot uses
	order: { string }, -- which kind of work comes first
}

export type Op = "renovate" | "place" | "remove" | "replace" | "undo" | "redo" | "editWall"
export type Action = { at: number, op: Op, args: { any } }

export type Raw = { op: Op, args: { any }, quick: boolean? }

local FIRST_MIN, FIRST_MAX = 8, 30
local LAST_GAP = 15 -- nothing happens in the last 15 s
local OVERSHOOT = 1.06
local MAX_OVER = 1.12 -- no purchase takes a bot past this share of the budget
local MAX_ARGS = 10 -- the longest remote call (replace) has ten arguments

local BotPlanner = {}

local function chance(rng: Rng, p: number): boolean
	return rng:NextNumber() < p
end

local function pick<T>(rng: Rng, list: { T }): T
	return list[rng:NextInteger(1, #list)]
end

local function clamp(x: number, lo: number, hi: number): number
	return math.max(lo, math.min(hi, x))
end

local function families(): { string }
	local seen: { [string]: boolean } = {}
	local out: { string } = {}
	for _, p in Palette.paints.list do
		if not seen[p.group] then
			seen[p.group] = true
			table.insert(out, p.group)
		end
	end
	return out
end

local ORDERS: { { string } } = {
	{ "fix", "surface", "item", "buy" },
	{ "surface", "fix", "item", "buy" },
	{ "item", "fix", "surface", "buy" },
	{ "fix", "item", "buy", "surface" },
	{ "surface", "item", "fix", "buy" },
	{ "buy", "fix", "surface", "item" },
}

function BotPlanner.personality(rng: Rng): Personality
	local fams = families()
	local thrift = rng:NextNumber()
	-- most bots add one to three items; only the very thrifty may add none
	local appetite = clamp(math.floor(1 + (1 - thrift) * 2 + (rng:NextNumber() - 0.5) + 0.5), 0, 3)
	return {
		thrift = thrift,
		care = rng:NextNumber(),
		family = pick(rng, fams),
		appetite = appetite,
		tinker = rng:NextInteger(0, 2),
		accent = chance(rng, 0.4),
		pace = rng:NextNumber(),
		order = table.clone(pick(rng, ORDERS)),
	}
end

-- Planning context -------------------------------------------------------------------------

type Ctx = {
	zone: ZoneDef,
	house: Types.HouseDef?, -- the house the zone views; wall edits need it
	rng: Rng,
	p: Personality,
	target: number,
	cap: number,
	scratch: HouseState.State,
	accepted: { Raw },
	paints: { string }, -- the family
	wallPaint: string,
	itemPaint: string,
	bought: number,
}

local function applyRaw(state: HouseState.State, raw: Raw): Types.Result
	-- a fixed count keeps a nil wall from cutting off the surface argument
	return (state :: any)[raw.op](state, table.unpack(raw.args, 1, MAX_ARGS))
end

local function rebuild(ctx: Ctx)
	local s = HouseState.new(ctx.zone, ctx.zone, nil, ctx.house)
	for _, raw in ctx.accepted do
		applyRaw(s, raw)
	end
	ctx.scratch = s
end

-- Apply the whole sequence to the scratch house. Any rejection, or `accept` returning false,
-- rolls the scratch back (by replay) and drops the sequence. Returns whether it stuck, the ids the
-- sequence made, and the reason and id of the refusal (reason "ok" when `accept` said no).
local function attempt(
	ctx: Ctx,
	seq: { Raw },
	accept: ((Types.Snapshot) -> boolean)?
): (boolean, { string }, Types.Reason, string?)
	local ids: { string } = {}
	for i, raw in seq do
		local res = applyRaw(ctx.scratch, raw)
		if not res.ok then
			-- a refused action changes nothing, so only a sequence that got further needs the replay
			if i > 1 then
				rebuild(ctx)
			end
			return false, ids, res.reason, res.id
		end
		table.insert(ids, res.id or "")
	end
	if accept and not accept(ctx.scratch:snapshot()) then
		rebuild(ctx)
		return false, ids, "ok", nil
	end
	for _, raw in seq do
		table.insert(ctx.accepted, raw)
	end
	return true, ids, "ok", nil
end

local function spentNow(ctx: Ctx): number
	return ctx.scratch:snapshot().spent
end

-- Weighted order without replacement.
local function weightedOrder<T>(rng: Rng, entries: { { w: number, v: T } }): { T }
	local pool = table.clone(entries)
	local out: { T } = {}
	while #pool > 0 do
		local total = 0
		for _, e in pool do
			total += e.w
		end
		local r = rng:NextNumber() * total
		local chosen = #pool
		for i, e in pool do
			r -= e.w
			if r < 0 then
				chosen = i
				break
			end
		end
		table.insert(out, pool[chosen].v)
		table.remove(pool, chosen)
	end
	return out
end

local function renoRaw(id: string, tier: string, option: string?): Raw
	return { op = "renovate", args = { id, tier, option } }
end

-- Colour tinkering: try other colours of the family and undo each before settling.
local function paintSeq(ctx: Ctx, id: string, final: string, current: string?): { Raw }
	local seq: { Raw } = {}
	local tries = 0
	if ctx.p.tinker > 0 and chance(ctx.rng, 0.6) then
		tries = ctx.rng:NextInteger(1, ctx.p.tinker)
	end
	local others: { string } = {}
	for _, c in ctx.paints do
		if c ~= final and c ~= current then
			table.insert(others, c)
		end
	end
	for _ = 1, math.min(tries, #others) do
		local i = ctx.rng:NextInteger(1, #others)
		table.insert(seq, renoRaw(id, "repaint", others[i]))
		local undo: Raw = { op = "undo", args = {}, quick = true }
		table.insert(seq, undo)
		table.remove(others, i)
	end
	local last = renoRaw(id, "repaint", final)
	last.quick = #seq > 0
	table.insert(seq, last)
	return seq
end

-- Any non-dated catalog item, optionally limited to some categories (replace keeps the category).
local function chooseCatalogItem(ctx: Ctx, avoid: string?, cats: { string }?): string
	local ids: { string } = {}
	for _, item in Catalog.items do
		-- a door only goes where a doorway is (bots reach it by swapping a start door), never as a buy
		if
			item.id ~= avoid
			and item.dated ~= true
			and item.mount ~= "doorway"
			and item.mount ~= "ceiling" -- ceiling lights come only from addCeilingLight, one per room
			and item.outdoor ~= "only" -- patio items go on the deck only (buyPatio)
			and (cats == nil or table.find(cats, item.category) ~= nil)
		then
			table.insert(ids, item.id)
		end
	end
	if #ids == 0 then
		if cats ~= nil then
			return chooseCatalogItem(ctx, avoid, nil)
		end
		return Catalog.items[#Catalog.items].id
	end
	return pick(ctx.rng, ids)
end

-- The kind of the item's largest piece (frame, body, fixture, leg, top, lamp, decor), a broad
-- stand-in for what the item is, so a swap never turns a linen closet into a toilet.
local function bodyKind(itemId: string): string
	local item = Catalog.byId[itemId]
	local r = Recipe.resolved(itemId)
	local best, bestVol = "", -1
	if item ~= nil and r ~= nil then
		for i, part in r.parts do
			local vol = part.size.x * part.size.y * part.size.z
			local def = Pieces.byId[item.parts[i].piece]
			if def ~= nil and vol > bestVol then
				best, bestVol = def.kind, vol
			end
		end
	end
	return best
end

-- Swap for an item: same category and mount, a footprint within 0.3 m in width, and the same body
-- kind. Nil when the catalog has no such item.
local function chooseReplacement(ctx: Ctx, oldId: string): string?
	local old = Catalog.byId[oldId]
	local oldFp = Recipe.footprintOf(oldId)
	if old == nil or oldFp == nil then
		return nil
	end
	local kind = bodyKind(oldId)
	local ids: { string } = {}
	for _, item in Catalog.items do
		if item.id ~= oldId and item.dated ~= true and item.category == old.category then
			local fp = Recipe.footprintOf(item.id)
			if
				fp ~= nil
				and (item.mount or "floor") == (old.mount or "floor")
				and math.abs(fp.x - oldFp.x) <= 0.3
				and bodyKind(item.id) == kind
			then
				table.insert(ids, item.id)
			end
		end
	end
	if #ids == 0 then
		return nil
	end
	return pick(ctx.rng, ids)
end

-- The scope rooms a bot may buy indoor items for. Outdoor rooms (the deck) are skipped:
-- bots furnish them only through buyPatio.
local function indoorRooms(ctx: Ctx): { Types.RoomRect }
	local out: { Types.RoomRect } = {}
	for _, r in Scope.rooms(ctx.scratch:zone()) do
		if r.outdoor ~= true then
			table.insert(out, r)
		end
	end
	return out
end

-- An item for a room: mostly its own category, otherwise light or decor, rarely anything.
local function chooseForRoom(ctx: Ctx, room: Types.RoomRect): string
	local rng = ctx.rng
	local cats: { string } = { "decor", "light" }
	if not RoomFit.lightRoom(room) then
		local r = rng:NextNumber()
		if r < 0.68 then
			cats = { room.category :: string }
		elseif r >= 0.95 then
			return chooseCatalogItem(ctx, nil, nil)
		end
	end
	return chooseCatalogItem(ctx, nil, cats)
end

local function randomSwatch(ctx: Ctx, itemId: string): number
	local item = Catalog.byId[itemId]
	return ctx.rng:NextInteger(1, math.max(1, #item.swatches))
end

-- Counter top finish, drawn only for items that have topSwatches so other draws keep their order.
local function randomTop(ctx: Ctx, itemId: string): number?
	local item = Catalog.byId[itemId]
	if item.topSwatches == nil then
		return nil
	end
	return ctx.rng:NextInteger(1, #item.topSwatches)
end

-- True for a start surface drawn as popcorn (the Pebble material).
local function startsTextured(zone: ZoneDef, id: string): boolean
	for _, s in zone.startSurfaces or {} do
		if s.id == id then
			return s.material == "Pebble"
		end
	end
	return false
end

-- The start look (material, material variant id) of a start surface, nil when it has none.
local function startLookOf(zone: ZoneDef, id: string): (string?, string?)
	for _, s in zone.startSurfaces or {} do
		if s.id == id then
			return s.material, s.materialId
		end
	end
	return nil, nil
end

-- The lightest paint of the bot's colour family (ceilings are mostly painted white).
local function lightestPaint(ctx: Ctx): string
	local best, bestSum = ctx.wallPaint, -1
	for _, id in ctx.paints do
		local def = Palette.paints.byId[id]
		if def ~= nil then
			local r, g, b = string.match(def.color, "#(%x%x)(%x%x)(%x%x)")
			local sum = (tonumber(r, 16) or 0) + (tonumber(g, 16) or 0) + (tonumber(b, 16) or 0)
			if sum > bestSum then
				best, bestSum = id, sum
			end
		end
	end
	return best
end

-- Candidate sequences for one target, in the order the bot would reach for them.
-- upgrade biases toward the expensive tiers (used to top up spend).
local function candidates(ctx: Ctx, targetId: string, upgrade: boolean): { { Raw } }
	local t = ctx.p.thrift
	local rng = ctx.rng
	local cheap = if upgrade then 0.1 else 1
	local entries: { { w: number, v: { Raw } } } = {}
	local function add(w: number, seq: { Raw })
		table.insert(entries, { w = w, v = seq })
	end

	local placement = ctx.scratch:get(targetId)
	if placement ~= nil then
		local reno: Types.Reno = placement.reno or {}
		add((1.2 * t + 0.3) * cheap, { renoRaw(targetId, "clean", nil) })
		add(1.2 * cheap, paintSeq(ctx, targetId, ctx.itemPaint, reno.paint))
		local finishes = Ladder.options("item", "refinish")
		if #finishes > 0 then
			add(0.4 + (1 - t), { renoRaw(targetId, "refinish", pick(rng, finishes)) })
		end
		local fronts = Ladder.options("item", "reface", placement.itemId)
		if #fronts > 0 then
			-- reupholstering a sofa or chair is a favourite cheap change
			local base = Catalog.byId[placement.itemId]
			local soft = base ~= nil and Ladder.upholstered(base)
			add(0.3 + (1 - t) + (if soft then 0.9 else 0), { renoRaw(targetId, "reface", pick(rng, fronts)) })
		end
		local newId = chooseReplacement(ctx, placement.itemId)
		if newId ~= nil then
			add((1 - t) ^ 2 * 1.8 + (if upgrade then 0.5 else 0), {
				{
					op = "replace",
					args = {
						targetId,
						newId,
						randomSwatch(ctx, newId),
						placement.cellX,
						placement.cellZ,
						placement.rot,
						placement.wall,
						placement.face,
						placement.surface,
						randomTop(ctx, newId),
					},
				},
			})
		end
		return weightedOrder(rng, entries)
	end

	local surface: Types.Surface? = nil
	for _, s in ctx.scratch:snapshot().surfaces do
		if s.id == targetId then
			surface = s
		end
	end
	if surface == nil then
		return {}
	end
	local kind = surface.kind
	add((1.5 * t + 0.3) * cheap, { renoRaw(targetId, "clean", nil) })
	if kind == "wall" then
		local paint = ctx.wallPaint
		if chance(rng, 0.15) then
			paint = pick(rng, ctx.paints)
		end
		add(1.5 * cheap, paintSeq(ctx, targetId, paint, surface.reno.paint))
	end
	if kind == "ceiling" then
		-- phase 6 decision 9: a repaint now and then (mostly white, the wall colour only
		-- sometimes), and the popcorn scrape (refinish smooth), more often in living rounds
		-- where the textured ceilings are
		if chance(rng, 0.5) then
			local paint = if chance(rng, 0.25) then ctx.wallPaint else lightestPaint(ctx)
			add(0.9 * cheap, paintSeq(ctx, targetId, paint, surface.reno.paint))
		end
		if
			startsTextured(ctx.zone, targetId)
			and Ladder.ceilingFinish(surface.reno, startLookOf(ctx.zone, targetId)) ~= "smooth"
		then
			add((if ctx.zone.zoneId == "living" then 2.2 else 0.7) * (0.6 + (1 - t)), {
				renoRaw(targetId, "refinish", "smooth"),
			})
		end
	end
	local isDeck = Ladder.isDeck(targetId)
	local finishes = Ladder.options(kind, "refinish", nil, nil, isDeck)
	if kind == "ceiling" then
		-- a bot never textures a ceiling with popcorn, and a refinish to what is there is no change
		local kept: { string } = {}
		local now = Ladder.ceilingFinish(surface.reno, startLookOf(ctx.zone, targetId))
		for _, f in finishes do
			if f ~= "popcorn" and f ~= now then
				table.insert(kept, f)
			end
		end
		finishes = kept
	end
	if #finishes > 0 then
		add(0.4 + (1 - t) * 1.5, { renoRaw(targetId, "refinish", pick(rng, finishes)) })
	end
	local swaps = Ladder.options(kind, "replace", nil, nil, isDeck)
	if #swaps > 0 then
		add((1 - t) ^ 2 * 1.5 + (if upgrade then 0.5 else 0), { renoRaw(targetId, "replace", pick(rng, swaps)) })
	end
	return weightedOrder(rng, entries)
end

local function fixesDone(snap: Types.Snapshot, ids: { string }): boolean
	for _, id in ids do
		for _, f in snap.fixes do
			if f.id == id and not f.done then
				return false
			end
		end
	end
	return true
end

-- Try candidates until one is accepted. Returns true when something was applied.
local function work(ctx: Ctx, targetId: string, upgrade: boolean, must: { string }): boolean
	local before = spentNow(ctx)
	local accept: (Types.Snapshot) -> boolean
	if #must > 0 then
		accept = function(snap)
			return fixesDone(snap, must)
		end
	else
		accept = function(snap)
			return snap.spent <= ctx.cap and (not upgrade or snap.spent > before)
		end
	end
	for _, seq in candidates(ctx, targetId, upgrade) do
		if attempt(ctx, seq, accept) then
			return true
		end
		-- a tinkered sequence may fail where its plain final action would not
		if #seq > 1 and (attempt(ctx, { seq[#seq] }, accept)) then
			return true
		end
	end
	return false
end

-- Placing purchases ------------------------------------------------------------------------

-- Wall spot for a footprint in one room. Where an item already stands against the wall, most tries
-- go right beside it (a run of cabinets reads as a kitchen); the rest fall anywhere along a wall.
-- A counter (base unit with a top) usually continues a run of counters with a gap of 0 to 0.1 m,
-- the spacing CounterJoin joins; the rest of the time it lands anywhere.
local function wallCandidate(
	ctx: Ctx,
	fp: Vec2,
	room: Types.RoomRect,
	itemId: string
): (number?, number?, number?, string?, ("a" | "b")?)
	local zone = ctx.scratch:zone()
	local rng = ctx.rng
	local faces: { Types.Wall } = {}
	for _, w in zone.walls do
		local fa, fb, fn = Grid.wallFace(zone, w.id, room.id)
		if fa ~= nil and fb ~= nil and fn ~= nil then
			table.insert(faces, w)
		end
	end
	if #faces == 0 then
		return nil, nil, nil, nil, nil
	end
	local wall = pick(rng, faces)
	local wallName, wallFace = wall.run or wall.id, wall.face
	local a, b, n = Grid.wallFace(zone, wall.id, room.id)
	if not a or not b or not n then
		return nil, nil, nil, nil, nil
	end
	local rot = Grid.facingRot(n)
	local alongX = n.x == 0 -- the wall runs along x
	local aA, aB = if alongX then a.x else a.z, if alongX then b.x else b.z
	local lo, hi = math.min(aA, aB) + fp.x / 2, math.max(aA, aB) - fp.x / 2
	if hi < lo then
		return nil, nil, nil, nil, nil
	end

	local info = CounterJoin.itemInfo(itemId)
	local counter = info ~= nil and info.top ~= nil
	local joinRun = counter and chance(rng, 0.7)
	local anchor: Types.Placement? = nil
	if joinRun or chance(rng, 0.7) then
		local near: { Types.Placement } = {}
		for _, pl in ctx.scratch:snapshot().placements do
			if pl.wall == wallName and pl.face == wallFace then
				local efp = Recipe.footprintOf(pl.itemId)
				local ctr = if efp then Grid.center(pl, efp, zone) else nil
				local there = if ctr then Grid.roomAt(zone, ctr) else nil
				local einfo = CounterJoin.itemInfo(pl.itemId)
				local isCounter = einfo ~= nil and einfo.top ~= nil and einfo.mount == "floor"
				if there ~= nil and there.id == room.id and (isCounter or not joinRun) then
					table.insert(near, pl)
				end
			end
		end
		if #near > 0 then
			anchor = pick(rng, near)
		end
	end

	local along = lo + rng:NextNumber() * (hi - lo)
	if anchor ~= nil then
		local efp = Recipe.footprintOf(anchor.itemId)
		local ctr = if efp then Grid.center(anchor, efp, zone) else nil
		if efp ~= nil and ctr ~= nil then
			local at = if alongX then ctr.x else ctr.z
			local side = if chance(rng, 0.5) then 1 else -1
			local gap = 0
			if joinRun and chance(rng, 0.5) then
				gap = rng:NextNumber() * 0.1
			end
			along = clamp(at + side * ((efp.x + fp.x) / 2 + gap), lo, hi)
		end
	end
	if alongX then
		local cx, cz = Grid.snap({ x = along, z = a.z - n.z * fp.z / 2 })
		return cx, cz, rot, wallName, wallFace
	end
	local cx, cz = Grid.snap({ x = a.x - n.x * fp.z / 2, z = along })
	return cx, cz, rot, wallName, wallFace
end

-- A spot for small decor: a random point on the top of a random placed item that has one,
-- fitted by the same pure rule the client ghost uses. Returns cellX, cellZ and the host id.
local function surfaceCandidate(
	ctx: Ctx,
	itemId: string,
	swatch: number,
	room: Types.RoomRect?
): (number?, number?, string?)
	local zoneNow = ctx.scratch:zone()
	local placements = ctx.scratch:snapshot().placements
	local hosts: { Types.Placement } = {}
	for _, pl in placements do
		local info = Recipe.mountInfo(pl.itemId)
		if
			info ~= nil
			and info.top ~= nil
			and (info.mount == "floor" or info.mount == "wall")
			and Scope.hasItem(zoneNow, pl)
		then
			table.insert(hosts, pl)
		end
	end
	if room ~= nil then
		-- prefer hosts standing in the room being furnished
		local inRoom: { Types.Placement } = {}
		for _, pl in hosts do
			local hf = Recipe.footprintOf(pl.itemId)
			local c = if hf then Grid.center(pl, hf, zoneNow) else nil
			local there = if c then Grid.roomAt(zoneNow, c) else nil
			if there ~= nil and there.id == room.id then
				table.insert(inRoom, pl)
			end
		end
		if #inRoom > 0 then
			hosts = inRoom
		end
	end
	if #hosts == 0 then
		return nil, nil, nil
	end
	local host = pick(ctx.rng, hosts)
	local info = Recipe.mountInfo(host.itemId) :: Types.MountInfo
	local hfp = Recipe.footprintOf(host.itemId)
	local top = info.top
	if hfp == nil or top == nil then
		return nil, nil, nil
	end
	local centre = Grid.topOf(zoneNow, host, hfp, info)
	if centre == nil then
		return nil, nil, nil
	end
	local l = { x = (ctx.rng:NextNumber() - 0.5) * top.sx, z = (ctx.rng:NextNumber() - 0.5) * top.sz }
	local o = Grid.rotate(l, host.rot)
	local decor: Types.Placement = { id = "bot", itemId = itemId, swatch = swatch, cellX = 0, cellZ = 0, rot = 0 }
	return PlaceMath.surfaceTarget(
		zoneNow,
		Recipe.footprintOf,
		Recipe.mountInfo,
		placements,
		decor,
		{ x = centre.x + o.x, z = centre.z + o.z }
	)
end

-- Hang a ceiling item in a room: a jittered point near the room's middle, then the cell
-- PlaceMath.ceilingTarget finds for it. The scratch house decides whether it is legal.
local function placeCeiling(
	ctx: Ctx,
	itemId: string,
	swatch: number,
	room: Types.RoomRect,
	info: Types.MountInfo
): boolean
	local fp = Recipe.footprintOf(itemId)
	if fp == nil then
		return false
	end
	if spentNow(ctx) + Budget.itemPrice(itemId) > ctx.cap then
		return false
	end
	local zone = ctx.scratch:zone()
	local clear = Grid.ceilingClearance(info)
	local function within(snap: Types.Snapshot): boolean
		return snap.spent <= ctx.cap
	end
	for _ = 1, 10 do
		local p = {
			x = room.min.x + room.size.x * (0.25 + 0.5 * ctx.rng:NextNumber()),
			z = room.min.z + room.size.z * (0.25 + 0.5 * ctx.rng:NextNumber()),
		}
		local cx, cz = PlaceMath.ceilingTarget(zone, p, fp, 0, clear)
		if cx ~= nil and cz ~= nil then
			local args = { itemId, swatch, cx, cz, 0, nil, nil, nil, nil }
			if attempt(ctx, { { op = "place", args = args } }, within) then
				ctx.bought += 1
				return true
			end
		end
	end
	return false
end

-- Ceiling items (start fixtures and bought lights alike) standing in a room.
local function ceilingItemsIn(ctx: Ctx, room: Types.RoomRect): { Types.Placement }
	local zone = ctx.scratch:zone()
	local out: { Types.Placement } = {}
	for _, pl in ctx.scratch:snapshot().placements do
		local info = Recipe.mountInfo(pl.itemId)
		if info ~= nil and info.mount == "ceiling" then
			local fp = Recipe.footprintOf(pl.itemId)
			local c = if fp then Grid.center(pl, fp, zone) else nil
			local there = if c then Grid.roomAt(zone, c) else nil
			if there ~= nil and there.id == room.id then
				table.insert(out, pl)
			end
		end
	end
	return out
end

-- A ceiling light for a scope room (phase 6 decision 9). At most one ceiling item per room: a
-- room with a start fixture gets it replaced, a room already holding a bought light is left be.
-- Baths and halls favour the flush and can lights.
local function addCeilingLight(ctx: Ctx): boolean
	local entries: { { w: number, v: string } } = {}
	for _, item in Catalog.items do
		if item.mount == "ceiling" and item.category == "light" and item.dated ~= true then
			table.insert(entries, { w = 1, v = item.id })
		end
	end
	local rooms = indoorRooms(ctx)
	if #entries == 0 or #rooms == 0 then
		return false
	end
	local room = pick(ctx.rng, rooms)
	if room.category == "bath" then
		for _, e in entries do
			if string.sub(e.v, 1, 6) == "flush_" or string.sub(e.v, 1, 4) == "can_" then
				e.w = 4
			end
		end
	end
	local itemId = weightedOrder(ctx.rng, entries)[1]
	local info = Recipe.mountInfo(itemId)
	if info == nil then
		return false
	end
	local existing = ceilingItemsIn(ctx, room)
	if #existing == 0 then
		return placeCeiling(ctx, itemId, randomSwatch(ctx, itemId), room, info)
	end
	local old = existing[1]
	if #existing > 1 or old.start ~= true then
		return false
	end
	-- the swap keeps the fixture's kind and size, as any replacement does
	itemId = chooseReplacement(ctx, old.itemId) or ""
	if itemId == "" then
		return false
	end
	local raw: Raw = {
		op = "replace",
		args = {
			old.id,
			itemId,
			randomSwatch(ctx, itemId),
			old.cellX,
			old.cellZ,
			old.rot,
			old.wall,
			old.face,
			old.surface,
		},
	}
	local ok = attempt(ctx, { raw }, function(snap)
		return snap.spent <= ctx.cap
	end)
	return ok
end

-- Buy one catalog item for a room. Decor goes on a surface, rugs lie on the floor, everything else
-- stands against a wall (wall items hang on it). The server (here the scratch house) decides where
-- it fits. Never free-standing in open floor, except rugs.
local function buy(ctx: Ctx): boolean
	local rooms = indoorRooms(ctx)
	if #rooms == 0 then
		return false
	end
	local room = pick(ctx.rng, rooms)
	local itemId = chooseForRoom(ctx, room)
	local fp = Recipe.footprintOf(itemId)
	if fp == nil then
		return false
	end
	if spentNow(ctx) + Budget.itemPrice(itemId) > ctx.cap then
		return false
	end
	local swatch = randomSwatch(ctx, itemId)
	local info = Recipe.mountInfo(itemId)
	local function within(snap: Types.Snapshot): boolean
		return snap.spent <= ctx.cap
	end
	if info ~= nil and info.mount == "surface" then
		for _ = 1, 12 do
			local cx, cz, host = surfaceCandidate(ctx, itemId, swatch, room)
			if cx ~= nil and cz ~= nil and host ~= nil then
				local args = { itemId, swatch, cx, cz, 0, nil, nil, host, nil }
				if attempt(ctx, { { op = "place", args = args } }, within) then
					ctx.bought += 1
					return true
				end
			end
		end
		return false
	end
	if info ~= nil and info.mount == "ceiling" then
		return placeCeiling(ctx, itemId, swatch, room, info)
	end
	if info ~= nil and info.mount == "rug" then
		for _ = 1, 12 do
			local mid = {
				x = room.min.x + room.size.x * (0.3 + 0.4 * ctx.rng:NextNumber()),
				z = room.min.z + room.size.z * (0.3 + 0.4 * ctx.rng:NextNumber()),
			}
			local cx, cz = Grid.snap(mid)
			local rot = if chance(ctx.rng, 0.5) then 0 else 6
			local args = { itemId, swatch, cx, cz, rot, nil, nil, nil, nil }
			if attempt(ctx, { { op = "place", args = args } }, within) then
				ctx.bought += 1
				return true
			end
		end
		return false
	end
	for _ = 1, 40 do
		local cx, cz, rot, wall, face = wallCandidate(ctx, fp, room, itemId)
		if cx ~= nil and cz ~= nil and rot ~= nil and wall ~= nil then
			local args = { itemId, swatch, cx, cz, rot, wall, face, nil, randomTop(ctx, itemId) }
			if attempt(ctx, { { op = "place", args = args } }, within) then
				ctx.bought += 1
				return true
			end
		end
	end
	return false
end

-- Patio items (phase 7). In a round whose scope holds an outdoor room (the kitchen scope's deck) a
-- bot places 0 to 2 items there: patio items, or floor plants flagged outdoor "also". Positions
-- are seeded cells inside the deck; the scratch house (Grid.check) decides what fits or overlaps.
local PATIO_COUNT_CHANCE = { 0.3, 0.45, 0.25 } -- 0, 1, 2 items

local function patioItems(): { string }
	local ids: { string } = {}
	for _, item in Catalog.items do
		if item.outdoor ~= nil and item.dated ~= true and (item.mount or "floor") == "floor" then
			table.insert(ids, item.id)
		end
	end
	return ids
end

local function deckRooms(ctx: Ctx): { Types.RoomRect }
	local decks: { Types.RoomRect } = {}
	for _, r in Scope.rooms(ctx.scratch:zone()) do
		if r.outdoor == true then
			table.insert(decks, r)
		end
	end
	return decks
end

local function buyPatio(ctx: Ctx)
	local decks = deckRooms(ctx)
	if #decks == 0 then
		return
	end
	local pool = patioItems()
	local roll = ctx.rng:NextNumber()
	local count = if roll < PATIO_COUNT_CHANCE[1]
		then 0
		elseif roll < PATIO_COUNT_CHANCE[1] + PATIO_COUNT_CHANCE[2] then 1
		else 2
	for _ = 1, count do
		local deck = pick(ctx.rng, decks)
		local itemId = pick(ctx.rng, pool)
		if spentNow(ctx) + Budget.itemPrice(itemId) > ctx.cap then
			continue
		end
		local swatch = randomSwatch(ctx, itemId)
		for _ = 1, 20 do
			local mid = {
				x = deck.min.x + deck.size.x * (0.1 + 0.8 * ctx.rng:NextNumber()),
				z = deck.min.z + deck.size.z * (0.15 + 0.7 * ctx.rng:NextNumber()),
			}
			local cx, cz = Grid.snap(mid)
			local rot = pick(ctx.rng, { 0, 6, 12, 18 })
			local args = { itemId, swatch, cx, cz, rot, nil, nil, nil, nil }
			if
				attempt(ctx, { { op = "place", args = args } }, function(snap: Types.Snapshot): boolean
					return snap.spent <= ctx.cap
				end)
			then
				ctx.bought += 1
				break
			end
		end
	end
end

-- Wall edits (phase 5 decision 15) -----------------------------------------------------------

-- The run an open plan removes, by scope: kitchen to dining, living to entry.
local OPEN_RUN: { [string]: string } = { kitchen = "w_dining_kitchen", living = "w_living_entry" }
local OPEN_CHANCE = 0.36 -- of kitchen and living rounds
local DOOR_CHANCE = 0.3
local DOOR_TRIES = 12

local function editRaw(action: string, ...: any): Raw
	return { op = "editWall", args = { action, ... } }
end

-- Remove one run. When an item stands on the run the bot takes it down first (a start item it
-- owns), like a person clearing the wall. Every step goes through HouseState on the scratch house.
local function openRun(ctx: Ctx, runId: string): boolean
	local cut = editRaw("remove", runId)
	local within = function(snap: Types.Snapshot): boolean
		return snap.spent <= ctx.cap
	end
	local ok, _, reason, id = attempt(ctx, { cut }, within)
	if ok then
		return true
	end
	if reason == "occupied" and id ~= nil then
		local clear: Raw = { op = "remove", args = { id } }
		local cleared = attempt(ctx, { clear, cut }, within)
		return cleared
	end
	return false
end

local function facesInScope(geo: HouseGeo.Geo, runId: string, scope: { [string]: boolean }): boolean
	for _, side in { "a", "b" } do
		local face = geo.graph.faces["wall_" .. runId .. "_" .. side]
		if face == nil or #face.rooms == 0 then
			return false
		end
		for _, room in face.rooms do
			if not scope[room] then
				return false
			end
		end
	end
	return true
end

-- Every (run, start cell) where a doorway could be cut on the scratch house's live geometry: the
-- run's faces are in scope, the six cells are plain wall and no doorway touches either end.
local function doorSpots(ctx: Ctx): { { run: string, at: number } }
	local out: { { run: string, at: number } } = {}
	local house = ctx.house
	local geo = ctx.scratch:geometry()
	local scope = if house ~= nil and ctx.zone.zoneId ~= nil then house.scopes[ctx.zone.zoneId] else nil
	if house == nil or geo == nil or scope == nil then
		return out
	end
	local inScope: { [string]: boolean } = {}
	for _, id in HouseGeo.scopeRooms(geo, scope.seeds) do
		inScope[id] = true
	end
	local map = geo.graph.map
	local width = WallEdit.DOOR_WIDTH
	for _, run in map.runs do
		if facesInScope(geo, run.id, inScope) then
			local len = CellMap.runLength(run)
			local function kind(i: number): string?
				if run.horizontal then
					return CellMap.kindAt(map, run.x0 + i, run.z0)
				end
				return CellMap.kindAt(map, run.x0, run.z0 + i)
			end
			-- walk the run keeping the length of the plain wall stretch ending at i
			local stretch = 0
			for i = 0, len - 1 do
				stretch = if kind(i) == "wall" then stretch + 1 else 0
				local at = i - width + 1
				if stretch >= width and at >= 1 and at + width <= len - 1 then
					if kind(at - 1) ~= "door" and kind(at + width) ~= "door" then
						table.insert(out, { run = run.id, at = at })
					end
				end
			end
		end
	end
	return out
end

-- Cut a six cell doorway into a random run at a random spot where one can go (faces in scope, six
-- plain wall cells, clear of other doorways). A few tries may still be refused (a crossing run,
-- an item, the budget) and cost nothing.
local function cutDoor(ctx: Ctx)
	local spots = doorSpots(ctx)
	if #spots == 0 then
		return
	end
	for _ = 1, DOOR_TRIES do
		local spot = pick(ctx.rng, spots)
		local raw = editRaw("door", spot.run, spot.at)
		if attempt(ctx, { raw }, function(snap)
			return snap.spent <= ctx.cap
		end) then
			return
		end
	end
end

-- Timing ---------------------------------------------------------------------------------------

local function schedule(plan: { Raw }, p: Personality, rng: Rng, renovateSeconds: number): { Action }
	local out: { Action } = {}
	local n = #plan
	if n == 0 then
		return out
	end
	local lastAt = math.max(0, renovateSeconds - LAST_GAP - 1)
	local first = math.min(FIRST_MIN + rng:NextNumber() * (FIRST_MAX - FIRST_MIN), lastAt)
	local span = (lastAt - first) * (0.5 + 0.5 * p.pace)
	local weights: { number } = { 0 }
	local sum = 0
	for i = 2, n do
		local w = if plan[i].quick then 0.1 + 0.1 * rng:NextNumber() else 0.3 - math.log(1 - rng:NextNumber() * 0.98)
		sum += w
		weights[i] = sum
	end
	local prev = 0
	for i, raw in plan do
		local at = first + (if sum > 0 then span * weights[i] / sum else 0)
		at = math.floor(math.max(prev, math.min(at, lastAt)) * 10) / 10
		prev = at
		table.insert(out, { at = at, op = raw.op, args = raw.args })
	end
	return out
end

-- Plan ---------------------------------------------------------------------------------------------

type Intent = { cat: string, run: () -> () }

local function newCtx(zone: ZoneDef, p: Personality, rng: Rng, roundBudget: number?): Ctx
	local budget = roundBudget or zone.budget or zone.reference
	-- thrifty bots stop near two thirds of the budget, lavish ones go a little over
	local target = budget * (1.1 - 0.45 * p.thrift) * (1 + (rng:NextNumber() * 0.1 - 0.05))
	local paints: { string } = {}
	for _, paint in Palette.paints.list do
		if paint.group == p.family then
			table.insert(paints, paint.id)
		end
	end
	if #paints == 0 then
		for _, paint in Palette.paints.list do
			table.insert(paints, paint.id)
		end
	end
	local house: Types.HouseDef? = nil
	if Zones.isScopeView(zone) then
		house = Zones.house
	end
	return {
		zone = zone,
		house = house,
		rng = rng,
		p = p,
		target = target,
		cap = math.min(target * OVERSHOOT, budget * MAX_OVER),
		scratch = HouseState.new(zone, zone, nil, house),
		accepted = {},
		paints = paints,
		wallPaint = pick(rng, paints),
		itemPaint = pick(rng, paints),
		bought = 0,
	}
end

-- Wall edits come first in a plan: the rest is planned on the geometry they leave.
local function wallPhase(ctx: Ctx)
	local openId = if ctx.zone.zoneId ~= nil then OPEN_RUN[ctx.zone.zoneId] else nil
	if ctx.house ~= nil and openId ~= nil and chance(ctx.rng, OPEN_CHANCE) then
		openRun(ctx, openId)
	end
	if ctx.house ~= nil and chance(ctx.rng, DOOR_CHANCE) then
		cutDoor(ctx)
	end
end

-- Only the wall edits a plan would start with (the first part of `plan`, same draws), for specs
-- that count how often bots open the plan or cut doorways. Their times differ from `plan`'s:
-- the schedule here spreads only these actions over the phase.
function BotPlanner.wallActions(
	zone: ZoneDef,
	p: Personality,
	rng: Rng,
	renovateSeconds: number,
	roundBudget: number?
): { Action }
	local ctx = newCtx(zone, p, rng, roundBudget)
	wallPhase(ctx)
	return schedule(ctx.accepted, p, rng, renovateSeconds)
end

-- `roundBudget` is the budget the round drew; without it the zone's own budget is used.
function BotPlanner.plan(
	zone: ZoneDef,
	p: Personality,
	rng: Rng,
	renovateSeconds: number,
	roundBudget: number?
): { Action }
	local ctx = newCtx(zone, p, rng, roundBudget)
	wallPhase(ctx)
	zone = ctx.scratch:zone()

	-- which required fixes this bot notices
	local mustByTarget: { [string]: { string } } = {}
	for _, fix in zone.fixes or {} do
		if chance(rng, clamp(0.1 + 1.1 * p.care, 0, 1)) then
			local list = mustByTarget[fix.target] or {}
			table.insert(list, fix.id)
			mustByTarget[fix.target] = list
		end
	end

	local intents: { Intent } = {}
	local function targetIntent(id: string, cat: string, touch: number)
		local must = mustByTarget[id]
		if must ~= nil then
			table.insert(intents, {
				cat = "fix",
				run = function()
					work(ctx, id, false, must)
				end,
			})
		elseif chance(rng, touch) then
			table.insert(intents, {
				cat = cat,
				run = function()
					if spentNow(ctx) < ctx.target then
						work(ctx, id, false, {})
					end
				end,
			})
		end
	end
	-- a scope view holds the whole house; bots only work on what their scope may touch
	for _, item in zone.startItems or {} do
		if Scope.hasItem(zone, item) and ctx.scratch:get(item.id) ~= nil then
			targetIntent(item.id, "item", 0.3 + 0.4 * (1 - p.thrift) + (if item.damage then 0.2 else 0))
		end
	end
	for _, s in zone.startSurfaces or {} do
		if Scope.hasSurface(zone, s.id) then
			targetIntent(s.id, "surface", if s.cond == "good" then 0.25 else 0.65)
		end
	end
	local lightChance = if zone.zoneId == "living" then 0.5 else 0.3
	if chance(rng, lightChance) then
		table.insert(intents, {
			cat = "buy",
			run = function()
				if spentNow(ctx) < ctx.cap then
					addCeilingLight(ctx)
				end
			end,
		})
	end
	for _ = 1, p.appetite do
		table.insert(intents, {
			cat = "buy",
			run = function()
				if spentNow(ctx) < ctx.cap then
					buy(ctx)
				end
			end,
		})
	end

	if #deckRooms(ctx) > 0 then
		table.insert(intents, {
			cat = "buy",
			run = function()
				buyPatio(ctx)
			end,
		})
	end

	local rank: { [string]: number } = {}
	for i, c in p.order do
		rank[c] = i
	end
	local keyed: { { key: number, intent: Intent } } = {}
	for _, intent in intents do
		local key: number = (rank[intent.cat] or 1) + rng:NextNumber() * 1.4
		table.insert(keyed, { key = key, intent = intent })
	end
	table.sort(keyed, function(a: { key: number, intent: Intent }, b: { key: number, intent: Intent })
		return a.key < b.key
	end)
	for _, k in keyed do
		k.intent.run()
	end

	-- top up toward the target with pricier work
	for _ = 1, 30 do
		if spentNow(ctx) >= ctx.target * 0.93 then
			break
		end
		if ctx.bought < math.max(p.appetite, 1) and chance(rng, 0.35) then
			buy(ctx)
		else
			local snap = ctx.scratch:snapshot()
			local live: { string } = {}
			for _, s in snap.surfaces do
				if Scope.hasSurface(zone, s.id) then
					table.insert(live, s.id)
				end
			end
			for _, pl in snap.placements do
				if Scope.hasItem(zone, pl) then
					table.insert(live, pl.id)
				end
			end
			if #live > 0 then
				work(ctx, pick(rng, live), true, {})
			end
		end
	end

	return schedule(ctx.accepted, p, rng, renovateSeconds)
end

function BotPlanner.run(state: HouseState.State, actions: { Action }, fromT: number, toT: number): number
	local done = 0
	for _, a in actions do
		if a.at >= fromT and a.at < toT then
			local res = (state :: any)[a.op](state, table.unpack(a.args, 1, MAX_ARGS))
			if res.ok then
				done += 1
			end
		end
	end
	return done
end

-- Probe kit (round autotest task 2) ---------------------------------------------------------
-- Narrow doors into the planner's candidate searches for RoundProbe, which builds a plan that
-- exercises every kind of action instead of a personality's taste. A kit owns one scratch house;
-- each call that changes it returns the actions it added (empty when nothing stuck). Nothing
-- here changes what `plan` draws.

export type Kit = {
	scratch: () -> HouseState.State,
	-- apply actions to the scratch house; all stick or none do
	apply: (seq: { Raw }) -> ({ Raw }, Types.Reason),
	-- hang a ceiling light, or swap a start fixture for one (one draw of the planner's own choice)
	ceilingLight: () -> { Raw },
	-- stand a floor item against a wall in some scope room
	placeFloor: (itemId: string) -> { Raw },
	-- every (run, start cell) where a doorway could be cut now
	doorSpots: () -> { { run: string, at: number } },
}

function BotPlanner.kit(zone: ZoneDef, rng: Rng, budget: number): Kit
	local ctx = newCtx(zone, BotPlanner.personality(rng), rng, budget)
	ctx.cap = budget * MAX_OVER
	local function delta(fn: () -> ()): { Raw }
		local before = #ctx.accepted
		fn()
		local out: { Raw } = {}
		for i = before + 1, #ctx.accepted do
			table.insert(out, ctx.accepted[i])
		end
		return out
	end
	local kit: Kit = {
		scratch = function()
			return ctx.scratch
		end,
		apply = function(seq)
			local before = #ctx.accepted
			local ok, _, reason = attempt(ctx, seq, nil)
			if not ok then
				return {}, reason
			end
			local out: { Raw } = {}
			for i = before + 1, #ctx.accepted do
				table.insert(out, ctx.accepted[i])
			end
			return out, "ok"
		end,
		ceilingLight = function()
			return delta(function()
				addCeilingLight(ctx)
			end)
		end,
		placeFloor = function(itemId)
			return delta(function()
				local fp = Recipe.footprintOf(itemId)
				local rooms = Scope.rooms(ctx.scratch:zone())
				if fp == nil or #rooms == 0 then
					return
				end
				local swatch = randomSwatch(ctx, itemId)
				for _ = 1, 40 do
					local room = pick(ctx.rng, rooms)
					local cx, cz, rot, wall, face = wallCandidate(ctx, fp, room, itemId)
					if cx ~= nil and cz ~= nil and rot ~= nil and wall ~= nil then
						local args = { itemId, swatch, cx, cz, rot, wall, face, nil, randomTop(ctx, itemId) }
						if attempt(ctx, { { op = "place", args = args } }, nil) then
							return
						end
					end
				end
			end)
		end,
		doorSpots = function()
			return doorSpots(ctx)
		end,
	}
	return kit
end

return BotPlanner
