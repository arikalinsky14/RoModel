# Phase 3 task 4: Ballots and results (pure)

Files: src/shared/round/Ballots.luau, tests/shared/Ballots.spec.luau, this report. Scoring.luau is unchanged.

API: `Ballots.new()`, `:vote(voterKey, ownSlot, show, at, slot, stars) -> Reason`, `:drop(voterKey)`,
`:counted(order) -> Scoring.Ballots`, `Ballots.results(order, counted, houses) -> { ResultRow }`.
Voter key: owner = own slot, spectator = negative number (-UserId), ownSlot nil.

Check order (pinned in tests): finite-number types for slot, stars (also at, voterKey) -> stars integer 1..5
(all bad_args) -> wrong_phase (show nil, at < unlockAt, at >= endsAt) -> slot ~= show.slot (bad_args) -> own_house.
Re-vote replaces. Counted: ballot must rate every order slot except its own; ballots with nothing to rate are skipped;
only in-order ratings are passed on.

Results: rows for slots in order that have a houses entry. Stars shown rounded to one decimal; receipt uses the exact
adjusted value (no votes: 3.0). Rank by final desc, exact stars desc, lower spend, lower slot; ranks are 1..n with no shared ranks.
`votes` is computed in Ballots by re-applying the Scoring flat-voter rule (self votes dropped, 2+ equal ratings drops the voter);
no helper added to Scoring. If the flat rule in Scoring changes, update `voteCounts` too.

Checks: all pass. Concern: the worked-receipt test uses 17 voters to reach exactly 4.6 stars.
