# Task 40 report

Cause of check 12: the Hud (plain Instances) rewatches `workspace.CurrentCamera` when the camera is swapped, but the React `useViewport` hook captured the camera once at mount. After a swap the belt kept a stale viewport size, so at 1920x1080 it used the Small class (44 px buttons, beltLeft 58) while the catalog button was Big (56 px, margin 12, so its right edge plus gap is 78). The screenshot matches: 46 px belt buttons next to a 58 px catalog button.

Changes
- `src/client/ui/react/useViewport.luau`: follows CurrentCamera swaps and re-reads the size, like the Hud.
- `src/shared/ui/HudLayout.luau`: new `catalogRight(small)`; `beltLeft` = `catalogRight` + gap. Hud, Metrics, ToolBelt, BeltLayout all already read this one number.
- `tests/shared/HudLayout.spec.luau`: cases at 1920x1080 (beltLeft 78) and 667x375 (58), both through `Viewport.isSmall`.
- `src/client/ui/react/TopBar.luau`: budget block now has panel colour, panelTransparency, stroke, corner and padding like the to-do panel; fixed width kept, to-do panel still directly under it (height row + 12).

Checks: `SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix` ALL CHECKS PASSED.
Not verified in Studio (needs task 43 recheck). The camera-swap cause is inferred from the screenshot, not reproduced.
Files touched outside the brief list: `tests/shared/HudLayout.spec.luau` (spec requested), `src/client/ui/react/useViewport.luau`.
