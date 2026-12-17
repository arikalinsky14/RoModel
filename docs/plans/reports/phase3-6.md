# Phase 3 task 6: HouseService per round, keyed by slot

## Changed
- `src/server/house/HouseService.luau`: sessions keyed by slot (`{ [number]: Session }`) plus a
  player to slot map for remotes. New API: `attach(slot, plot, origin, player?)`, `detach(slot)`,
  `beginRound(slot, budget)`, `unlock(slot, endsAt)`, `unlockAll(endsAt)`, `lockAll()`,
  `state(slot)`, `snapshot(slot)`, `republish(slot)`. The old `onAssigned` is gone.
- Houses start locked. `beginRound` builds a fresh `HouseState` (TestZone content with the round
  budget, TestZoneSurprises), locks it, then publishes: the existing sync diff resets models
  (items bought last round are removed, start items restored) and surfaces are repainted. The
  diff now also rebuilds a model when its `damage` differs (new `damageEqual`), besides itemId,
  swatch and reno.
- Reasons: a locked house that never ran out of time returns `locked`; after expiry or
  `lockAll()` it returns `time_up` (phase 2 meaning). Tracked per session by `unlocked`,
  `timeUp`, `endsAt`. `unlock` creates a `RenovateTimer` from the round end time for the
  once-a-second expiry check, and sets the player's `RenovateEndsAt` attribute (humans only).
- Bots: `player = nil`; `push` only fires for a live human. Rate limiter still keyed by Player.
  Per-session `warned` table replaces the per-player one. PlayerRemoving detaches the slot.
- `src/server/Main.server.luau`: temporary wiring (comment "replaced by RoundService (phase 3
  task 8)"): adapts the current `PlotService.start` callback to attach, beginRound(TestZone.budget),
  unlock(now + renovateSeconds()). `renovateSeconds()` (Studio `RenovateSeconds` override) moved here.

## Outside the brief's file list
- `src/shared/house/HouseState.luau`: added `unlock()` (and its type entry); no way existed to
  reopen a state locked by `beginRound`. Spec `tests/shared/HouseState.spec.luau` gained one test.

## Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all checks pass.
No Lune spec is possible for HouseService (uses `game`, Instances, remotes); only the new
`HouseState.unlock` is covered by Lune.

## Studio checks for task 15
- Two fast rounds: after beginRound the house resets (bought items gone, reno'd start items and
  damage restored, walls and floors repainted), snapshot `locked = true`.
- Remotes in lobby and brief return `locked`; after the renovate end, `time_up`.
- A bot session (player nil) publishes without errors; `republish` shows its changes.
- Player leaving removes the models and slot; rejoining in the same slot attaches cleanly.
- Phase 2 solo behaviour still holds (8-minute timer from join, `RenovateSeconds` override).

## Concerns
- `locked` is also a HouseState reason for locked renovation tiers; the client may need to tell
  them apart (it reads the snapshot's `locked` flag, so likely fine).
- A client that joins its slot before `beginRound` runs sees an initial locked push, then a
  second push; harmless.
