# Phase 3 task 13: Results screen

Status: done. Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes (stylua, selene, luau-lsp, rojo, Lune specs).

## Changed
- `src/shared/ui/ResultsModel.luau` (new, pure): `build(rows, length, elapsed)` returns act (1 stars, 2 receipts, 3 podium), rows in display order, each with shown stars, shown receipt lines, `current`, `done`, running or final points and podium place (1 to 3 once the podium starts). `timings(length, rowCount)` scales the 40 s layout by length/40: ticking ends at 6 s, act 1 ends at 8 s, each row gets 3 s (shrunk when many rows so a 3 s podium hold always remains), all times scaled for the 12 s fast phase.
- `tests/shared/ResultsModel.spec.luau` (new): tick start and exact end, reorder by shown stars then rank order, last-place-first opening with one current row, lines in order and summing to final, podium timing, one row, eight rows and twelve rows at 40 s and 12 s, empty rows.
- `src/client/ui/react/ResultsScreen.luau` (new): full-screen panel, scrollable list of rows (name, star value with star glyph, signed points once the row opens). Only the row currently opening expands its receipt; finished rows collapse to their final points. Receipt lines: Design (star value), budget lines ("$" with an up or down arrow), unfixed fix (fix icon from `TestZone.fixes` by `fixId`, plus `Report.label`). Points only, no multipliers or percents. Own row outlined in the accent colour (match `ownSlot` prop, from PlotSlot). Podium: top 3 rows 1.35x with place number, 1st filled with the accent colour. Start time is `round.endsAt - RoundTuning.lengths(fast).results`, fast = Studio and Workspace `RoundFast`.
- `src/client/Main.client.luau`: require, `buildTree` gained a third `resulting` argument; mounted only in the results phase.

## Notes
- No phase 2 receipt UI exists in the repo, so the receipt look is new (modelled on the TodoPanel icon rows).
- Reorder is an instant re-sort per 0.05 s refresh, not animated.
- Rows are sorted by rank at act 2 even if the ticking order differed (ties break by rank).

## Studio checks for task 15 (RoundFast = true, results lasts 12 s)
1. Results phase: panel covers the screen; every house is a row with a star value ticking from 3.0, settling by about 1.8 s, rows reordering as values pass.
2. From about 2.4 s: last place opens first with its lines appearing in order, points on the row end at the final; next row up opens at 0.6 s steps (4 houses; shorter per row with more houses); earlier rows collapse to a signed total.
3. At the end: top 3 enlarged with place numbers, 1st in the orange accent fill; no row shows a multiplier or sentence.
4. Own row (plot slot) has the thick accent outline; scroll works with 8 to 12 rows on a phone-size viewport (Small layout) and no row is clipped by safe edges.
5. Screen disappears when the phase returns to lobby; showcase and renovate do not show it.
6. Dark and light theme both readable (accent ink on accent fill).
