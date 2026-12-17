# Phase 3 plan: Round loop

Source: the alpha roadmap (Claude Doc "RoModel alpha roadmap", phase "Round loop", weeks 7
to 8) and the design doc sections "Core loop and round structure", "Houses, eras, required
fixes and surprises" (briefs and budget variety), "Voting and results" and "Budget and
scoring". Excerpts are in `docs/design/roadmap-phase3.md` (task 0, done while planning).

Branch: `claude/project-thread-88zi52` (cloud session name; stands in for `phase/phase3`).
Ledger: `docs/plans/phase3.ledger.md`. Reports: `docs/plans/reports/phase3-<n>.md`.
Checks after every task: `bash scripts/check.sh` (cloud sessions: `SELENE_CONFIG` pointing at
a config whose std declares the Roblox globals, and `SKIP_ART=1`; see the ledger header).

Goal: the sandbox becomes a game. A server runs rounds on a loop: a lobby countdown, a brief
card with the client, the style and a drawn budget, the 8-minute renovate that phase 2 built,
a showcase that tours every house (before, then after, with hold to compare) while everyone
rates the others 1 to 5 stars, then results: the ratings tick up live, the receipts print
from last place up, and the podium settles. Bots fill the round to at least four houses.
Two phase 2 leftovers land too. The phase ends with Gate B.

Roadmap lines for this phase:

- Lobby, brief reveal, renovate, showcase tour with a before and after toggle.
- Bots fill empty slots; blind star voting with fair averaging.
- Live rating reveal, then the points receipt from last place up.

Gate B (after this phase): friends ask for a second round without being prompted.

## Ari's answers (2026-12-17)

1. **Bots** (Ari picked option A on the card, 2026-12-17, adding: "with enough options and
   algorithmic random differences to allow for the illusion of real and intelligent AIs live
   in game"): bots build their houses from generated plans with wide random variety, work
   through them over the renovate phase like a live player, and vote with a noisy rule.
   (Decisions 9 and 10, amended.)
2. **More menu:** the gear became a "..." More menu in PR 10 (task 51); later sheets
   (purchases, leaderboard) go in it. Nothing to build here.

## Decisions made while planning

Phase 2 decisions still hold unless named here. Each is easy to change later; amend by number.

1. **Phase order and lengths** (seconds): `lobby` 30, `brief` 12, `renovate` 480, `showcase`
   15 per house, `results` 40 (act 1, stars, about 8; act 2, receipts, about 3 per house;
   then the podium). After results the loop returns to `lobby`. The lobby waits (no
   countdown) while no human is in the server. The design doc's walkthrough phase is folded
   into the brief: the brief card shows over a slow orbit of the player's own fresh house,
   and the to-do panel (phase 2) already lists the fixes.
2. **Studio fast mode.** In Studio only, a Workspace attribute `RoundFast = true` sets lobby
   5, brief 3, renovate 30 (or `RenovateSeconds` if set, phase 2 decision 16), showcase 6 per
   house with voting unlocking at 2 and the before view 1, results 12. Automated checks use it.
3. **Lobby** is a screen, not a place: a full-screen panel over a slow orbit of the player's
   own house, with the countdown and one name chip per human in the server. Saved builds and
   lobby voting on them are not in phase 3 (moved to phase 5 or later, with saving).
4. **One brief per round** from a list of client and style pairs in `RoundBrief` (pure).
   Budget: the zone's reference cost (`TestZone.budget`, $9,000) times the drawn tier's share
   (Tight 0.80 with chance 0.30, Standard 1.00 with 0.50, Generous 1.25 with 0.20), times
   (1 + jitter), jitter uniform in [-0.05, 0.05], rounded to the nearest $500 (half up). The
   card shows the client line, two style words, the tier word and the budget. No sentences
   (hard rule 3).
5. **House per round.** At brief start every participating slot gets a fresh `HouseState`
   from the zone and the round's budget; the house stays locked through the lobby and brief,
   unlocks at renovate start, and locks at renovate end. Undo history does not carry over.
   The round's renovate end time replaces phase 2's per-player timer (decision 16 there):
   one `RenovateEndsAt` for everyone, still written to each player's attribute.
6. **Who plays.** A human is in the round if they are in the server at brief start, or join
   during the brief or renovate (they get a fresh house and the time that is left). A human
   who joins during showcase or results watches; they may vote, but a ballot only counts if
   complete (decision 11), so a late joiner's usually does not. A human who leaves before
   results is dropped from results and their ballot is dropped. Their plot is removed at
   once (phase 1 behaviour), so a house that leaves mid-showcase is skipped.
7. **Slots.** Plot slots rise from 8 to 12 (x = slot * 400 studs, unchanged) so up to 8
   humans plus bots always fit. Slots are the round's house ids everywhere (ballots, results,
   showcase order), so bots and humans share one key type. `Scoring.Ballots` keys are slots.
8. **Streaming.** Every plot model is `Persistent` (all players), replacing phase 1's
   `PersistentPerPlayer` for the owner: the showcase tours every house and the before view
   reads other plots' rooms. A house is small (one zone, under 6 MeshParts per item), so 12
   persistent plots are cheap. `player.ReplicationFocus` stays the player's own floor.
9. **Bots** (Ari's answer 1). At brief start, if the round has fewer than `MIN_HOUSES = 4`
   houses, bots fill free slots up to 4. A bot gets a plot and a house like a player. Each
   bot draws a personality (thrift 0 to 1, care 0 to 1, a colour family, a furniture appetite
   0 to 3 items) and `BotPlanner` generates its own plan from the zone: which targets it
   touches, which tier and option for each, which fixes it makes (care decides how many of
   the required fixes it finds), which catalog items it buys and where they go, and the
   order. No two bots share a plan. During renovate the bot carries its plan out live: each
   action has a time, spread over the phase with random gaps (first between 8 and 30 s in,
   none in the last 15 s), and some bots try one or two colours and undo them before settling,
   as players do. Every action goes through `HouseState` methods, so it passes the same
   checks as a player's; a rejected action is skipped. Bots get names from a fixed list
   (`Hazel`, `Otis`, `Juno`, `Wren`, `Milo`, `Ivy`, `Theo`, `Nova`) and a bot glyph wherever
   names show. Bots never send remotes.
10. **Bot votes** (Ari's answer 1). Each bot rates every house but its own during the
    showcase, at a random moment after that house unlocks. Stars:
    `clamp(round(1.5 + 2.0 * fixesDone / fixesTotal + 1.5 * min(1, changed / 8) + noise), 1, 5)`,
    where `changed` counts placements and surfaces that differ from the start (bought,
    removed, replaced or with any `reno` field), and `noise` is uniform in [-0.75, 0.75]. A
    bot whose stars came out all equal re-rolls its last house's noise until they differ (so
    the flat-voter filter never drops it silently). Pure, in `BotVoter`, with the RNG passed in.
11. **Ballots.** A vote is `Vote(slot, stars)`. The server accepts it only during the
    showcase, for the house on show now, after that house's unlock time, when `slot` is not
    the voter's own house, and `stars` is an integer 1 to 5. Re-voting the current house
    replaces the earlier stars. At results a ballot counts only if it rates every house in the
    showcase order except the voter's own (blocks the rate-one-rival exploit from the dry-run
    ledger); then `Scoring.adjustedStarsByHouse` applies the flat-voter filter. A house with no
    counted votes gets `Scoring.Tuning.PriorStars` (3.0).
12. **Results.** Per house: adjusted stars, then `Scoring.buildReceipt(stars, spent, budget,
    unfixedIds)`. Rank by `final` descending; ties by adjusted stars, then by lower spend,
    then by slot. Rows carry the owner's display name and whether it is a bot. No rewards,
    XP or cash (progression is out of the alpha).
13. **Showcase.** Order is a random shuffle of the round's houses at showcase start. Each
    house: before view for 3 s, then after; voting unlocks at 5 s; 15 s total. The camera
    orbits the house's zone slowly from a fixed dollhouse pitch and the cutaway runs on that
    house. Hold-to-compare shows the before view while held (touch and mouse; keyboard `B`).
    Your own house shows a glyph instead of the star row. No names, no spend and no to-do
    during the showcase (blind voting). Blind in the data too (amended after the task 6 to 8 review): `RoundPublic.houses`
    is omitted during the showcase and plots carry no owner name; names reach clients only
    in results rows. A client learns only whether the house on show is its own (by slot).
14. **Before view** is client-only: a local clone of the toured plot's `Room` repainted with
    the start look (`Look.surface` with an empty `Reno`, `SurfacePainter`), plus the zone's
    start items built with `Assembler.build` at `World.placementCFrame` poses. While shown, the
    real `Room` and `Furniture` parts get `LocalTransparencyModifier = 1`. One clone at a time;
    built once per house and destroyed when the tour moves on.
15. **Results screen.** Act 1: one row per house (name, glyph for bots, star count ticking
    from 3.0 to its adjusted value over 6 s, rows reordering as values pass each other). Act
    2: from last place up, each row opens into its receipt lines (design points, budget line,
    one line per unfixed fix with its icon, final), 3 s each, then the podium (top 3 enlarged,
    1st in the accent colour). Points only, never multipliers (hard rule 2).
16. **Remotes.** New: `RoundState` (RemoteEvent, server to all clients: the full public round
    state on every change), `GetRound` (RemoteFunction, returns the same, for late joiners),
    `Vote` (RemoteFunction, returns `Result`). Vote is rate limited with the phase 2 limiter
    settings; reasons reuse `Types.Reason` plus `wrong_phase` and `own_house`.
17. **Client phases.** The renovate HUD (Hud and the React top bar, belt, to-do, info card,
    catalog) shows only in `renovate`. Leaving `renovate` cancels any placement or preview and
    deselects. The dollhouse camera and cutaway run on the player's own house in `lobby`
    (orbit), `brief` (orbit) and `renovate` (player control), and stop in `showcase` and
    `results` (tour camera, then a fixed results view of the player's own house).
18. **Phase 2 leftovers** (coordinator note): on phones the catalog button and tool belt sit
    about 44 px above the bottom edge; they move down to the bottom safe edge (cost labels move
    inside the button). On PC the open catalog covers the Ctrl Z / Ctrl Y labels; the undo and
    redo cluster moves to stay visible beside an open catalog.
19. **Not in phase 3:** saved builds and lobby voting, rewards, XP and cash, the good-eye
    bonus, the podium before/after card, analytics (phase 5), live bot renovation, private
    servers, party join, a lobby place or show set, overtime purchase.

## Shared contracts (fixed by task 1, quoted by later tasks)

```luau
-- src/shared/Types.luau (additions)
export type RoundPhase = "lobby" | "brief" | "renovate" | "showcase" | "results"
export type BudgetTier = "tight" | "standard" | "generous"
export type Brief = {
	client: string,        -- RoundBrief client id, e.g. "first_buyers"
	style: { string },     -- two RoundBrief style ids
	tier: BudgetTier,
	budget: number,        -- whole dollars, multiple of 500
}
export type HouseRef = { slot: number, name: string, bot: boolean }
export type ShowSlot = {
	slot: number,
	startsAt: number,      -- server time (workspace:GetServerTimeNow base)
	afterAt: number,       -- before view ends
	unlockAt: number,      -- voting opens
	endsAt: number,
}
export type ResultRow = {
	slot: number, name: string, bot: boolean,
	stars: number,          -- adjusted, one decimal
	votes: number,          -- counted votes
	receipt: { lines: { ReceiptLineLite }, final: number },
	rank: number,           -- 1 is best
}
export type ReceiptLineLite = {
	kind: "Design" | "OverBudget" | "UnderBudget" | "UnfixedFix",
	points: number, stars: number?, percent: number?, fixId: string?,
}
export type RoundPublic = {
	round: number,          -- counts up from 1
	phase: RoundPhase,
	endsAt: number,         -- server time; 0 while the lobby waits for a human
	brief: Brief?,          -- from brief onward
	houses: { HouseRef }?,  -- from brief onward, by slot ascending
	show: { ShowSlot }?,    -- showcase only, in tour order
	results: { ResultRow }?,-- results only, in rank order
	humans: { string }?,    -- lobby only: display names in the server
}
export type Reason = ... | "wrong_phase" | "own_house"   -- added

-- src/shared/Remotes.luau (additions)
-- RemoteEvent RoundState(state: RoundPublic)            server to clients
-- RemoteFunction GetRound() -> RoundPublic
-- RemoteFunction Vote(slot: number, stars: number) -> Result
-- Every table crossing a remote is an array or has only string keys (no sparse number keys).

-- Player attributes (server sets): PlotSlot, PlotOrigin, RoomId (phase 1), RenovateEndsAt
-- (now the round's, decision 5).
-- Workspace attributes, Studio only: RenovateSeconds (phase 2), RoundFast (decision 2).
```

Pure modules (Lune-testable, no `game` at load, relative string requires):
`src/shared/round/RoundMachine.luau`, `RoundBrief.luau`, `Ballots.luau`, `BotPlanner.luau`,
`BotVoter.luau`, `src/shared/ui/ResultsModel.luau`. Server modules: `src/server/round/RoundService.luau`,
`src/server/round/BotService.luau`. Client: `src/client/round/*`.

Instance conventions: plots keep phase 1 names (`Plot_<slot>`, `Room`, `Furniture`) and gain
attribute `Bot` (boolean); no owner name (decision 13). Bot plots have `OwnerUserId = 0`. Client
rays still use `Camera:ScreenPointToRay`; no new rays this phase.

### Lessons applied from the phase 2 retro

- The React HUD blanked in Studio once because it was never mounted before the Studio pass.
  Every UI task here adds a headless render spec where possible, and task 15's Studio pass
  mounts every screen in fast mode.
- Implementers commit work in progress before long steps (usage-limit restarts).
- "Already fixed" claims are grepped before re-review.
- Whole-branch Opus review at the end stays.

### Round phases and client modes

The client entry owns one HUD mode (phase 2 table, unchanged inside `renovate`) and one round
phase. Every brief that touches either keeps this table:

| From | Event | To |
|---|---|---|
| any | `RoundState` with a new phase | that phase |
| lobby | (none) | camera orbit, lobby screen; HUD hidden; house locked |
| brief | (none) | camera orbit, brief card; HUD hidden; house fresh and locked |
| renovate | enter | brief card closes, HUD shows, mode `idle`, camera under player control |
| renovate, any HUD mode | snapshot `locked` (time up) | HUD mode `locked` (phase 2) |
| renovate, placing or previewing | leave `renovate` | placement or preview cancelled, mode `idle`, HUD hidden |
| showcase | each `ShowSlot.startsAt` | tour camera on that house, before view on |
| showcase | `afterAt` | before view off |
| showcase | `unlockAt`, not own house | star row active (pulses once) |
| showcase | hold compare | before view on while held |
| results | enter | tour and before view end; results screen act 1, then act 2 |
| results | `endsAt` | lobby (server) |

## Tasks

Task 0 (main, done while planning): `docs/design/roadmap-phase3.md`.

### Task 1: Round contracts
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** add the phase 3 types, remotes and a round tuning table so every later task builds
  on fixed interfaces.
- **Files:** `src/shared/Types.luau`, `src/shared/Remotes.luau`, new
  `src/shared/round/RoundTuning.luau` (phase lengths for normal and fast mode from decisions 1
  and 2, `MIN_HOUSES = 4`, `MAX_SLOTS = 12`, bot names list, showcase offsets 3/5/15), and a
  spec `tests/shared/RoundTuning.spec.luau`.
- **Interfaces:** exactly the contracts above.
- **Done when:** types and remotes match the contracts; `Remotes.setupServer` creates the three
  new remotes; spec pins every tuning number; `bash scripts/check.sh` passes.
- **Tests must cover:** fast and normal tables differ only where decision 2 says; bot names are
  8 unique strings; showcase offsets satisfy before < unlock < length.
- **Report:** `docs/plans/reports/phase3-1.md`.

### Task 2: RoundMachine (pure)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** a pure state machine for phases and the showcase schedule, driven by an injected
  clock, so the server service only wires it.
- **Files:** `src/shared/round/RoundMachine.luau`, `tests/shared/RoundMachine.spec.luau`.
- **API:** `RoundMachine.new(tuning, now: () -> number)`, `:tick(humans: number) -> RoundPhase?`
  (returns the new phase when it changes), `:phase()`, `:endsAt()`, `:round()`,
  `:beginShowcase(slots: { number }, shuffle: (n: number) -> number) -> { ShowSlot }` (sets the
  showcase end from the house count), `:currentShow(at: number) -> ShowSlot?`.
- **Done when:** spec passes; `bash scripts/check.sh` passes.
- **Tests must cover:** lobby waits with 0 humans (endsAt 0) and starts its countdown when one
  joins; a human leaving during the lobby countdown with 0 left returns it to waiting; full
  cycle lobby to lobby; round counter increments at each brief; showcase length = houses x 15;
  `currentShow` at each boundary (startsAt, afterAt, unlockAt, endsAt exact values); a
  showcase with 1 house; fast mode lengths.
- **Report:** `docs/plans/reports/phase3-2.md`.

### Task 3: RoundBrief (pure)
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** the brief list and the budget draw (decision 4).
- **Files:** `src/shared/round/RoundBrief.luau`, `tests/shared/RoundBrief.spec.luau`.
- **API:** `RoundBrief.CLIENTS` (ids with a short display line each, e.g. `first_buyers` =
  "First-time buyers"; at least 5), `RoundBrief.STYLES` (ids with one display word each; at
  least 8), `RoundBrief.draw(reference: number, rng: { NextNumber: (self) -> number }) -> Brief`.
- **Done when:** spec passes; `bash scripts/check.sh` passes.
- **Tests must cover:** tier thresholds (rng 0.0, 0.2999, 0.30, 0.7999, 0.80, 0.9999); jitter at
  -0.05, 0 and +0.05 with $9,000 (Tight min 6,840 rounds to 7,000; Generous max 11,812.5 rounds
  to 12,000; Standard 9,000); rounding half up at exactly x250; two different style ids;
  budget always a positive multiple of 500; no display string contains an em dash.
- **Report:** `docs/plans/reports/phase3-3.md`.

### Task 4: Ballots and results (pure)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** vote validation, complete-ballot filter and result rows (decisions 11 and 12).
- **Files:** `src/shared/round/Ballots.luau`, `tests/shared/Ballots.spec.luau`.
- **API:** `Ballots.new()`, `:vote(voterSlot: number?, show: ShowSlot?, at: number, slot: any,
  stars: any) -> Reason` (`voterSlot` nil for a spectator), `:drop(voterSlot)`,
  `:counted(order: { number }) -> Scoring.Ballots` (complete ballots only),
  `Ballots.results(order, counted, houses: { [number]: { name, bot, spent, budget, unfixed } })
  -> { ResultRow }`.
- **Rules:** reject wrong types, NaN and inf (slot and stars); reject non-integers and values
  outside 1 to 5 (`bad_args`); `wrong_phase` when `show` is nil or `at < show.unlockAt` or
  `at >= show.endsAt`; `bad_args` when `slot ~= show.slot`; `own_house` when slot is the
  voter's; re-vote replaces. Spectators vote by a pseudo voter id that never equals a slot
  (use negative player-derived keys supplied by the caller; document it).
- **Done when:** spec passes; `bash scripts/check.sh` passes.
- **Tests must cover:** each reject path including NaN, inf, 2.5, 0, 6, strings; the dry-run
  exploit (one rival rated 1, others skipped: ballot not counted); flat voter ignored; voter
  whose own house is not in the order (spectator) must rate every house; a house with no
  counted votes gets 3.0; rank ties (final, then stars, then lower spend, then slot); the
  design doc worked receipt (4.6 stars, 20% over, one unfixed fix) round-trips through rows.
- **Report:** `docs/plans/reports/phase3-4.md`.

### Task 5: Bot planner and bot voter (pure)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** generated, varied bot plans with action times, and the bot rating rule
  (decisions 9 and 10).
- **Files:** `src/shared/round/BotPlanner.luau`, `src/shared/round/BotVoter.luau`,
  `tests/shared/BotPlanner.spec.luau`, `tests/shared/BotVoter.spec.luau`.
- **API:** `BotPlanner.personality(rng) -> Personality`; `BotPlanner.plan(zone, personality,
  rng, renovateSeconds) -> { Action }` where `Action = { at: number, op: "renovate" | "place"
  | "remove" | "replace" | "undo", args: { any } }` sorted by `at` (seconds from renovate
  start); `BotPlanner.run(state: HouseState.State, actions, fromT, toT) -> number` applies the
  actions with `fromT <= at < toT` and returns how many succeeded (rejections skipped).
  `BotVoter.rate(snapshot, zone, rng) -> number` and `BotVoter.ballot(snapshots by slot, own
  slot, order, zone, rng) -> { [number]: number }`.
- **Content:** read targets from the zone (`startItems`, `startSurfaces`, `fixes`) and options
  from `Catalog`, `Palette` and `Ladder`, never hard-coded ids, so new zones and items work.
  Thrift and care steer tiers (thrifty bots clean and repaint, careful ones fix every required
  fix, lavish ones replace and buy). Purchases are placed at cells that `Grid.check` accepts
  (try random cells, back to a wall when the item prefers it, give up after a few tries).
- **Done when:** specs pass; `bash scripts/check.sh` passes.
- **Tests must cover:** for 50 seeds on a fresh `HouseState.new(TestZone, TestZone)`, running
  the whole plan leaves no error and at least 80% of actions succeed; spend over those seeds
  spans from under 80% to over 115% of $9,000; at least 45 of 50 plans differ (as action
  lists); actions are sorted, the first at 8 to 30 s and none after renovateSeconds - 15;
  `run` with split windows gives the same final snapshot as one window; `rate` bounds (all
  fixes plus 8 changes with noise +0.75 caps at 5; nothing done with noise -0.75 floors at 1);
  `ballot` never rates its own slot, rates every other slot, and is never flat when it rates
  2 or more houses.
- **Report:** `docs/plans/reports/phase3-5.md`.

### Task 6: HouseService per round, keyed by slot
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** sessions keyed by plot slot (humans and bots), reset per round, locked outside
  renovate (decision 5).
- **Files:** `src/server/house/HouseService.luau`, `src/server/Main.server.luau` (wiring only).
- **API (new):** `HouseService.attach(slot, plot, origin, player: Player?)`,
  `HouseService.detach(slot)`, `HouseService.beginRound(slot, budget)` (fresh state, locked,
  synced, pushed), `HouseService.unlockAll(endsAt)` (sets each player's `RenovateEndsAt`),
  `HouseService.lockAll()`, `HouseService.state(slot) -> HouseState.State?`,
  `HouseService.snapshot(slot) -> Snapshot?`, `HouseService.republish(slot)` (sync models after
  a bot plan). Remotes resolve player to slot through the attach map; an unknown player gets
  `no_plot`; a locked house returns `time_up` while in renovate and `locked` otherwise (keep the
  phase 2 meaning of `time_up` for the client). The per-player timer and `RenovateSeconds`
  read move to RoundService (task 8); keep `RenovateTimer` for the expiry check with the
  round's end time.
- **Done when:** `bash scripts/check.sh` passes; a Studio check (collected for task 15): two
  rounds in fast mode, the house resets between them, remotes fail with `locked` in lobby.
- **Report:** `docs/plans/reports/phase3-6.md`.

### Task 7: PlotService for rounds and bots
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** 12 slots, persistent plots, bot plots, owner attributes (decisions 7 and 8).
- **Files:** `src/server/plots/PlotService.luau`.
- **API:** `PlotService.start(remotes, onAttach: (slot, plot, origin, player?) -> (),
  onDetach: (slot) -> ())`, `PlotService.addBot(name) -> number?` (slot), `PlotService.removeBot(slot)`,
  `PlotService.slotOf(player) -> number?`, `PlotService.houses() -> { HouseRef }` (slot
  ascending). Plots get `Bot`, `OwnerName` and `OwnerUserId` (0 for bots) and
  `ModelStreamingMode.Persistent`. Players keep their slot for the whole session.
- **Done when:** `bash scripts/check.sh` passes; Studio check (task 15): a bot plot appears in
  a second slot and is visible from the first player's client when streamed far away.
- **Report:** `docs/plans/reports/phase3-7.md`.

### Task 8: RoundService
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** run the loop on the server: machine ticks, brief draw, bots, house resets, renovate
  unlock and lock, bot plans at renovate end, showcase schedule, votes (human and bot), results,
  broadcast.
- **Files:** new `src/server/round/RoundService.luau`, new `src/server/round/BotService.luau`
  (bot slots, personality and plan at renovate start, `BotPlanner.run` each
  second on `HouseService.state(slot)` then `republish` when something changed, bot vote
  timers), `src/server/Main.server.luau`.
- **Interfaces:** tasks 1 to 7. `RoundState` fires on every phase change and on lobby humans
  change; `GetRound` returns the last state. `Vote` uses `Ballots:vote` with the current
  `ShowSlot` and `workspace:GetServerTimeNow()`. Fast mode reads `RoundFast` only when
  `RunService:IsStudio()`. Bots are removed at results end. Reject wrong types, NaN and inf in
  `Vote`; test it through the pure module and say so in the report.
- **Done when:** `bash scripts/check.sh` passes; Studio check (task 15): a solo fast round runs
  lobby to lobby twice with 3 bots, the output log shows each phase once per round, and a
  results payload has 4 rows.
- **Report:** `docs/plans/reports/phase3-8.md`.

### Task 9: Client round controller and HUD gating
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** the client follows the round phase per the phase table: HUD shows only in
  renovate, leaving renovate cancels and deselects, camera and cutaway hand over to later
  screens.
- **Files:** new `src/client/round/RoundClient.luau` (subscribes to `RoundState`, calls
  `GetRound` once at start, exposes `phase()`, `state()`, `onChanged`), `src/client/ui/UiStore.luau`
  (add `round: RoundPublic?`), `src/client/ui/Hud.luau` (`setVisible`), the React panels that
  must hide outside renovate, `src/client/Main.client.luau` (wiring), and
  `src/client/camera/DollhouseCamera.luau` (an `orbit(on: boolean)` idle spin for lobby and brief).
- **Done when:** `bash scripts/check.sh` passes; Studio checks (task 15) per the table rows.
- **Report:** `docs/plans/reports/phase3-9.md`.

### Task 10: Lobby screen and brief card
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** React lobby screen (countdown, name chips) and brief card (client line, two style
  words, tier word, budget, countdown), using theme tokens and safe edges.
- **Files:** new `src/client/ui/react/LobbyScreen.luau`, `src/client/ui/react/BriefCard.luau`,
  `src/client/Main.client.luau` (mount only).
- **Done when:** `bash scripts/check.sh` passes; Studio screenshots at 667x375 and 1920x1080 in
  both themes (task 15). No sentence anywhere (hard rule 3).
- **Report:** `docs/plans/reports/phase3-10.md`.

### Task 11: Showcase tour camera and before view
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** tour camera per house and the client-only before view with hold to compare
  (decisions 13 and 14).
- **Files:** new `src/client/round/TourCamera.luau`, `src/client/round/BeforeView.luau`,
  `src/client/Main.client.luau` (wiring), `src/client/input/InputActions.luau` (B key).
- **Done when:** `bash scripts/check.sh` passes; Studio check (task 15): before view appears
  for each house then clears; hold compare toggles it; real parts restore after the showcase.
- **Report:** `docs/plans/reports/phase3-11.md`.

### Task 12: Showcase vote bar
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** bottom bar with five 44 pt star buttons (touch first, keys 1 to 5), the compare
  button, and one dot per house showing the tour position. The star row is dimmed until
  unlock, pulses once at unlock, and shows the player's pick; own house shows a house glyph.
  Sends `Vote` and shakes on a failed result.
- **Files:** new `src/client/ui/react/VoteBar.luau`, `src/client/Main.client.luau` (mount),
  `src/client/ui/Icons.luau` (star, compare and bot glyphs if missing).
- **Done when:** `bash scripts/check.sh` passes; Studio screenshots (task 15).
- **Report:** `docs/plans/reports/phase3-12.md`.

### Task 13: Results screen
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** two-act results (decision 15) with a pure view model for the timing and order.
- **Files:** new `src/shared/ui/ResultsModel.luau` (pure: given rows and elapsed time, returns
  each row's shown stars, order, opened receipt lines and podium state),
  `tests/shared/ResultsModel.spec.luau`, new `src/client/ui/react/ResultsScreen.luau`,
  `src/client/Main.client.luau` (mount).
- **Done when:** spec passes (tick timing ends exactly at the adjusted value, reorder happens
  when values cross, receipts open last place first, lines sum to final); `bash scripts/check.sh`
  passes; Studio screenshots (task 15).
- **Report:** `docs/plans/reports/phase3-13.md`.

### Task 14: Phase 2 leftovers
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** decision 18: phone catalog button and belt sit on the bottom safe edge; on PC the
  open catalog never covers the undo and redo key labels.
- **Files:** `src/shared/ui/HudLayout.luau` (+ spec), `src/client/ui/Hud.luau`,
  `src/client/ui/react/ToolBelt.luau`.
- **Done when:** HudLayout spec pins the new bottom offsets at 667x375 and 1920x1080;
  `bash scripts/check.sh` passes; Studio screenshots (task 15).
- **Report:** `docs/plans/reports/phase3-14.md`.

### Task 15: Studio functional pass (automated, Sonnet, Ari's PC)
- **Owner:** a Sonnet Remote Control session on Ari's PC in `C:\Users\arika\Documents\GitHub\RoModel`
  with the Studio MCP. **Review:** controller reads the report.
- **Goal:** run every collected Studio check in fast mode: two full solo rounds with bots,
  each phase table row, votes (own house rejected, early vote rejected, re-vote), before view
  and compare, results acts, HUD hidden outside renovate, screenshots of each screen at
  667x375 and 1920x1080 in both themes. Report fails with screenshots; fixes become tasks 16+.
- **Report:** `docs/plans/reports/phase3-15.md` plus screenshots in `docs/plans/reports/phase3-15/`.

### Task 16 (needs-ari): Gate B playtest
- Ari publishes over the phone test copy and plays a normal-length round with friends (or
  solo with bots) on phone and PC. Taste notes go to `docs/plans/reports/phase3-16.md`.
- **Gate B question:** did friends ask for a second round without being prompted?
