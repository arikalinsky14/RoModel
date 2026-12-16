# Phase 1, task 7: Placement service and server entry

Status: done. All checks pass (`bash scripts/check.sh --fix`), RateLimit spec has 6 cases.

## Changed
- `src/shared/net/RateLimit.luau`: token bucket per key, injected clock, `take(key)` and `forget(key)`.
- `tests/shared/RateLimit.spec.luau`: burst, refill, cap, key isolation, forget, backwards clock.
- `src/server/placement/PlacementService.luau`: `start(remotes)` binds the five OnServerInvoke handlers;
  `onAssigned(player, plot, origin)` creates the session and sends an empty snapshot.
- `src/server/Main.server.luau`: `Remotes.setupServer()`, `PlacementService.start(remotes)`, then
  `PlotService.start(PlacementService.onAssigned)`.

## Behaviour
- Handler order: pcall wrapper, rate limit ("rate_limited"), session lookup ("no_plot"), raw args to
  PlacementState. Unexpected error returns `{ ok = false, reason = "bad_args" }` and warns.
- After an ok result: models synced by diffing against a per-session id map (add, PivotTo on move or
  rotate, rebuild on itemId or swatch change, destroy removed), then `PlacementsChanged` to that player.
- Models are named by placement id, with attributes PlacementId, ItemId, Swatch, under the plot's Furniture folder.
- PlayerRemoving: session dropped, models destroyed, bucket forgotten (PlotService also destroys the plot).

## Concerns
- `PlotService.start` still calls `Remotes.setupServer()` itself; it is idempotent, so the second call is harmless.
- The rate-limit bucket is keyed by Player instance, one bucket shared by all five remotes.
- Not run in Studio (none connected); the model sync is untested beyond type check.
