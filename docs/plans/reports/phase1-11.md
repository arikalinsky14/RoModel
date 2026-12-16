# Task 11: HUD layout

Status: done. Files: `src/client/ui/Theme.luau`, `Icons.luau`, `Hud.luau` (all new).

## What was built
- Theme: palette, 12 pt corners, Builder Sans, one icon stroke weight (3 px).
- Icons: check, cross, arrowUp/Down/Left/Right, rotate, undo, redo, move, remove (trash can),
  catalog, turnLeft, turnRight; each returns a Frame drawn from rotated line Frames and UIStroke boxes.
- Hud.new() returns the object with signals (`hud.onConfirm.connect(fn)` returns a disconnect
  function), setMode/setCanUndo/setCanRedo/setBlocked/pulse/stopPulse/destroy.
- Layout: drawer left with toggle bottom-left, belt bottom centre (selected: Move, Rotate, gap,
  Remove in brick; placing: four nudge arrows), commit cluster bottom right (Rotate, Cancel,
  Confirm in orange), undo/redo and quarter turns stacked above it. Top corners empty.
- Sizes: Scale height plus UIAspectRatioConstraint, UISizeConstraint minimums (44/48/56; confirm
  72/80/88) for Small/Medium/Large; gaps and key cap text size change per variant, live on
  `ViewportDisplaySize` changes.
- Key caps (R, Q, E, Esc, Enter, Ctrl Z, Ctrl Y, arrow icons) show only when
  `preferred() == "KeyboardAndMouse"` and update live.
- Drawer thumbnails: ViewportFrame with its own Camera framing the model bounding box, built on
  first open. Dots (44 pt targets) pick a swatch and show its name; tapping the thumbnail fires
  `onCatalogPick(itemId, swatchIndex)` and closes the drawer.

## Semantics to note for task 12 and 13
- `onRotate("tap")` fires on release of a short press; `onRotate("hold")` fires every 0.12 s once held past 0.4 s (no tap on release then).
- `onNudge(dx, dz)` is a unit direction: left (-1,0), right (1,0), up (0,-1), down (0,1). Caller scales by grid step and maps to room axes.
- `onQuarterTurn(-1 | 1)`: left or right.
- `setBlocked(true)` greys and disables Confirm. Undo and Redo start disabled.
- Pulse control names: catalog, confirm, cancel, rotate, undo, redo, move, remove, turnLeft, turnRight, nudgeUp, nudgeDown, nudgeLeft, nudgeRight. One pulse at a time.
- Hud parents itself to LocalPlayer.PlayerGui when present.

## Tests
`bash scripts/check.sh --fix`: ALL CHECKS PASSED. No unit tests (Instance code); look-check is task 15.

## Concerns
- Layout, aspect plus min-size constraint interplay, CanvasGroup fade and thumbnail framing are untested in Studio.
- Hud requires Assembler and Catalog by instance path, so it is not loadable under Lune.
- Key cap for arrows uses the arrow icons, not text.
