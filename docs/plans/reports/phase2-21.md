# Phase 2 task 21: Room chips and confirm haptics

## Built
- `src/shared/ui/RoomChips.luau`: pure rules. `focusedRoom` (room containing the focus, else nearest
  by rectangle distance, ties to the earlier room), `visible(mode, viewportY)` (hidden while
  placing or previewing when viewport height < 700, the Small layout), `isSmall`.
- `tests/shared/RoomChips.spec.luau`: covers both rules.
- `src/client/ui/react/RoomChips.luau`: one chip per `TestZone.rooms` entry, top centre
  (8 px below the CoreUISafeInsets edge). Room glyph (`Icons.room`, the same placeholder for
  every room, so no new icon was needed) plus the room name, the only text. Height 44 on Small,
  52 otherwise. The focused chip is Blueprint with plaster content; others plaster with a muted
  stroke. Tap calls `DollhouseCamera.focusRoom`. Focus tracked through `DollhouseCamera.onChanged`.
- `src/client/Main.client.luau`: mounts `RoomChips` in the React tree.
- `src/client/placement/PlacementController.luau`: `Haptics.confirm()` on an ok reply (place, move,
  replace), once, inside the single ok branch. Renovation's own call is unchanged, no double fire.

## Checks
`bash scripts/check.sh --fix`: all pass.

## Studio check steps for task 22
1. Play at 667x375 and 1920x1080. Two chips sit top centre; Kitchen is Blueprint at start (verify
   which room the starting focus is in).
2. Tap Dining: camera eases there, the Dining chip turns Blueprint, Kitchen reverts. Tap Kitchen back.
   Screenshot each.
3. After each jump confirm the Cutaway hides or lowers the correct interior wall for the new view.
4. Pan by hand across the dividing wall: the Blueprint chip flips at the room boundary.
5. At 667x375 start placing a cabinet and start a renovation preview: chips vanish; selected and
   idle show them. At 1920x1080 chips stay during placing and previewing.
6. Check the chips do not overlap the top bar (budget bar and points, top right) at 667x375.
7. Haptics need a device: placing, moving and replacing each give one tick; a renovation confirm one tick.

## Concerns
- Overlap with the top bar at 667 wide is unverified (the bar can be up to ~380 wide, chips ~200,
  centred). If they collide, shift the chips or shrink them in a follow-up.
- All rooms share the `Icons.room` glyph as a placeholder.
- Not clickable-through: chips sit in the ReactHud and are consumed by `hud:isOver` only if
  GuiHit sees them; the input router skips processed input, so taps on chips should not reach the camera.
  Verify in Studio.

## Round 1 (end-of-phase review)
Check passes (`bash scripts/check.sh --fix`).
- a. Main `onCatalogPick` returns early when the snapshot is locked. New `Hud.setLocked` hides the
  catalog toggle and closes the drawer while locked; `setMode` respects it, so going idle no longer
  shows the toggle again.
- b. SelectionController tap path no longer selects when locked (a floor tap can still deselect).
- c. Main passes `canUndo and not locked` and the same for redo.
- d. PlacementController mouse hover while placing also checks `GuiHit.over` on PlayerGui, so the
  ghost no longer chases the cursor over React panels.
- e. New `src/client/ui/react/Icon.luau` (props: `make` or `name`, color, size, order, position,
  anchor) replaces the copies in TopBar, InspectorReport, ToolBelt, InfoCard and RoomChips.
- f. New `src/shared/ui/Viewport.luau` holds the one 700 cut. `Metrics.isBig` uses it, every
  react panel calls `Metrics.isBig`, and shared `RoomChips` uses `Viewport.isSmall`.
- g. The local blue hex in Renovate, Placement and Selection controllers is now `Theme.blueprint`.
- h. Selection `onRemove` fires `Haptics.confirm()` on an ok reply.
- i. A chip tap closes the report and the draft receipt. The receipt open flag moved from TopBar
  local state to `UiStore.receiptOpen`.
- j. Comment in shared RoomChips names the Small definition it follows.
Studio checks to add for task 22: lock the house (timer expiry) and confirm the catalog toggle stays
hidden, undo and redo are disabled, tap does not select; open the receipt, tap a chip, receipt closes.
