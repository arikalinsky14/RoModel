# Task 18: Renovate controller

Files: `src/client/renovate/RenovateController.luau` (new), `src/client/placement/PlacementController.luau` (`beginReplace(oldId, itemId, swatch)`, Replace on confirm, `onEnded(placedId, replaced)`), `src/client/Main.client.luau`, `src/client/ui/Hud.luau` (added `shake(control)` and `openCatalog()`), `src/client/ui/react/ToolBelt.luau`, `src/client/selection/SelectionController.luau` (R key, previewing guard, new context field `isPreviewing`).

- Preview: items hide the real model locally (LocalTransparencyModifier) and show an Assembler copy with the new reno under the camera; surfaces are repainted locally with Look.surface and SurfacePainter (wall normal from the Wall model attributes). Restore repaints the snapshot's own look, which is what the server applied, so it is exact and survives server repaints. Compare held shows before, release shows the preview.
- Confirm sends Renovate and keeps the preview until the reply; ok fires Haptics.confirm and returns to selected; a refusal shakes the confirm button and stays in previewing.
- Snapshots: preview rebuilt from new state and `preview.delta` refreshed; target gone ends the preview and deselects; locked ends everything (Main also cancels placement and clears the selection).
- Replace from the belt: Main sets a pending-replace id and opens the drawer; the pick starts `beginReplace` (ghost at the old cell and wall, old model hidden, old item ignored in the overlap check, confirm sends Replace). Ok selects the new item.
- Main routes Esc (controller), undo, redo and any tap to cancel the preview first.
- Belt folds: Move, Rotate, Remove, Replace do nothing while previewing (dimmed); scroll to the first `works` button after a locked tap; R key cap on Rotate for KeyboardAndMouse and R rotates the selected item; 8 px canvas padding; `name` prop dropped.
- Check: ALL CHECKS PASSED. Studio check deferred to task 22 (no Studio MCP).

Concerns: closing the drawer without picking leaves the pick-to-replace state until the selection or mode changes; `ghostCost` is still not set by placement (task 15 area); undo, redo and a tap restore the preview even with a confirm in flight (the late reply is dropped); the cancel button and Esc are ignored while pending. Untested at runtime.

## Round 1

1. PlacementController.setSnapshot no longer ends a replace session whose old id vanished while the confirm is pending; the reply finishes with the new id, so the new item is selected.
2. Surface preview no longer calls SurfacePainter on the real parts. Only Color and Material change locally; server Flaw parts are hidden with LocalTransparencyModifier; preview marks are built on a scratch clone and live in a client-owned `RenovateMarks` folder under the camera. Restore sets Color and Material from the snapshot look, un-hides the flaws and destroys the folder.
3. Hud has `onDrawerClosed`; Main clears `pendingReplace` on it. The catalog pick now fires before the drawer closes so the pick still sees the pending id.
4. `PlacementController.cancel(force)`: a locked snapshot uses force, which ends the session even with a confirm in flight.
5. ModeTable and its spec deleted.
6. `preview_confirm` bound to Return and KeypadEnter.
7. Public RenovateController function renamed `forceRestore` (ignores pending); private `cancel` (button, Esc) ignores pending. Both commented. Report line corrected.
8. Compare release reuses the existing preview model (`render(force)`); snapshots and rebuilt models force a rebuild.
Check: ALL CHECKS PASSED.
