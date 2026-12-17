# Task 33: HUD hugs the edges (report)

Decision F5 and bug 4 (timer jitter). The HUD modes table is unchanged and every transition is kept.

## What changed
- New pure module `src/shared/ui/HudLayout.luau` (+ `tests/shared/HudLayout.spec.luau`): margins (8 Small, 12 Big), button (44 Small, 56 Big, about 80 percent), gap, Confirm (1.6x: 70 / 90), gear x, belt x, belt bottom, cluster width. Nothing tappable is below 44.
- `Metrics.luau` now delegates to HudLayout (margin, gap, beltSize, gearLeft, beltLeft, beltBottom, cardBottom). The old beltBlock and pickerBlock are gone.
- `BeltLayout.luau` + spec: belt and picker start at `beltLeft` (after the catalog button) and no longer reserve centred side space. `beltVisible(mode)` only hides while previewing (the drawer no longer overlaps the belt). Picker max width stops before the action cluster. The desktop `maxW` spec value changed on purpose (it now follows the edges).
- `Hud.luau`: undo and redo top left; catalog button bottom left; action cluster bottom right (round rotate or compare, X, Confirm 1.6x). The nudge buttons, their signal and the right column are deleted. Drawer opens from the left edge above the belt and under the undo row. Sizes use the camera viewport Small cut (not GuiService display size) and follow viewport changes. Confirm has a gentle accent ring that breathes while mode is placing or previewing (hidden while Confirm is blocked); the teaching `pulse("confirm")` is separate and still works. Undo and redo key caps hang under the buttons. The Hud ScreenGui already had CoreUISafeInsets.
- `Icons.rotate`: circular arrow around a small square (also used by the belt Rotate tool).
- `TopBar.luau`: timer is its own pill, top centre, fixed size (clock icon, fixed-width label measured once for "0:00" with TextService per text size, centred text, no AutomaticSize anywhere). Budget block top right at the margin; points chip and clipboard in a row under it (task 34 rebuilds this), report panel and receipt below.
- `SettingsSheet.luau`: gear follows redo, button size from Metrics.
- `ToolBelt.luau`, `OptionPicker.luau`, `InfoCard.luau`, `RoomChips.luau`: left anchored at the shared belt x and bottom margin; info card sits above the belt (or the picker while previewing); room chips moved under the timer (task 36 removes them).
- `PlacementController.luau`: removed only the `hud.onNudge` connection. Arrow-key bindings are untouched.

## Files outside the brief list (needed)
`HudLayout.luau` and its spec (new), `OptionPicker`, `InfoCard`, `RoomChips`, `SettingsSheet`, `ToolBelt`, `PlacementController`.

## Checks
`SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass, 263+ Lune tests.

## Unsure / notes
- The catalog button and the belt buttons share a baseline `margin + 28` (the cost label height) above the bottom edge, so the catalog button sits 28 px above the margin line. Alternative: move cost labels.
- The drawer and the info card can overlap on the left when both show (drawer only opens from idle or selected).
- Small now follows camera height < 700, so tablets or Big phones in landscape changed from the old GuiService size variants.
- The picker starts at the belt x, so an empty slot remains where the catalog button hides while previewing.

## Studio checks (667x375 and 1920x1080, dark and light)
1. Nothing floats mid-screen: undo, redo, gear top left; timer pill top centre; budget top right with points chip and clipboard below; catalog and belt bottom left; cluster bottom right.
2. Let the timer tick (and cross 1:00, urgent colour): the budget, chips and room chips do not move; the pill does not change width.
3. No nudge arrow buttons in placing mode on touch or mouse; arrow keys still nudge.
4. Place an item: round rotate button with the circle-and-square icon, X, large Confirm pulsing; tap and hold rotate still turns. Previewing: compare button in the rotate slot, Confirm glow.
5. Open the catalog: the drawer opens from the left edge above the belt and under undo and redo; belt stays visible.
6. Select a wall or item: belt starts after the catalog button; every button at least 44 px; picker clears the cluster while previewing; info card sits above belt.
7. Gear sheet opens under the gear and toggles theme. Margins 8 px Small, 12 px Big; notch devices stay inside the safe area.
