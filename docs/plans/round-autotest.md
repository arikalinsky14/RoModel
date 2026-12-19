# Plan: automated full-round test

Asked 2026-12-19 (Ari approved the coordinator's list, item 4): "an automated full-round test: a bot
plays a whole round using the debug menu, which makes future Studio checks faster and cheaper."
Ari's standing rules: functional playtests are automated and run by Sonnet; Ari only checks taste.

Branch `claude/project-thread-kiiuc5`, cut from `claude/project-thread-88zi52` at 070a7f1. PR into
that branch, never push to it (other threads edit it).
Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.
Engine run: `python3 scripts/engine_test.py --filter FullRound`.

## What was found while planning

- Open Cloud Luau Execution servers step Heartbeat and real time (probe 2026-12-19: 90 beats and
  1.51 s of server time over `task.wait()` x30 plus `task.wait(1)`). So the real `RoundService` can
  run its own Heartbeat loop inside a task, with real time, within the 5 minute cap.
- Those servers have no players and place scripts do not run. Two things block a round there:
  the lobby waits for a human (`RoundMachine.tick(humans)`), and nothing boots the services.
- Remote callbacks (`OnServerInvoke`) cannot be read back, so a server test cannot call the
  remote handlers. The remote path (ArgCheck, limiter, `handle`) is covered by the Studio variant.

## Decisions

1. **Two layers.** (a) Engine test `FullRound.engine.luau`: the real server loop, real bots, a
   scripted house, every phase, on Roblox servers from a cloud session, no Studio. (b) Studio
   AutoPlay: a client autopilot that plays one round through the real remotes while a Sonnet
   Remote Control session watches output and takes screenshots. (a) runs on every change, (b)
   only when client work needs eyes.
2. **One boot.** `Main.server.luau`'s body moves to `src/server/Boot.luau` (`Boot.start(options?)`).
   Main calls `Boot.start()`; the engine test calls `Boot.start({ humans = ... })`. Same order, same
   services, so the test boots what players get. `SettingsService` and `PieceLoader` start too.
3. **Human count seam.** `Boot.start` takes `humans: (() -> number)?`, passed to
   `RoundService.start(remotes, { humans = ... })`. Default `#Players:GetPlayers()`. Server code only:
   no remote, no attribute, nothing a client can reach. The engine test passes `function() return 1 end`
   so the lobby counts down and bots fill to 4 houses (all 4 are bots: there are no players).
4. **Server debug entry.** `RoundService.debug(action, arg, who: string): Types.Result` runs the
   same `DebugArgs.parse` and the same effects as the Debug remote, minus the limiter and the access
   check, which stay in the remote handler. The remote handler calls it after its checks. Not
   reachable from clients (hard rule 1).
5. **Read-only state.** `RoundService.public(): Types.RoundPublic` returns the latest broadcast
   state, and `RoundService.participants(): { number }` the playing slots, sorted. For tests and
   logs only; no behavior change.
6. **A held house.** `BotService.hold(slot)`: a bot that keeps its seat and its votes but plans
   nothing, so the test drives its house. `beginRenovate` skips held slots; `removeAll` and
   `onDetach` clear the hold. The test drives it through `HouseService.state(slot)` then
   `HouseService.republish(slot)`, the exact path `BotService.applyPlans` uses.
7. **Probe plan.** New pure `src/shared/round/RoundProbe.luau`:
   `RoundProbe.plan(zone, budget, seed): { Step }` with
   `type Step = { kind: Kind, op: BotPlanner.Op, args: { any } }` and
   `type Kind = "paint" | "refinishFloor" | "itemTier" | "place" | "ceiling" | "ceilingLight" | "wallRemove" | "door" | "undo" | "redo" | "remove"`.
   Built on a scratch `HouseState` like `BotPlanner`: every step returned ok there, in order, so the
   same steps on a fresh house of that zone at that budget all succeed. A kind the zone cannot do
   (for example no removable wall in scope) is left out and named in `RoundProbe.missing(zone)`.
   `RoundProbe.check(snapshot, steps)` says which effects are visible in a snapshot (paint option,
   new placement id, ceiling tier, wall edit) and returns a list of problems (empty = fine).
   It may reuse BotPlanner logic by exporting narrow helpers (no behavior change, BotPlanner specs
   still pass).
8. **Engine round script** (fast lengths through `RoundService.debug("fast", true, ...)`):
   lobby: wait for 3 bot joins, then skip. Brief: assert brief and 4 participants, skip.
   Renovate: hold the lowest slot, apply the probe plan, every step ok; wait until other bots'
   plans exist (poll `BotService.planned()` up to 10 s), skip. Showcase: real time (4 x 6 s; bot
   votes are scheduled inside each house's window, so the showcase is never skipped). Results:
   assert, skip. Back in lobby: assert, end. Budget about 60 s.
9. **Pass criteria (engine).**
   - Phase order lobby, brief, renovate, showcase, results, lobby; round 1.
   - Lobby `humans` list grows to 3 bot names from `RoundTuning.BOT_NAMES`, all different.
   - Roofs: `RoofShown` false on every plot in renovate, true in the other phases.
   - Renovate: all houses unlocked; every probe step ok; the held plot's model shows them
     (a Furniture child with the placed `ItemId`, a ceiling light, the removed wall gone and the new
     doorway in the rebuilt Room, painted surface colour changed); `RoundProbe.check` finds no
     problems in the snapshot.
   - Showcase: `show` has 4 slots in a shuffled order with the tuned timings; every house locked;
     a `place` on the held house returns `locked` or `time_up`.
   - Results: 4 rows, ranks 1 to 4, every row has `votes >= 2` (3 other voters, bots may miss one),
     names match the lobby names, the held house's receipt spent equals its snapshot spent.
   - Lobby again: no bot plots left (`PlotService.botSlots()` empty, no bot plot models).
   - No `warn` from RoundService, HouseService, BotService, PlotService or ZoneSurprises during
     the run (LogService.MessageOut, MessageWarning, and MessageError).
   Each failure prints `FULLROUND FAIL <what>`; the end prints `FULLROUND phases=... steps=... votes=...`.
10. **Studio AutoPlay.** `src/client/dev/AutoPlay.luau`, started by `Main.client.luau`, active only
    when `RunService:IsStudio()` and Workspace attribute `AutoPlay == true` (off and unseen on live
    servers). It uses only real remotes: Debug (`fast`, `skip`), the house remotes with the same
    probe plan (`RoundProbe.plan` on the brief zone and budget, seed = round), Undo and Redo, Vote
    (5 stars to the first house it can vote on, 3 to the rest, never its own), and reads round state.
    It prints `AUTOPLAY <phase> ...` per phase and ends with `AUTOPLAY PASS` or
    `AUTOPLAY FAIL <reasons>`. It never touches UI (the UI reacts as for a real player), never
    shows text in game (hard rule 3).
11. **Runbook.** `docs/studio-autoplay.md`: what a Sonnet Remote Control session does, step by step,
    with the Studio MCP: set `AutoPlay` (and keep `RoundFast` off: the debug menu sets it), start
    play, screenshot at fixed points (lobby list, brief card, renovate after the plan, walk-through
    at eye level in two houses, voting stars, results), read output, stop play, write a report with
    the AUTOPLAY lines, warnings and the frame log. Expected wall time about 3 minutes.

## Tasks

### 1. Boot module and server seams
- Owner: luau-implementer. Review: reviewer (Opus; touches round authority and the Debug remote).
- Goal: decisions 2 to 6, no behavior change for players.
- Files: create `src/server/Boot.luau`; edit `src/server/Main.server.luau`,
  `src/server/round/RoundService.luau`, `src/server/round/BotService.luau`; `docs/debug-menu.md`
  (one line on `RoundService.debug`).
- Interfaces: `Boot.start(options: { humans: (() -> number)? }?)`;
  `RoundService.start(remotes, options: { humans: (() -> number)? }?)`;
  `RoundService.debug(action: any, arg: any, who: string): Types.Result`;
  `RoundService.public(): Types.RoundPublic`; `RoundService.participants(): { number }`;
  `BotService.hold(slot: number)`; `BotService.planned(): { number }` (slots with a plan ready).
- Done when: check.sh passes; Debug remote still refuses `forbidden` before parsing and still
  rate limits first; `RoundService.debug` refuses bad args the same way (`bad_args`).
- Tests: Lune cannot load server modules; the engine test (task 3) covers them. Keep DebugArgs
  and DebugAccess specs green.
- Report: `docs/plans/reports/round-autotest-1.md`.

### 2. RoundProbe
- Owner: luau-implementer. Review: sonnet-review (pure, no authority).
- Goal: decision 7.
- Files: create `src/shared/round/RoundProbe.luau`, `tests/shared/RoundProbe.spec.luau`; may edit
  `src/shared/round/BotPlanner.luau` (export helpers only).
- Done when: `lune run tests/run` passes and check.sh passes.
- Tests must cover: for every zone in `Zones.available()` and 3 seeds, every step succeeds in
  order on a fresh `HouseState` of that zone at the reference budget; the kinds produced plus
  `missing(zone)` equal the full Kind list; kitchen and living produce every kind; `check` returns
  no problems after the steps and names each kind when its step is left out; the plan is the same
  for the same seed; undo is immediately followed by redo of the same action.
- Report: `docs/plans/reports/round-autotest-2.md`.

### 3. FullRound engine spec
- Owner: luau-implementer (writes it), main (runs it live and fixes setup). Review: reviewer.
- Goal: decisions 8 and 9.
- Files: create `tests/engine/FullRound.engine.luau`; edit `docs/engine-tests.md` (a section on it).
- Done when: `python3 scripts/engine_test.py --filter FullRound` passes on Roblox servers, and the
  whole engine suite still passes.
- Report: `docs/plans/reports/round-autotest-3.md`.

### 4. Studio AutoPlay and runbook
- Owner: luau-implementer. Review: reviewer (client that drives server remotes; check it cannot
  run outside Studio).
- Goal: decisions 10 and 11.
- Files: create `src/client/dev/AutoPlay.luau`, `docs/studio-autoplay.md`; edit
  `src/client/Main.client.luau` (one start call).
- Done when: check.sh passes; the module returns early unless both gates hold.
- Report: `docs/plans/reports/round-autotest-4.md`.

### 5. First Studio AutoPlay run (needs-studio)
- Owner: a Sonnet Remote Control session on Ari's PC (environment `env_01911zS3qZrg1DWsFPLPJHBd`),
  one Studio session at a time: ask the coordinator for the slot.
- Goal: follow `docs/studio-autoplay.md` once; fix what fails in a cloud thread.
- Report: `docs/plans/reports/round-autotest-5.md` with screenshots in `docs/plans/reports/round-autotest-5/`.
