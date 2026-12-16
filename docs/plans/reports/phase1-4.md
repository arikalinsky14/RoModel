# Task 4: Placement state and undo history

Status: done (one open concern below).

Files: `src/server/placement/PlacementState.luau`, `tests/server/PlacementState.spec.luau`,
plus `.luaurc` (new, outside the brief list, see concern).

Behavior
- `PlacementState.new(room)` with methods place, move, remove, undo, redo, snapshot, get.
- Every parameter is typed `any` and checked: non-string ids, NaN, inf, fractional or
  out-of-range swatch, bad cell or rot all return `bad_args`. Order: type and grid args
  (bad_args), unknown item, swatch range (bad_args), then `Grid.check`.
- Result `id` is set for a successful place and for move/remove/undo/redo on an existing
  item (also on move overlap or out_of_bounds). It is nil for bad_args, not_found, and
  failed places.
- Ids come from a counter that only advances on a successful place, so ids are never reused.
- Move to the identical cell and rot returns ok without a history entry.
- History cap 100 on the undo stack; any new change clears redo. Undo and redo skip
  collision checks (decision 8). Snapshot and get return copies.

Tests: 11 cases in the new spec, including 19 bad place inputs and 7 bad move inputs.
`bash scripts/check.sh --fix`: ALL CHECKS PASSED (37 + 11 tests total).

Concern: server to shared requires. Under Rojo, `src/server` maps to ServerScriptService.Server
and `src/shared` to ReplicatedStorage.Shared, so `../../shared/...` fails in luau-lsp and would
fail in Studio. I added `.luaurc` with alias `shared = src/shared` and used `@shared/...`.
Lune and luau-lsp accept it. Whether Studio resolves the alias at runtime with Rojo is
unverified; tasks 7+ (server) will hit the same issue, so decide the convention before them.
