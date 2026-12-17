--!strict
local T = require("../T")
local NoticeModel = require("../../src/shared/ui/NoticeModel")

local mold = { id = "mold", target = "wall_K_W", cost = 900, label = "Mold behind the wall", good = false }
local wood = { id = "hardwood", target = "floor_kitchen", cost = -500, label = "Hardwood under the vinyl", good = true }

return function(t: T.Api)
	t.test("headline and amount", function()
		local m = NoticeModel.take(NoticeModel.new(), { mold })[1]
		t.eq(NoticeModel.headline(m), "Bad news: Mold behind the wall!")
		t.eq(NoticeModel.amount(m), "-$900")
		local w = NoticeModel.take(NoticeModel.new(), { wood })[1]
		t.eq(NoticeModel.headline(w), "Good news: Hardwood under the vinyl!")
		t.eq(NoticeModel.amount(w), "+$500")
		t.eq(NoticeModel.amount({ id = "x", label = "x", good = true, cost = 0 }), "$0")
		t.eq(NoticeModel.headline({ id = "x", label = "Leak!", good = false, cost = 1 }), "Bad news: Leak!")
	end)

	t.test("a reveal shows once, even when undone and redone", function()
		local feed = NoticeModel.new()
		t.eq(#NoticeModel.take(feed, { mold }), 1)
		t.eq(#NoticeModel.take(feed, {}), 0) -- undo
		t.eq(#NoticeModel.take(feed, { mold }), 0) -- redo
	end)

	t.test("two reveals queue in order and dismiss from the front", function()
		local feed = NoticeModel.new()
		local q = NoticeModel.enqueue({}, NoticeModel.take(feed, { mold }))
		q = NoticeModel.enqueue(q, NoticeModel.take(feed, { mold, wood }))
		t.eq(#q, 2)
		t.eq(q[1].id, "mold")
		q = NoticeModel.dismiss(q)
		t.eq(q[1].id, "hardwood")
		t.eq(#NoticeModel.dismiss(q), 0)
		t.eq(#NoticeModel.dismiss({}), 0)
	end)

	t.test("seed marks seen without queueing; reset allows the next round", function()
		local feed = NoticeModel.new()
		NoticeModel.seed(feed, { mold })
		t.ok(feed.seeded)
		t.eq(#NoticeModel.take(feed, { mold }), 0)
		NoticeModel.reset(feed)
		t.eq(#NoticeModel.take(feed, { mold }), 1)
	end)

	t.test("entries without label are skipped", function()
		local feed = NoticeModel.new()
		t.eq(#NoticeModel.take(feed, { { id = "a", target = "b", cost = 1 } }), 0)
	end)

	t.test("remaining drains from 1 to 0 over five seconds", function()
		t.near(NoticeModel.remaining(0), 1)
		t.near(NoticeModel.remaining(2.5), 0.5)
		t.eq(NoticeModel.remaining(9), 0)
	end)
end
