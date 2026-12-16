# Dry run: budget scoring and points receipt

Pre-dev step 2. One feature, planned by Opus, built by `luau-implementer`, checked by
`checker`, reviewed by `reviewer`. Pure math in `src/shared/`, so no Studio work is
needed and the run tests the agent loop alone.

Source: design doc, sections "Budget and scoring", "What players see: points, never
multipliers" and "Voting and results".

## The rules being built (from the design doc)

- Adjusted stars: `Vadj = (3 * 3.0 + sum of stars) / (3 + number of votes)`.
- A voter who gives every house the same rating is ignored for that round.
- Overrun: `r = (spent - budget) / budget`.
- Budget multiplier:
  - `r < 0`: `M = 1 + min(0.05, 0.25 * |r|)`
  - `r >= 0`: `M = 0.85 ^ (max(0, r - 0.05) / 0.10)`
- Required fixes: `k` undone, each costs 10%: factor `0.9 ^ k`.
- Final score = `Vadj * M(r) * 0.9^k`, shown as points: 200 per star.
- Receipt, fixed order: design points, then budget line, then each required-fix line.
  Lines always add up to the final score.
- Worked example (must reproduce exactly): 4.6 stars, 20% over, one leak left unfixed:
  Design 920, Over budget by 20% -199, Leak left unfixed -72, Final 649.
  20% under on a 920 design is +46.
- Budget bar: sage below 90% of budget, amber from 90% to 105%, brick above 105%.
- The 0.85 rate, the 5% grace, the 10% fix cost and the prior (3 votes at 3.0) are
  tuning values: keep them as named constants in one table.

## Decisions made for this plan (small, Ari can overrule)

1. **One module.** Everything lives in `src/shared/Scoring.luau` with no requires, so the
   same file runs in Roblox and under Lune for tests.
2. **Rounding.** Exact values are kept until the end. Each receipt line is the
   difference between rounded running totals, so the lines always sum to `final`, and
   `final = round(200 * Vadj * M * 0.9^k)`. Rounding is half away from zero.
3. **One line per undone fix.** The doc's example shows one line per fix. With several,
   each takes 10% of the running total in the order given, which matches `0.9^k`.
4. **A zero budget line is dropped.** Inside the 5% grace the budget line is 0, so it is
   left off. Fix lines are always kept, even at 0 points (possible at very high
   overspend), so the receipt still names every fix the player skipped. (Amended after
   task 2 review.)
5. **Flat voters.** A voter is ignored only if they rated 2 or more houses and gave all of
   them the same stars. A voter who could rate only one house counts.
6. **Bad ballots are dropped, not trusted.** Self-votes, non-integer stars and stars
   outside 1..5 are ignored by the math. (The server still validates votes when they
   arrive; this is a second line of defence, per hard rule 1.)
7. **Players never see multipliers (hard rule 2).** Receipt lines carry points and the
   display facts only (stars to one decimal, whole percent over or under, fix id). No
   multiplier field.
8. **Live "points if you stop now" preview** takes design points as an argument. Which
   stars to assume during renovation is a UI decision for the phase that builds the bar.
9. **Test runner.** Lune (`lune run tests/Scoring.spec.luau`), a tiny inline assert
   helper, non-zero exit on any failure. Lune is added to `rokit.toml`.

## Shared contract (task 1 creates, task 2 extends)

```luau
export type Ballots = { [number]: { [number]: number } } -- voterUserId -> houseOwnerUserId -> stars
export type ReceiptLine = {
	kind: "Design" | "OverBudget" | "UnderBudget" | "UnfixedFix",
	points: number, -- whole points, signed
	stars: number?, -- Design only, rounded to one decimal for display
	percent: number?, -- budget lines only, whole percent, always positive
	fixId: string?, -- UnfixedFix only
}
export type Receipt = { lines: { ReceiptLine }, final: number }
export type BarState = "Under" | "Near" | "Over"
```

## Task 1: Scoring math and vote aggregation

- **Owner agent:** `luau-implementer`
- **Review tier:** `reviewer` (scoring)
- **Goal:** Create the scoring module with tuning constants, the types above, and the
  pure functions for adjusted stars, overrun and the budget multiplier.
- **Files:**
  - create `src/shared/Scoring.luau`
  - create `tests/Scoring.spec.luau`
  - edit `rokit.toml`: add `lune = "lune-org/lune@0.10.4"`
- **Interfaces it must provide:**
  - `Scoring.Tuning` (frozen table): `PriorVotes = 3`, `PriorStars = 3.0`,
    `OverRate = 0.85`, `Grace = 0.05`, `OverStep = 0.10`, `UnderSlope = 0.25`,
    `UnderCap = 0.05`, `FixFactor = 0.9`, `PointsPerStar = 200`, `NearAt = 0.90`,
    `OverAt = 1.05`.
  - `Scoring.adjustedStars(starsList: { number }): number`
  - `Scoring.adjustedStarsByHouse(ballots: Ballots): { [number]: number }`:
    applies decisions 5 and 6; every house that appears as a key in any ballot gets a
    value, even if all its votes were dropped (then it is the prior, 3.0).
  - `Scoring.overrun(spent: number, budget: number): number`; errors if
    `budget <= 0` or `spent < 0`.
  - `Scoring.budgetMultiplier(r: number): number`
- **Tests must cover:** no votes gives 3.0; `adjustedStars({5,5,5})` = 4.0; flat voter
  ignored; single-house voter kept; self-vote, 0, 6 and 4.5 stars dropped;
  `budgetMultiplier` at -0.30, -0.20, -0.10, 0, 0.05, 0.15, 0.20, 1.00 (0.20 gives
  `0.85^1.5`); curve is non-increasing across -0.3..1.0 in 0.01 steps; overrun errors.
- **Done when:** `lune run tests/Scoring.spec.luau` exits 0 and the checker passes.
- **Report path:** `docs/plans/reports/dryrun-scoring-1.md`

## Task 2: Points receipt and budget bar state

- **Owner agent:** `luau-implementer`
- **Review tier:** `reviewer` (scoring, hard rule 2)
- **Goal:** Add the receipt builder that turns adjusted stars, spend and undone fixes
  into point lines that always sum to the final score, plus the bar state and the
  live preview.
- **Files:** edit `src/shared/Scoring.luau`, edit `tests/Scoring.spec.luau`
- **Interfaces it must use:** `Tuning`, `overrun`, `budgetMultiplier` from task 1, and
  the `ReceiptLine`, `Receipt`, `BarState` types above.
- **Interfaces it must provide:**
  - `Scoring.buildReceipt(vAdj: number, spent: number, budget: number, unfixed: { string }): Receipt`
    (decisions 2, 3, 4, 7)
  - `Scoring.barState(spent: number, budget: number): BarState`
  - `Scoring.previewBudgetPoints(designPoints: number, spent: number, budget: number): number`
- **Tests must cover:** the doc example (920, -199 with percent 20, -72 with fixId
  "leak", final 649); 20% under on 4.6 stars gives +46 with kind `UnderBudget`;
  within grace there is no budget line; three unfixed fixes; lines sum to final across a
  grid of stars 1..5 (step 0.1), spend 0..2x budget (step 0.05), k 0..3; no receipt line
  has a field holding a multiplier; `barState` at 0.89, 0.90, 1.05, 1.06 of budget.
- **Done when:** `lune run tests/Scoring.spec.luau` exits 0 and the checker passes.
- **Report path:** `docs/plans/reports/dryrun-scoring-2.md`

## Checkpoint

No `needs-ari` tasks. End of phase: checker on the whole branch, one `reviewer` pass on
`git diff main..HEAD`, then a PR for Ari. Gate question for this dry run: did the loop
(plan, implement, check, review) work without Opus writing the code, and was the cost
acceptable?
