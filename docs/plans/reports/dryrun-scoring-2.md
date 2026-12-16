# Report: dryrun-scoring task 2

Added to src/shared/Scoring.luau: buildReceipt, barState, previewBudgetPoints, roundHalfAway (local).
Receipt lines are differences of rounded running totals; final = round(200*vAdj*M*0.9^k), half away from zero.

Follow-ups from task 1 done:
1. Explicit bad-ballot cases (self, 0, 6, 4.5).
2. Drop-then-flat order pinned (3.0 and 3.5).
3. Combined flat + varied voter case across two houses.
4. overrun errors on NaN budget or spent (tests added).
5. Comment on adjustedStarsByHouse about absent houses.

Tests (tests/Scoring.spec.luau): doc example (920, -199 at 20%, -72 leak, 649), 20% under gives +46 UnderBudget, grace has no budget line, three fixes, grid (stars 1..5 step 0.1, spend 0..2x step 0.05, k 0..3) asserting lines sum to final and final equals the formula, no extra line fields, barState at 0.89/0.90/1.05/1.06, preview.

Results: stylua, selene (custom config), luau-lsp clean; lune test passes.

Notes: barState treats exactly 0.90 as Near and exactly 1.05 as Near. UnfixedFix lines are kept even if they round to 0 (only the budget line is dropped). stars on the Design line is rounded to one decimal. previewBudgetPoints returns the budget line points (rounded design*M minus design); it errors on bad budget/spent via overrun. Also ran stylua on tests/.
