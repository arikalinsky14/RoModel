# Task 17: Catalog cards show no cabinet

Changed `src/client/ui/Hud.luau` only.

- `Pick` now has `Size = UDim2.new(1, 0, 0, h)`. The `UIAspectRatioConstraint` is gone.
  `h = max(floor((scroll.AbsoluteSize.X - ScrollBarThickness - 12) / 1.4), 60)`.
  It is recomputed for all picks on `scroll.AbsoluteSize` change (connection is in `cleanups`).
- Swatch-name label and dots are untouched. No new text.
- Drawer height changed from 0.62 to 0.52 scale. It is anchored at the bottom at 0.8, so its top edge is at
  0.28 of the Hud area. Roblox chat is about 0.25 of screen height, so the drawer clears it. The Hud uses
  `ScreenInsets = CoreUISafeInsets`, so the topbar is already excluded from the Hud area and the chat window
  also starts below it; no `TopbarInset` term is needed. Shorter drawer was chosen over moving it, because
  the toggle stays bottom-left.

Expected `Pick` AbsoluteSize (drawer width = clamp(0.3 * width, 170, 340), less 16 padding):
- 1920x1080: drawer 340 wide, scroll 324, Pick about 308 x 220.
- 667x375: drawer 200 wide, scroll 184, Pick about 168 x 120. Drawer is about 195 tall, so one card
  is partly visible and the list scrolls.

Checks: `bash scripts/check.sh --fix` all pass. Not verified in Play.
