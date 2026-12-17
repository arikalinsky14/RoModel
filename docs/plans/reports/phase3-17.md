# Phase 3 task 17: Studio pass fixes

1. More button. More stays right of redo in the top-left cluster (`SafeEdges.gearLeft`). The overlap came
   from the timer pill being centred while the cluster, pushed right by Roblox's top bar, reached the
   centre. New `SafeEdges.timerCenterX(edges, pillW)` shifts the pill right just enough to clear the
   cluster plus a gap; `TopBar` uses it. New `SafeEdges.contentTop`: lobby and results now start below the
   top row. Spec: "More rect does not intersect timer rect or undo/redo rects" at 667x375 and 1920x1080
   (with and without a Roblox top bar), in `tests/shared/SafeEdges.spec.luau`.
2. `Main.server.luau` `setupSky()` finds or creates a `Sky` in Lighting and sets `CelestialBodiesShown = false`
   (existing textures kept).
3. `RoundService.castVote` returns `wrong_phase` when the phase is not showcase, before the participant check.
4. `VoteBar` key caps now hang centred just under each button (3 px gap), clear of the glyph.
5. `BotPlanner`: bots never emit `remove`; purchases are wall-only (free-standing path deleted), 70 percent
   of tries sit beside an existing wall item (same wall, adjacent along it); appetite raised to
   about 1 to 3; the buy intent runs while under the spend cap, not the target.
   Measured over 50 seeds (TestZone, 5 start items): success 1008/1008 actions, final items 6 min, 7
   median, 8 max (start 5), 50 of 50 bots add items, 2.02 added on average, spend $5,561 (62 percent)
   to $12,051 (134 percent) of $9,000, plans distinct (test requires 45 or more).
   New spec: no house below start item count, every bought item has `wall`, no removals.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes.

Concerns: not verified in Studio. The pill width used by the test (84) is an estimate; on a very narrow
screen the shifted pill could approach the budget bar on the right. Key caps now extend 19 px below the
vote buttons.
