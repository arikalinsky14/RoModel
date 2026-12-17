# Phase 2, task 27: draft receipt stretched across the screen

## Status
Code done, check passes. The Studio recheck at 667x375 and 1920x1080 has not been run.

## Cause
The rows and the rule are `UDim2.new(1, 0, ...)` wide inside parents that were all
`AutomaticSize`, so scale width resolved against the screen-wide space. This is read from the
code and the two broken screenshots, not reproduced in Studio.

## Change (`src/client/ui/react/TopBar.luau`)
- The receipt card has an explicit size: 200 px wide, height computed from the line count.
  No `AutomaticSize` on the card or its content. The extra wrapper frame is gone.
- It stays in the top bar's list, so it sits under the chips, right aligned.
- To fit 667x375, small screens use 20 px rows, 18 px icons, 1 px gaps and 4 px top and bottom
  padding (before: 36 px rows). Big screens use 32 px rows (before: 44 px).
- Rows, figures and order are unchanged.
- `metricsFor` now also returns `big`.

## Height check (computed, not measured)
The most lines possible is 6 (design, budget, four fixes). On a small screen that card is
157 px tall. The broken 667x375 screenshot leaves about 188 px below the chips.

## Tests
`bash scripts/check.sh --fix`: all checks passed. No new unit test (UI layout only, needs Roblox).

## To verify in Studio
- 667x375 with all four fixes open and an over or under budget line: card ends above the screen edge.
- 1920x1080: card is 200 px wide, right edge in line with the timer, dashed border matches the card.
- The card may cover the undo and redo buttons or other right side controls while it is open.
