# Task 44 report: flat cost per unfixed fix (F11)

## Changed
- `src/shared/Scoring.luau`: `Tuning.FixFactor = 0.9` replaced by `Tuning.FixCost = 0.10`. Each
  UnfixedFix line is now -round(base * M * FixCost), the same for every fix, clamped so the running
  total never goes below 0. Multipliers still stay inside `buildReceipt`.
- `tests/Scoring.spec.luau`: example, three-fix and grid tests updated; new tests for k = 0..4
  finals, equal rows, over and under budget with fixes, and a synthetic 12-fix floor at 0.
- `tests/shared/TodoModel.spec.luau`: new test that fixing any one fix drops the header by exactly
  that row and leaves the other rows unchanged.
- `src/shared/ui/TodoModel.luau`, `src/shared/reno/Budget.luau`, Budget spec: no change needed (they
  never read `FixFactor`; rows come from the receipt lines).

## Deviation from the brief (please confirm)
The brief says the last line absorbs rounding so that final = round(base * M * (1 - 0.1k)). That
conflicts with "fixing one fix leaves the other rows unchanged", because fixing the last fix would
change which row is last and so change its value. I made every line exactly equal (rounded once) and
let final = afterBudget - k * flat. Lines still sum to final. Final can differ from the exact formula
by at most about k/2 points (the grid test allows k). Example: 4.0 stars, on budget, k = 0..4 gives
800, 720, 640, 560, 480. If the exact-formula final is preferred, the row-stability test cannot hold.

## Grep for FixFactor
Only `src/shared/Scoring.luau` used it in code. Remaining mentions: `docs/plans/phase2.md` (Task 44 text,
describing the replacement) and `docs/plans/dryrun-scoring.md` line 83 (tuning list, historical).

## docs/design lines that now differ (not edited)
- `docs/design/roadmap-phase2.md` line 36: "each one costs 10%" (now 10 percent of the points after the
  budget step, flat, not compounding).
- `docs/design/roadmap-phase2.md` line 149: "Each one left undone costs 10% at results" (same).
- The 0.9^k compounding formula appears only in `Scoring.luau`'s old comment (updated) and the old test.

## Tests
`SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix`: all checks passed
(stylua, selene, sourcemap, luau-lsp, rojo build, unit tests).
