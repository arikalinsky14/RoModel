# Phase 6 task D: alpha debug menu

## Changed
- `src/shared/round/DebugAccess.luau` (pure rule, injected lookups, pcall on the rank), `DebugArgs.luau` (action and argument checks: exact action, whole numbers in range, no NaN, inf, fractions), `DebugTesters.luau` (empty list for Ari).
- `RoundMachine`: `skip()` and `addTime(seconds)`; both return false while a lobby waits for a human (endsAt 0).
- `src/server/round/DebugService.luau`: access with per player cached `GetRankInGroupAsync` (group 558526997, rank 254 or more; failed lookups not cached), sets player attribute `DebugAllowed` on join for the UI.
- `RoundService`: `Debug` remote handler (forbidden check first, own limiter 2/s, parse, apply). skip and addTime rebroadcast the round state; during renovate they also move the house deadlines (`HouseService.moveDeadline`, new, retimes unlocked houses and RenovateEndsAt, reopens a house that already timed out). `setRenovate` and `fast` are server wide overrides read by `currentLengths` (they win over the Studio attributes) and apply to following phases.
- `Remotes` (Debug RemoteFunction), `Types.Reason` gains `forbidden`.
- `SettingsSheet`: Debug section (Skip, +1 min, Reno 2m, Reno 8m, Fast on, Fast off) only when `DebugAllowed` is true; `Main.client.luau` wires `onDebug` to the remote. Sheet is now a vertical list: mode row, then debug rows.
- `tests/shared/DebugMenu.spec.luau`, `docs/debug-menu.md` (includes the Studio MCP call).
- Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes.

## Notes and concerns
- Not exercised in Studio or engine; UI layout unverified visually (button sizes derive from the belt size). Reviewer should look at remote auth and the HouseService deadline change.
- skip in the showcase or results ends the phase with the machine's normal advance; bots mid renovate are not told to hurry on skip.
- Debug is not behind the Studio-only guard by design: any permitted player can change timers for the whole server.

## Round 2
Folds the should-fixes from the ledger follow-ups.
- `RoundService.debugAction`: the limiter now runs before the access check (no rank lookup spam); `addTime` in the showcase returns `wrong_phase`; `setRenovate`, `fast` and `clear` are logged with the player name.
- New Debug action `clear` (`DebugArgs`) resets the `setRenovate` and `fast` overrides. They also reset when the last permitted player leaves (`DebugService.start` takes a callback with `anyAllowed`, which reads the `DebugAllowed` attribute).
- `debugLimiter:forget` on leave.
- `DebugService.rankOf` retries a failed `GetRankInGroupAsync` once; still not cached on failure.
- `DebugMenu.spec` covers `clear` args; `docs/debug-menu.md` updated.
- Not done: no Clear button in the settings sheet (the remote action exists; the menu layout was left alone). Not exercised in Studio.
