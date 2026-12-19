# Phase 6 task D brief: alpha debug menu (Ari 2026-12-18 21:49 UTC)

Owner: luau-implementer. Review: reviewer (Opus; new remote, server authority). Report: docs/plans/reports/phase6-D.md.
Ari: "next build add a debug menu in settings for these alpha tests... so agents don't have to wait on timers".
Never use em dashes. Hard rule 3: no explanatory text; short labels are fine in a debug section.

1. **Who may use it** (server decides): `DebugAccess.allowed(player)` true when RunService:IsStudio(),
   or the player's UserId is in `src/shared/round/DebugTesters.luau` (a list, empty by default, Ari
   adds ids), or the player has rank >= 254 in group 558526997 (Load Bearing Games; cache the rank
   per player, pcall GetRankInGroup). Everyone else: the section is not rendered and the remote
   refuses `forbidden` (add the Reason if missing).
2. **Remote** `Debug(action: string, arg: any) -> Result` (RemoteFunction in Remotes FUNCTIONS).
   Actions: `skip` (end the current phase now: set the machine's end to now, next tick advances),
   `addTime` (arg seconds, integer 10..600: push the current phase end back), `setRenovate` (arg
   seconds 10..900: renovate length for the following rounds, like the RenovateSeconds attribute),
   `fast` (arg boolean: the RoundFast lengths on or off for following phases, all servers allowed
   only for permitted players). Reject wrong types, NaN and inf; test it (ArgCheck). Own rate
   limiter (2/s). Changes apply server wide and every client sees the new timer through the existing
   round state replication. Pure parts (argument checks, access rule with injected lookups,
   RoundMachine skip/addTime) in src/shared with Lune specs.
3. **UI**: the "..." More menu (src/client/ui/react/SettingsSheet.luau) gets a Debug section only
   when the server says the player is allowed (send a `debug` boolean in the player's settings or
   round snapshot): buttons Skip phase, +1 min, Renovate 2 min / 8 min, Fast rounds on/off. Touch
   first, small, theme tokens.
4. Agents' Studio passes can call the same remote from the MCP instead of waiting; note this in
   docs/engine-tests.md or a short docs/debug-menu.md.

Done when `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes; commit on
claude/project-thread-88zi52, do not push.
