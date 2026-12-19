# Store task 5 fixes

All six issues from `store-5.md` fixed in code. Not re-run in Studio (no Studio in this session); the Studio recheck is still open.

1. B rail: `UIGridLayout`, two columns. `StoreModel.gridMetrics` gains `railGap` (4); `rail = 2 * railButton + railGap`. To make 4 rows of 8 tabs fit the 2-tile dock height, railButton is now 36 Big / 28 Small (was 40 / 36). 28 px is small for a hit area but B is the mouse layout. Vertical scrolling stays as the fallback; `scrollRailTo` scrolls the active tab's row into view on select and after layout.
2. Hud: name tag is hidden by `setDrawerOpen(true)` (covers toggle and Replace), not shown when the toggle opens the dock, and hover does not show it while open.
3. C: `revealSelected` in CardsView computes the selected card's span from sizes and sets `CanvasPosition`, deferred and re-applied on `AbsoluteCanvasSize` change until the canvas is wide enough.
4. C: footer 36 Big / 32 Small, name over price, centered; TextScaled with min 11 (max 13 Big / 12 Small). The footer sits inside `cardH`, so the height clamp is unchanged. At the min size a very long name is clipped by the card rather than ellipsized (TextScaled does not truncate).
5. B: Wall tile pane shows a 64 px wall tool icon in the body.
6. B: close button (Icons.cross, 32 px, top-right of detail pane) via new `deps.close` that calls the dock's `setOpen(false)`, same path as the toggle. Name and price labels shortened by 36 px so they clear it.

Files: `src/shared/ui/StoreModel.luau`, `tests/shared/StoreModel.spec.luau`, `src/client/ui/catalog/{GridView,CardsView,Parts,CatalogDock}.luau`, `src/client/ui/Hud.luau`.
Checks: `check.sh --fix` all pass.
