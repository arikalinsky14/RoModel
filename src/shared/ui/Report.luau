--!strict
-- Pure logic for the inspector report and the surprise reveal. No Roblox globals.

export type Revealed = { id: string, target: string, cost: number, label: string?, good: boolean? }
export type FixDef = { id: string, target: string, part: number?, icon: string }
export type FixStatus = { id: string, done: boolean }
export type Row = { id: string, icon: string, label: string, done: boolean }

local Report = {}

-- One word per fix id; an unknown id falls back to its icon name with a capital.
local LABELS: { [string]: string } = {
	door = "Door",
	top = "Countertop",
	floor = "Floor",
	stain = "Stain",
	sofa = "Sofa",
	crack = "Wall",
	carpet = "Carpet",
	entry = "Entry",
	tap = "Tap",
	mildew = "Mildew",
	towel = "Towel",
}

function Report.label(fix: FixDef): string
	local known = LABELS[fix.id]
	if known then
		return known
	end
	return string.upper(string.sub(fix.icon, 1, 1)) .. string.sub(fix.icon, 2)
end

-- One row per required fix in zone order; done comes from the snapshot status (missing = not done).
function Report.rows(defs: { FixDef }, statuses: { FixStatus }): { Row }
	local doneById: { [string]: boolean } = {}
	for _, s in statuses do
		doneById[s.id] = s.done
	end
	local out: { Row } = {}
	for _, def in defs do
		table.insert(out, { id = def.id, icon = def.icon, label = Report.label(def), done = doneById[def.id] == true })
	end
	return out
end

function Report.doneCount(rows: { Row }): number
	local n = 0
	for _, r in rows do
		if r.done then
			n += 1
		end
	end
	return n
end

-- Returns the revealed entries whose id is not in `seen` yet and marks them seen. A reveal that
-- leaves on undo and returns on redo is already seen, so it never plays twice in a session.
function Report.takeNew(seen: { [string]: boolean }, revealed: { Revealed }): { Revealed }
	local fresh: { Revealed } = {}
	for _, r in revealed do
		if not seen[r.id] then
			seen[r.id] = true
			table.insert(fresh, r)
		end
	end
	return fresh
end

return Report
