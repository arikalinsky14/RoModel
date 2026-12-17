# Phase 3 task 3: RoundBrief

Added `src/shared/round/RoundBrief.luau` and `tests/shared/RoundBrief.spec.luau`.

- `CLIENTS` (6) and `STYLES` (8) are ordered arrays of `{ id, text }` so index draws are stable.
- `TIER_WORD` maps tier to Tight, Standard, Generous.
- `draw(reference, rng)`: tier, jitter, client, first style, second style (drawn from the remaining styles, so always different). Rounds half up to $500; floor of $500 as a safety minimum.
- Tests cover thresholds, jitter extremes (7,000 / 9,000 / 12,000), half-up rounding, draw order, style distinctness, multiples of 500, no em dash.
