# Phase 3 task 8: RoundService

## What changed
- New `src/server/round/RoundService.luau` (about 300 lines): builds the machine, ticks it on
  Heartbeat with `workspace:GetServerTimeNow()`, and handles each phase entry.
  - Lengths: `RoundTuning.lengths(fast)`, fast only when `RunService:IsStudio()` and
    `RoundFast == true`; Studio `RenovateSeconds` overrides renovate via
    `RenovateTimer.clampOverride`. Re-read at every lobby entry and each frame while the lobby waits.
  - brief: `RoundBrief.draw(TestZone.budget or 9000, Random.new())`, fresh `Ballots`, bots fill up
    to `MIN_HOUSES`, `beginRound(slot, budget)` for every attached slot, participants recorded.
  - renovate: `unlockAll(endsAt)`, bots get plans.
  - showcase: `lockAll`, `beginShowcase` over participants still attached (shuffle via
    `Random:NextInteger(1, n)`), bot votes scheduled.
  - results: rows from `Ballots.results(order, counted, houses)` using snapshots (spent, budget,
    unfixed) and PlotService names and bot flags. Houses that left are dropped from the order.
  - lobby (after results): bots removed, round data cleared.
  - Late humans: brief and renovate get `beginRound` (and `unlock` to the round end in renovate).
    Lobby, showcase and results arrivals are not participants (house stays locked, not in order).
  - Leaving: `Ballots:drop(slot)` and `drop(-UserId)`, limiter forgotten.
  - `Vote` remote: own limiter (capacity 20, 10 per second, same as HouseService), voter key is
    the slot with `ownSlot = slot` for a participant, otherwise `-UserId` and nil. Whole handler is
    in pcall and returns a `Result`.
  - `RoundState` broadcast on every phase change, house attach and detach, lobby human list change
    and lobby countdown start; `GetRound` returns the latest state.
- New `src/server/round/BotService.luau`: `fill`, `beginRenovate`, `step` (per second, runs
  `BotPlanner.run` then `republish` if anything succeeded), `scheduleVotes`, `castDue`, `onDetach`,
  `removeAll`. Bot votes are cast at their scheduled time between `unlockAt` and `endsAt - 0.5`
  (judged against the show slot at that scheduled time, so a frame hitch cannot drop one).
- `src/server/Main.server.luau`: temporary wiring replaced by `RoundService.onAttach/onDetach` and
  `RoundService.start(remotes)`. Unused requires removed.

## Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass (stylua,
selene, luau-lsp, rojo, Lune). No Lune spec for server files, as briefed. Vote validation (NaN, inf,
types, ranges) is tested through the pure `Ballots` spec (task 4); the remote only forwards to it.

## Notes
- Random is passed to BotPlanner and BotVoter with `:: any` because Luau does not accept
  `Random` for their `Rng` type (optional min/max params).
- The first-frame lobby state is built before any player joins, so `humans` starts as an empty array.
- A late human attaching in brief gets `beginRound` twice if brief start already saw its plot
  (harmless, fresh state both times).

## Studio checks for task 15
1. Fast round (`RoundFast = true`), solo: lobby to lobby twice; log shows one line per phase per
   round ("RoundService: round N phase"); 3 bots appear at brief and vanish after results.
2. Results payload on a client has 4 rows, in rank order, bots flagged.
3. `GetRound` from a late client returns the current phase; `RoundState` fires on join in lobby.
4. Bot houses visibly change during renovate (republish); no bot acts after the last 15 s.
5. Bot votes arrive during showcase: results show vote counts of 3 per house for a solo human who votes
   on all 3 bot houses (own ballot counted only if complete).
6. `Vote` rejections: before unlock (wrong_phase), own house (own_house), NaN and 2.5 (bad_args),
   spam (rate_limited), lobby vote (wrong_phase).
7. Player leaves mid-showcase: house skipped, absent from results, ballot dropped.
8. Join during renovate: fresh house, unlocked until the round end; join during showcase: locked.
9. `RenovateSeconds` override applies to the renovate length in fast mode.
