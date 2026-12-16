# Task 4: Phone HUD trim

Status: done (Studio check deferred to task 22; this session has no Studio MCP).

## Changed
`src/client/ui/Hud.luau` only.
- Variants: Small btn 44, confirm 60, gap 6, cap 10; Medium btn 50, confirm 72; Large unchanged. Nothing below 44 (Theme.minTouch, also enforced by each button's UISizeConstraint).
- Nudge buttons (`nudgeButtons`) set `Visible` in `applyHints`, so they follow `InputActions.preferred()` at start and live via `onPreferredChanged`, same as the key caps. Keyboard arrows are handled in PlacementController and are untouched.
- Gap closing: all four buttons are children of `Placing`, a horizontal UIListLayout frame with AutomaticSize XY. UIListLayout skips invisible children and the frame sizes to 0x0, so no slot or padding remains. `isOver` already ignores invisible objects, so hidden arrows do not swallow taps.
- Drawer: size was already `Scale 0.3` of width (capped at 340). The 170 pixel min floor is dropped on Small so 30% is a true maximum on narrow viewports. Cards use scale width and offset-height picks (task 17 fix kept), so thumbnails shrink with the drawer.

## Layout reasoning
Everything in the HUD uses offsets for button sizes (fixed) and Scale only for anchors and the drawer width; no Scale-inside-AutomaticSize collapse is introduced.

## Area estimate at 667x375 (250,125 px), drawer closed, Small variant
Summed button bounding boxes, ignoring the safe-area inset (so slightly generous):
- Catalog toggle 44x44 = 1,936.
- Selected mode belt: move, rotate, spacer 12, remove, gaps 6 = 162x44 = 7,128 (idle shows none of this).
- Undo/redo row: 2x44+6 = 94x44 = 4,136.
- Placing mode (worst case): commit cluster 44+44+60+12 = 160x60 = 9,600, plus undo/redo 4,136, no toggle and no arrows on touch.
Worst case about 13.7k px, 5.5% of the screen; selected mode about 13.2k (5.3%). Well under 25%. Not measured in Studio.

## Tests
`bash scripts/check.sh --fix`: ALL CHECKS PASSED. Hud has no Lune spec (uses Roblox globals).

## Studio check for task 22
Screenshots at 667x375 (touch emulation, no arrows, covers under 25%) and 1920x1080 (mouse, arrows shown); toggle emulation live to confirm arrows swap without gap.
