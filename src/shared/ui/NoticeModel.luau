--!strict
-- Pure logic for the surprise notice (phase 4 decision 15): headline and money text, the queue of
-- notices waiting to show, and once-per-round dedupe. No Roblox globals.
local Money = require("./Money")

export type Revealed = { id: string, target: string, cost: number, label: string?, good: boolean? }
export type Notice = { id: string, label: string, good: boolean, cost: number }
-- seen: ids already noticed this round. Queue lives in the UI store; this holds only the dedupe.
export type Feed = { seen: { [string]: boolean }, seeded: boolean }

local NoticeModel = {}

NoticeModel.SHOW_SECONDS = 5

function NoticeModel.new(): Feed
	return { seen = {}, seeded = false }
end

-- One line: "Good news: <label>!" or "Bad news: <label>!". A label that already ends in "!" or "."
-- is not doubled.
function NoticeModel.headline(n: Notice): string
	local label = string.gsub(n.label, "[%.!]+$", "")
	return (if n.good then "Good news: " else "Bad news: ") .. label .. "!"
end

-- Money change for the player: a saving reads "+$500", a cost "-$900". Cost is the surprise cost
-- (negative for a saving). Never a multiplier.
function NoticeModel.amount(n: Notice): string
	if n.cost < 0 then
		return "+" .. Money.format(-n.cost)
	elseif n.cost > 0 then
		return "-" .. Money.format(n.cost)
	end
	return Money.format(0)
end

-- Share of the draining bar left after `elapsed` seconds, 1 down to 0.
function NoticeModel.remaining(elapsed: number): number
	return math.clamp(1 - elapsed / NoticeModel.SHOW_SECONDS, 0, 1)
end

-- Marks the ids in this snapshot as seen without queueing them (the first snapshot of a session,
-- where a rejoin may already hold a reveal).
function NoticeModel.seed(feed: Feed, revealed: { Revealed })
	feed.seeded = true
	for _, r in revealed do
		feed.seen[r.id] = true
	end
end

-- Forget what was seen (a new round starts). The next snapshot is not a seed.
function NoticeModel.reset(feed: Feed)
	table.clear(feed.seen)
end

-- Notices for ids not seen yet, in snapshot order; marks them seen. An undo that drops a reveal
-- adds nothing here, and the same reveal coming back is already seen so it never shows twice.
-- Entries without a label or good flag are marked seen but skipped.
function NoticeModel.take(feed: Feed, revealed: { Revealed }): { Notice }
	local out: { Notice } = {}
	for _, r in revealed do
		if not feed.seen[r.id] then
			feed.seen[r.id] = true
			if r.label ~= nil and r.good ~= nil then
				table.insert(out, { id = r.id, label = r.label, good = r.good, cost = r.cost })
			end
		end
	end
	return out
end

-- Appends fresh notices behind the waiting ones (new table, inputs unchanged).
function NoticeModel.enqueue(queue: { Notice }, fresh: { Notice }): { Notice }
	local out: { Notice } = {}
	for _, n in queue do
		table.insert(out, n)
	end
	for _, n in fresh do
		table.insert(out, n)
	end
	return out
end

-- The queue without its first (shown) notice.
function NoticeModel.dismiss(queue: { Notice }): { Notice }
	local out: { Notice } = {}
	for i = 2, #queue do
		table.insert(out, queue[i])
	end
	return out
end

return NoticeModel
