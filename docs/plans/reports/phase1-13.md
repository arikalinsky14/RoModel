# Task 13 report: selection, remove, undo and client entry

Changed
- src/client/selection/SelectionController.luau (new): tap raycast against the Furniture folder, Highlight (Blueprint outline, no fill, Occluded), HUD mode, Move and Remove, snapshot drop.
- src/client/Main.client.luau (new): controls disable, remotes and snapshot listener, plot wait, module start, input router, HUD wiring, teaching pulses.
- src/client/ui/Hud.luau: isOver now requires every ancestor up to the ScreenGui to be Visible.

Notes
- Router tracks accepted fingers: a begin dropped over the HUD or when gameProcessed means its move and end are ignored. Ends and cancels are never dropped for a tracked finger.
- If beginMove does not start a session (item missing from snapshot), the selection falls back to HUD idle.
- Teaching: "catalog" pulses from start until the first pick; "confirm" pulses once the first session is active and stops on its end (confirm or cancel).
- Undo and redo are not blocked while placing; PlacementController reacts to the snapshot.
- Room id other than "test" only warns; phase 1 always uses TestRoom.
- Not runtime-tested (no Studio); feel check is in tasks 15 and 16.

Tests: bash scripts/check.sh --fix, ALL CHECKS PASSED.

## Review round 1 fixes
- Stale selection: new SelectionController.clear() (no HUD change) is called before PlacementController.begin; setSnapshot deselects with idle only when placement is not active.
- Window focus loss feeds "cancel" for every tracked finger, then clears tracking and mouseDown.
- Q and E turn the camera when no placement is active. Rotate in selected mode sends Move with rot + 6 (mod 24) from the snapshot; the selection stays on failure. Rotate always adds 6, hold included.
- StarterPlayer Dev movement modes set to Scriptable in default.project.json; decision 19 updated.
- Nits: step comments renumbered, PlayerModule wait in task.spawn, unused camera field dropped, type renamed PlacementApi, failed Remove re-selects, Hud:isOver false when the ScreenGui is disabled.

## Branch review fixes
- DollhouseCamera: step resets CameraType to Scriptable when it drifts (respawn); the CurrentCamera change listener is always connected and cleared in stop().
- PlacementService: no-op OnServerEvent handlers on PlotAssigned and PlacementsChanged so client fires do not queue.
- PlacementService: build warnings keyed per player, cleared on PlayerRemoving.
