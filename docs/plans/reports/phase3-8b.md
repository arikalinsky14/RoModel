# Phase 3 task 8b: bots pass as people, plan applied at renovate end

## Changed
- No live building. `BotService.step` and its Heartbeat call are gone. `BotService.applyPlans` runs
  at showcase entry before `HouseService.lockAll()`. It calls `BotPlanner.run(state, actions, -math.huge, math.huge)`
  under pcall per bot, then `HouseService.republish(slot)`. Plans are still generated at renovate start.
  `BotPlanner` is unchanged.
- The `bot` field is removed from `Types.HouseRef`, `Types.ResultRow`, `Ballots.HouseInfo` and the
  Ballots spec. `PlotService.botSlots()` is a new server-only list that `BotService.removeAll` uses.
  PlotService keeps its internal `bot` record flag.
- `RoundTuning.BOT_NAMES` now holds 12 usernames, and its spec checks 12 unique names.
- Lobby bots (`RoundService`): when the lobby `endsAt` becomes non-zero, bots are scheduled to fill up to
  `MIN_HOUSES`. Each joins at a random time between 15% and 85% of the countdown.
  `RoundPublic.humans` lists the players, then the bots that have joined.
  - A human joining in the lobby cancels scheduled bots first, then removes the latest joined bot.
  - If the countdown resets to 0, bots leave and the schedule is cleared.
  - At brief, `BotService.fill` tops up whatever is missing (fast mode). Lobby bots go through `beginRound` with
    everyone else.
  - One broadcast per list change, and all new paths are pcalled.
- `BotService` gained `addOne`, `removeOne` and `applyPlans`. Its `fill` now uses `addOne`.

## Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes: stylua, selene, luau-lsp,
rojo build and unit tests. The lobby scheduling lives in a server module, so it has no Lune spec.

## Studio checks (task 15)
1. Normal mode, one player: the lobby list starts with only you. Over the countdown, 3 names appear one at a
   time, between about 15% and 85% of the way through.
2. With the lobby at 3 houses (you, 2 bots), have a second player join. The list should show both humans, plus
   at most 2 bots, and never more than 4 names.
3. Fast mode (`workspace:SetAttribute("RoundFast", true)`): any bots missing at brief appear then. The brief
   has 4 houses.
4. Watch a bot house through renovate: it stays untouched. At showcase start it is fully built, with no
   half-finished state, and the before view still shows the start.
5. Inspect `RoundState` at showcase and results (remote spy or the client Store): no `bot` key anywhere.
6. After results, the bot plots are gone and the lobby list is empty of bots. The next round schedules new ones.
