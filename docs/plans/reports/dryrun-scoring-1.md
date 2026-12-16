# Report: dryrun-scoring task 1

Changed: added `src/shared/Scoring.luau` (Tuning, contract types, adjustedStars,
adjustedStarsByHouse, overrun, budgetMultiplier; no requires), `tests/Scoring.spec.luau`,
and `lune` in `rokit.toml`.

Tests: `lune run tests/Scoring.spec.luau` exits 0. stylua, selene (luau std) and luau-lsp clean.

Judgement call: the flat-voter check runs after bad ballots (self, non-integer, out of
range) are dropped, so a voter left with one valid house counts. Not selene-checked tests/.
