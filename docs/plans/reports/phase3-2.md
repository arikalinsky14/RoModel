# Phase 3 task 2: RoundMachine (pure)

Added `src/shared/round/RoundMachine.luau` and `tests/shared/RoundMachine.spec.luau`.

API: `new(tuning, now)`, `tick(humans) -> RoundPhase?`, `phase`, `endsAt`, `round`,
`setLengths(lengths)` (applies from the next phase that starts), `beginShowcase(slots,
shuffle) -> { ShowSlot }`, `currentShow(at)`.

Behaviour:
- Starts in lobby with round 0 and endsAt 0. The lobby waits (endsAt 0) with 0 humans and
  starts its countdown on the first tick with a human. Countdown start returns nil (no phase
  change). Back to waiting if humans hit 0 mid-countdown.
- One phase per tick. The round counter increments at brief. Brief, renovate, showcase and
  results run out even with 0 humans.
- Showcase: entering it sets endsAt = now (0 houses). The server must call `beginShowcase`
  right after tick returns "showcase"; it sets endsAt = start + houses x perHouse. Without it,
  the next tick returns "results". Shuffle is Fisher-Yates using `shuffle(i)` in [1, i]; input
  is not mutated. Show start is the now() of the tick that entered showcase.
- `currentShow(at)` returns the slot with startsAt <= at < endsAt, and nil outside showcase.
- After results, endsAt is 0 and the next tick with a human starts the lobby countdown.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` all pass
(12 new tests).

Concerns: none. `beginShowcase` outside showcase uses the last start time (0 initially); the
server should only call it right after "showcase".
