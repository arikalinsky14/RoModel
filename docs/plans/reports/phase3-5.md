# Phase 3 task 5: bot planner and bot voter (pure)

Status: done.

## Files
- `src/shared/round/BotPlanner.luau` (new)
- `src/shared/round/BotVoter.luau` (new)
- `tests/shared/BotPlanner.spec.luau`, `tests/shared/BotVoter.spec.luau` (new)
- `docs/plans/reports/phase3-5.md` (this report)

## BotPlanner
- `personality(rng)`: thrift, care, paint family (a Palette group), appetite 0 to 3 (biased
  by thrift), tinker 0 to 2, accent flag, pace, and a work order (which kind of job first).
- `plan(zone, personality, rng, renovateSeconds)` plans by simulation on a scratch
  `HouseState.new(zone, zone)`. Each candidate is applied to the scratch house; a rejected or
  unwanted candidate is rolled back by replaying the accepted actions, so only ok actions are
  kept and the scratch counter (placement ids) always matches a fresh house. Replace actions
  reference the real ids this way.
- Spend target = budget x (1.35 - 0.7 x thrift) x (1 +/- 10%). Optional work stops at the
  target and may not push spend over 112% of it. After the main pass a top-up loop (pricier
  tiers, extra purchases up to appetite + 1) runs while spend is under 93% of target.
- Care decides which required fixes the bot notices (probability 0.1 + 1.1 x care, so care
  above about 0.82 finds all). A noticed fix is tried with candidate tiers in a thrift-weighted
  order until the fix status turns done (reface, refinish, clean, replace, remove or
  surface replace, depending on what works). Other work is optional and gated on spend.
- Colours: walls take one paint from the bot's family (15% a different family colour, so an
  accent), items one family paint. Tinkering bots try one or two family colours on a repaint
  and undo each (`undo` actions, `quick` gaps) before settling.
- Purchases: random catalog item and swatch, wall-flush cell on a random wall and room in 85%
  of tries, free cell otherwise, up to 30 tries, each checked by `HouseState.place`.
- Times: first action 8 to 30 s in, exponential-style gaps, quick gaps for undo pairs, the
  span uses 50 to 100% of the usable window by pace, nothing after `renovateSeconds - 16`.
- `run(state, actions, fromT, toT)` applies actions with `fromT <= at < toT`, counting oks.
- Content comes from `zone`, `Catalog`, `Palette`, `Ladder.options`; no ids are hard-coded.

## BotVoter
- `rate(snapshot, zone, rng)` per decision 10. Also exported: `changed`, `fixFraction`,
  `noise`, `starsFor(snapshot, zone, noise)`.
- `changed`: placements that are bought or have any reno field, plus start items that are gone
  (removed or replaced), plus surfaces with any reno field. A replace therefore counts twice
  (new item and missing start item).
- `ballot(snapshots, ownSlot, order, zone, rng)`: rates every slot in `order` except its own.
  Adds one per-ballot taste offset in [-0.4, 0.4] (not in the brief; makes some bots harsher
  or kinder across all houses). If 2 or more houses are rated and all stars match, the last
  house's noise is re-rolled up to 200 times, then a deterministic fallback moves it by one.
- A fixes list of length 0 counts as all fixes done. A missing snapshot rates as an empty house.

## Measured (50 seeds, seed x 7919 LCG, TestZone, 480 s)
- Success: 1006 of 1006 actions ok (100%), no errors.
- Spend: min $5,428 (60% of $9,000), max $12,044 (134%), mean $8,741.
- 66 undo actions across the 50 plans; all plans distinct; plan step counts 12 to 33.
- Whole Lune suite: 345 tests, about 1 s; the bot specs run in about 0.15 s.

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.

## Notes and concerns
- Plans assume the real house starts fresh with the same zone content (the server must build
  it with `HouseState.new(zone, {budget = ...})`; budget does not change ids or costs). If a
  bot house had history before the plan runs, ids could drift and actions would be skipped.
- A careless bot can still end up with fixes done by accident (a replaced or refinished
  target); that is realistic.
- With only 4 catalog items and one zone, purchases are all kitchen cabinets. More variety
  appears as the catalog grows.
- Surprises (hidden costs) are not in the scratch house, so real spend can differ from the
  plan's target after a surface replace reveals one.
