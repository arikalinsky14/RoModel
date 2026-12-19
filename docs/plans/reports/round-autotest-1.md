# Round autotest task 1: Boot module and server seams

Status: done. Base f47fa04.

## Changed
- `src/server/Boot.luau` (new): old Main body, same service start order, `Boot.start(options?)`
  asserts it runs once; passes `humans` to `RoundService.start`.
- `src/server/Main.server.luau`: `require("./Boot").start()`.
- `src/server/round/RoundService.luau`: `start(remotes, options?)` with injected `humans` provider
  (default `#Players:GetPlayers()`), used by tick, plannedHouses and trimLobbyBots. New
  `RoundService.debug(action, arg, who)` (parse + effects + logging); the remote handler keeps
  limiter, then `DebugService.allowed`, then calls it with `player.Name`. New `public()` and
  `participants()` (sorted).
- `src/server/round/BotService.luau`: `hold(slot)`, `planned()`; held slots get no plan in
  beginRenovate and still vote; holds cleared in removeAll and onDetach.
- `docs/debug-menu.md`: one line on `RoundService.debug`.

## Tests
check.sh (SKIP_ART=1, cloud selene config) all passed. No new Lune spec (server modules); engine
test (task 3) covers them.

## Concerns
None. Order of checks in the remote path is unchanged (rate_limited, forbidden, bad_args).
