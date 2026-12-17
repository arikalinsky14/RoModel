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

## Round 2 (Opus review fixes)
Must-fix
1. `RoundService.enterResults` skips slots with `participants[slot]` unset; `castVote` returns
   `bad_args` for a non-number slot or a non-participant slot (a freed slot handed to a newcomer).
2. `HouseService.lockAll` sets `unlocked = false` and `timeUp = false`, so remotes outside renovate
   return `locked`. `time_up` only comes from `lockIfExpired` during renovate and persists until
   renovate ends (lockAll then resets it).

Should-fix
1. `Main.server.luau` starts `RoundService` before `PlotService`.
2. Spectator voter key is `-(MAX_SLOTS + abs(UserId))`, shared by vote and the PlayerRemoving drop.
3. `PlotService.addBot` pcalls the attach callback and on failure releases the plot and slot and
   returns nil. `BotService.fill` marks `isBot` right after `addBot` returns and `removeAll` also
   sweeps `PlotService.houses()` for bots. `enterBrief` runs `beginRound` per human slot under
   pcall, then fills bots and runs `beginRound` for each under pcall; only successes join
   `participants`.
4. `onAttach` broadcasts only for a human joining in brief or renovate, and neither `onAttach` nor
   `onDetach` broadcasts while a phase entry runs (`entering` flag); bot detaches never broadcast.
   Lobby joins broadcast once (PlayerAdded).
5. `BotService.step` republishes the house when `BotPlanner.run` throws.
6. Blind data: `RoundPublic.houses` is omitted in showcase and results; plot attributes
   `OwnerName`, `OwnerUserId` and `Bot` removed (nothing read them; only `Slot` remains).
   `PlotService` keeps names in its records for `houses()`.

Nits
- Removed unused `session.endsAt` from HouseService; fixed the stale TestZone comment.
- `enterResults` flushes due bot votes with `castDue` at the showcase end time before clearing.
- Studio lengths override is cached, so the lobby wait no longer clones every Heartbeat.
- `GetRound` is rate limited with the same limiter; a limited call returns nil (return type
  `RoundPublic?`; the comment in `src/shared/Remotes.luau` still says `RoundPublic`).

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` all pass.
