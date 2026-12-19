--!strict
-- Pure rows for the info card (phase 2 task 20): one row per unfixed piece of a target, or none
-- when everything is good. The React card only renders this. No Roblox globals.

local Types = require("../Types")
local Budget = require("../reno/Budget")
local Catalog = require("../furniture/Catalog")
local Ladder = require("../reno/Ladder")
local Pieces = require("../furniture/Pieces")
local Recipe = require("../furniture/Recipe")

type Condition = Types.Condition

-- What the card shows: a target's pieces, or the condition that locks a belt button.
export type Info = { kind: "target", id: string } | { kind: "lock", tier: Types.Tier, cond: Condition }

-- pieceKind: "frame" | "door" | "handle" | "top" for items, "wall" or "floor" for surfaces.
export type Row = {
	part: number,
	pieceKind: string,
	cond: Condition,
	word: string,
	paintedOver: boolean,
	required: boolean,
}
export type Model = { good: boolean, rows: { Row } }

local InfoRows = {}

local WORDS: { [string]: string } = { worn = "Worn", damaged = "Damaged", broken = "Broken", good = "Good" }

-- One word per condition.
function InfoRows.word(cond: Condition): string
	return WORDS[cond] or "Good"
end

-- Icon name (Icons.luau) for a piece kind.
local PIECE_ICON: { [string]: string } = {
	frame = "frame",
	door = "cabinetDoor",
	handle = "handle",
	top = "counter",
	wall = "wall",
	floor = "floor",
}

function InfoRows.pieceIcon(pieceKind: string): string
	return PIECE_ICON[pieceKind] or "frame"
end

-- Piece kind per part index of an item after its front (same order as Ladder.effective).
local function itemKinds(itemId: string, reno: Types.Reno?): { string }
	local base = Catalog.byId[itemId]
	if base == nil then
		return {}
	end
	local item = base
	if reno ~= nil and reno.front ~= nil then
		item = Recipe.applyFront(base, reno.front) or base
	end
	local out: { string } = {}
	for _, part in item.parts do
		local def = Pieces.byId[part.piece]
		table.insert(out, if def ~= nil then def.kind else "frame")
	end
	return out
end

-- Undone required fixes for a target, keyed by part index.
local function requiredParts(
	zone: Types.ZoneDef,
	snapshot: Budget.SnapshotLike,
	targetId: string
): { [number]: boolean }
	local status: { [string]: boolean } = {}
	for _, s in Budget.fixStatus(zone, snapshot) do
		status[s.id] = s.done
	end
	local out: { [number]: boolean } = {}
	for _, fix in zone.fixes or {} do
		if Budget.baseId(fix.target) == Budget.baseId(targetId) and status[fix.id] == false then
			out[fix.part or 1] = true
		end
	end
	return out
end

-- Rows for an item id ("s3") or a surface id ("wall_K_W"). A piece is unfixed when its effective
-- condition is not good; a painted-over piece is still damaged, so it stays listed. An unknown
-- target gives the Good model.
function InfoRows.build(targetId: string, snapshot: Budget.SnapshotLike, zone: Types.ZoneDef): Model
	local rows: { Row } = {}
	local required = requiredParts(zone, snapshot, targetId)
	for _, p in snapshot.placements do
		if p.id == targetId then
			local kinds = itemKinds(p.itemId, p.reno)
			for _, st in Ladder.effective(p.itemId, p.damage, p.reno) do
				if st.cond ~= "good" then
					table.insert(rows, {
						part = st.part,
						pieceKind = kinds[st.part] or "frame",
						cond = st.cond,
						word = InfoRows.word(st.cond),
						paintedOver = st.paintedOver,
						required = required[st.part] == true,
					})
				end
			end
			return { good = #rows == 0, rows = rows }
		end
	end
	for _, s in snapshot.surfaces do
		if s.id == targetId then
			local cond, over = Ladder.surfaceEffective(s.cond, s.reno)
			if cond ~= "good" then
				table.insert(rows, {
					part = 1,
					pieceKind = s.kind,
					cond = cond,
					word = InfoRows.word(cond),
					paintedOver = over,
					required = required[1] == true,
				})
			end
			return { good = #rows == 0, rows = rows }
		end
	end
	return { good = true, rows = rows }
end

return InfoRows
