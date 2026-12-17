# Task 15 report: top bar

Status: done (Studio check deferred to task 22, no Studio MCP).

## Changed
- `src/shared/ui/Money.luau` + `tests/shared/Money.spec.luau`: `format(n)` ("$1,880", "-$1,200", half away from zero rounding). Tests cover 0, 999, 1000, 9000, 12345, negatives, non-integers.
- `src/client/ui/react/TopBar.luau`: budget figures `$spent / $budget`, bar (track spans 1.25 x budget, tick at 1.0, fill colour and one-word state from `Scoring.barState`, sage/amber/brick), lighter landing segment from `preview.delta` or `ghostCost` (chip and draft then show would-be points), dashed muted points chip (outline star holding "4", signed `Budget.previewPoints`), draft receipt from `Budget.draftReceipt` (glyphs and numbers only, fix icons, rule, total) opened by tap or hover, closed by tapping the chip again or tapping away (full-screen backdrop button), timer `m:ss` from `endsAt - workspace:GetServerTimeNow()`, brick in last 60 s, `0:00` at locked. Sizes switch on viewport height (compact under 700, large above); rows are at least 44 px.
- `src/client/ui/Haptics.luau`: pcall-wrapped HapticEffect (`confirm`, `over`) and `newOverWatcher` (fires once per crossing into Over, re-arms after leaving). TopBar drives it from committed spend only, not previews.
- `src/client/ui/Hud.luau`: price label (`Money.format(Budget.itemPrice)`) on each catalog card.
- `src/client/Main.client.luau`: mounts TopBar.

## Outside the brief's file list
- `src/client/ui/Theme.luau`: added `sage`, `amber`, `muted` (Sage and Amber did not exist yet).
- `src/client/ui/Icons.luau`: added `star` and `stain` (the stain fix icon and star glyph were missing), added to the story list.
- `src/client/Main.client.luau`: as above.

## Top bar inset
The `ReactHud` ScreenGui (Mount.luau) already uses `ScreenInsets = CoreUISafeInsets`, so the bar, anchored top right with an 8 px margin, sits below Roblox's top bar buttons and clear of notches. No manual GetGuiInset math.

## Notes
- Dashed outline is drawn with small frames (UIStroke has no dashes).
- Haptics.confirm is provided but not yet wired to placement or renovation confirms (not in this task's files).
- Hook types are cast to any in TopBar because the React package types them loosely.
- Nothing runs in Studio yet: layout, hover, and screenshots at 667x375 and 1920x1080 remain for task 22.

## Checks
`bash scripts/check.sh --fix`: ALL CHECKS PASSED.

## Round 1
- Early `budget <= 0` return moved below every hook (hook order is now fixed); math uses a safe budget of 1 until the real one arrives, and the Over watcher effect is guarded by `budget > 0`.
- Over watcher is seeded: the first committed state seen with a real budget only seeds it (`Haptics.newOverWatcher(fire, initial)`), so joining already Over does not buzz.
- `setNow` is guarded by `alive` after the wait.
- Chip MouseEnter/MouseLeave are only attached when `InputActions.preferred()` is KeyboardAndMouse; touch taps only toggle via Activated.
- barState word kept (decision 13). check.sh: ALL CHECKS PASSED.
