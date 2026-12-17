# Phase 3 task 1: Round contracts

Status: done.

## Changed
- `src/shared/Types.luau`: added RoundPhase, BudgetTier, Brief, HouseRef, ShowSlot, ReceiptLineLite, ResultRow, RoundPublic; Reason gains `wrong_phase` and `own_house`.
- `src/shared/Remotes.luau`: RoundState (event), GetRound and Vote (functions) added to the type, name lists and docs comment; `setupServer` and `get` create and collect them.
- New `src/shared/round/RoundTuning.luau`: `normal` and `fast` length tables, `lengths(isFast)`, MIN_HOUSES 4, MAX_SLOTS 12, BOT_NAMES (8).
- New `tests/shared/RoundTuning.spec.luau`: pins every number, same keys in both tables, unique bot names, before < unlock < length.

## Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all checks passed.

## Notes
- Showcase offsets (before, unlock, per-house) live in the Lengths tables so fast mode (1/2/6) differs from normal (3/5/15) as decision 2 says.
- Remotes are not exercised under Lune (they use `game`); only checked by types and build.
