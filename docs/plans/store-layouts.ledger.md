# Store layouts ledger

Branch: claude/project-thread-khqeb7 (base claude/project-thread-88zi52, PR targets it).
Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.

| Task | Status | Base | Commit |
|---|---|---|---|
| 1 StoreModel | done (read by controller) | 767e5fc | 4241605 |
| 2 dock shell + B | done (sonnet review, round 2 must-fix read by controller) | e03e4b4 | 9665f56 |
| 3 C + picker | done (sonnet review APPROVE) | 9665f56 | 5b87a83 |
| 4 icon (main) | done | 5b87a83 | see next commit |
| 5 Studio pass (Sonnet RC) | done: 21 of 22 pass, report store-5.md; fixes a1f7f96 (read by controller), recheck pending | c901824 | 33a43c8 |
| 6 taste check (needs-ari) | todo | | |

## Follow-ups for the Studio pass (task 5)
- C: the selected card does not scroll itself into view when it widens at the right edge.
- C: footer is one line (name, price), not the mockup's two lines.
- B: on very short screens the grid clamps to about 94 px and the detail pane may overflow.
- Both: tap versus swipe, live layout switch while open, dock against the undo row on phones (the old drawerTop is no longer used).
- Structure tab in B opens with the Wall tile selected.

## GUI icons (docs/plans/gui-icons.md)

| Task | Status | Base | Commit |
|---|---|---|---|
| 7 tier colours + tile belt | todo | | |
| 8 image icons with fallback | todo | | |
| 9 rasterize + upload pipeline | todo | | |
| 10 upload + Studio check (after new glyphs) | todo | | |
