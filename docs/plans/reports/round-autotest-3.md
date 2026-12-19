# Round autotest task 3: FullRound engine spec

Base ffc92d4. Files: `tests/engine/FullRound.engine.luau` (new), `docs/engine-tests.md` (new section).

## Result
- `python3 scripts/engine_test.py --filter FullRound`: passed (version 29).
- Final line: `FULLROUND phases=lobby>brief>renovate>showcase>results>lobby steps=11 votes=12 fails=0 time=27.7s`
  (task COMPLETE in 30 s; the whole run with upload about 40 s).
- Whole suite: `ENGINE TESTS: 138 passed, 0 failed`. check.sh passes.

## What it does
Boot.start with humans = 1 (0 at the end), fast on, lobby waits for 3 bot names, brief (hold the lowest
slot), renovate (addTime 60 so the 30 s fast lengths cannot lock the house mid plan, 11 probe steps with a
republish after each, then wait for 3 other plans, skip), real showcase, results, lobby again. A Heartbeat
watcher records the phase order. LogService warnings and errors from the five named services fail the run.

## Notes and concerns
1. The result row has points only, no `spent`. "Receipt spent equals snapshot spent" is checked through the
   budget line: its kind and percent must match `Scoring.overrun(snapshot.spent, budget)`, and the lines
   must add up to `final`. A budget line is absent when it rounds to 0 points, so then only the sum is checked.
2. Roofs are asserted per plot after bots exist; the first lobby check runs once 3 bots joined (no plots
   exist before that). The second lobby asserts no plots instead.
3. Showcase "place returns locked or time_up" calls `state:place` on the held house directly (no player, so no
   remote). It covers the state lock, not the remote's `lockIfExpired` path.
4. Paint is checked by Color or Material changing on the surface's parts; a paint that picked the start colour
   would false fail (the probe seed is the round number, 1, so it is stable).
5. The spec boots the game once per task (Boot asserts it); running a second spec that boots would fail.
