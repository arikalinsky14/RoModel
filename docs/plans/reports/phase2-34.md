# Task 34: One to-do panel for points

Changed
- New `src/shared/ui/TodoModel.luau` (pure): rows (fix id, icon, label, absolute UnfixedFix points) in zone order, header = sum of rows, budget tag (Over or Under line points, nil when zero). Spec: `tests/shared/TodoModel.spec.luau`.
- New `src/client/ui/react/TodoPanel.luau`: star + `+N` header, rows with fix icon, short name (Report.label), value in the points colour. Same width as the budget block, directly under it. Finished fix: tick, 0.4 s fade, then removed; header eases to the new value over 0.4 s. First render animates nothing. Hides when no rows are left. Shown with no preview too; uses the TopBar `shown` spend.
- `TopBar.luau`: removed state word, points chip, dashed panel, draft receipt, tap-away layer, hover state; added the budget tag pill at the right end of the bar (over colour for negative, points colour for positive).
- Removed `InspectorReport.luau`, `UiStore.reportOpen`, `reportSeen`, `receiptOpen`; cleaned `RoomChips.luau`.
- `Main.client.luau`: the catalog pulse used to wait for the clipboard to be opened (reportSeen); it now starts at session start and stops on the first pick as before. `Report.takeNew` and RevealEffect are untouched.

Tests: `SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix` all pass.

Studio checks (not run)
- 667x375 and 1920x1080: panel width equals the budget block, no overlap with belt or action cluster, budget tag does not clip.
- Preview a tier: row values and header change; cancel restores them.
- Complete a fix: tick, fade about 0.4 s, row gone, header counts down. Undo it: row returns.
- Rejoin with fixes done: nothing animates; all done: panel hidden.
- Go over budget: tag "-N" in over colour; under: "+N" in points colour; in grace: no tag.
- Catalog button pulses at start.

Unsure
- The header always reads `+N` (no "+0" case since the panel hides).
- Unused Icon/Icons imports in TopBar were left only if still used (lint passes).
