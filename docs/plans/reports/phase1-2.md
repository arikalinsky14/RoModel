# Phase 1 task 2 report: Grid and footprint math

Status: done.

Added `src/shared/placement/Grid.luau` (pure, requires only Types and Units) and `tests/shared/Grid.spec.luau` (12 cases).

API as in the plan. `Grid.check` returns `(Reason, string?)`, the id only for "overlap". Order: unknown_item, out_of_bounds, overlap. Placements in the list with an unknown item are skipped. `validArgs` accepts `any` so servers can pass raw remote args; it rejects non-numbers, NaN, inf, non-integers.

Overlap uses SAT with a 1e-4 m tolerance, so touching edges are fine. Snap is `floor(v/GRID + 0.5)`, so exact half-cells round up.

Tests: all pass, `bash scripts/check.sh --fix` ends ALL CHECKS PASSED (15 tests).

Concerns: none.

Review round 1: check now returns bad_args for invalid cell, rot or non-string itemId; inBounds rejects NaN; comments and spec added (13 cases).
