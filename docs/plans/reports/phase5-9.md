# Phase 5 task 9: wall tool (client)

Check: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes (stylua, selene, luau-lsp,
rojo build, Lune unit tests). The client code is Roblox only, so none of it ran in Studio; see the checklist.

## What changed

New pure modules (Lune specs on House1994):
- `src/shared/house/WallDraw.luau`: `snapRun` (drag to a cell snapped run, dominant axis, 60 cell cap, inside the grid),
  `context` (WallEdit context with the geometry cached per edits key), `doorSpots` / `snapDoor` / `desiredAt` /
  `doorSpotsNear` (6 cell doorway spots; a spec checks every offset of every run against WallEdit), `doorAtCell`,
  `doorCells`, `along`, `actions` (which buttons a selected run or doorway gets, with money cost).
- `src/shared/house/WallMode.luau`: the wall tool rows of the mode table as a state machine (off, tool, selected,
  drawing, door; each state knows where "back" goes).
- `src/shared/ui/WallModel.luau`: the belt model (remove, cut door, close door, move, in that order; cost; refused flag).
- `BeltLayout`: `wallToolBottom`, `wallToolVisible`, `catalogShown`, `rowWidth`.

Client:
- `src/client/wall/WallToolController.luau`: the controller (see "Behaviour").
- `src/client/ui/react/WallBelt.luau`: the wall tool button and the action row. `ToolButton` moved out of `ToolBelt` into
  `src/client/ui/react/ToolButton.luau` unchanged so both belts share it.
- Icons: `wallTool`, `doorCut`, `doorClose` (same ink style). Tag names in `LadderModel.toolName`: Wall, Cut door, Close door.
- `Hud` gets modes `wall` (tool or selected wall, no cluster) and `drawing` (Confirm and Cancel cluster, no rotate);
  `UiStore` gets mode values `wall` and `drawing` and a `wall` model field. The budget bar already read `ghostCost`; the
  controller now writes it (the bar lands on spent plus the edit cost, negative for a refund).
- `Main`: wall tool button handler, the gesture offered to the wall tool before selection, Backspace / Escape / still right
  click / X step back, catalog open and pick, locked snapshot and phase change stop the tool, hover card is off while the
  tool is on.
- `SelectionController.select(id, quiet)`: the wall tool selects faces without the "selected" HUD mode (`quiet`), and a
  quiet selection that vanishes does not push the HUD to idle.
- `RoomMarks.pulse()`, `Cutaway.setHidden(runId)` (the run being moved is hidden, also across a rebuild).

Ledger fixes:
- `Budget.baseId` exported; `InfoRows` and `LadderModel` compare fix targets by base id (a face piece `wall_x_a@room` is
  required by fix `wall_x_a`). Specs added.
- `LadderModel` strip price preview follows the free rule (`surfaceCostWith` substitutes the previewed surface in the
  surface list), both the belt cost and `optionCost`. Spec added on a removed `w_dining_kitchen`.
- `SelectionController`: highlight cap (24, solid slabs first).
- `RoofGuard`: always watches `room.ChildAdded` for a new Roof and keeps one hook on the current roof.
- `Cutaway`: `reconcileOnce` snaps only the newly read walls (`evaluate(false, read)`); the `WallInfo` list is cached and
  rebuilt only when the wall set changes.

## Behaviour (mode table rows)

- idle, placing or an armed tool: the wall tool button (bottom left stack, above the catalog button; it drops to the belt
  line when the catalog button is hidden) ends that mode and turns the tool on. Tapping it again steps back.
- tool: tap a wall face selects it (the face outlines); tap a doorway (the gap, found by the floor cell) selects the
  doorway; tap an exterior wall does nothing; tap elsewhere deselects. Press and drag draws (below).
- selected: buttons only for what `WallEdit` allows: remove (with the beam in its cost), cut door, close door (only with a
  doorway selected), move. A button is hidden when the rules say the wall is not editable (exterior, out of scope, no door
  spot). It stays visible but dimmed when the refusal is about now (`occupied`, `sealed`); pressing it shakes and pulses
  the cause (the item, or the room outlines). Remove and close send at once and return to the tool.
- drawing: a ghost run snaps to cells, axis locked to the dominant drag direction, 2 to 60 cells. Neutral blue when
  `WallEdit.apply` says ok, red when not; a money label sits over the ghost and the budget bar previews the cost. Releasing
  on a valid run leaves it waiting for Confirm (Confirm button or Enter), which sends `EditWall add`; a new drag replaces
  the ghost. Move: the old run is hidden (Cutaway), the new run is drawn, Confirm sends `EditWall move` (one undo step).
  The verdict runs at most every 0.12 s while the finger moves and always on release.
- door: a 6 cell ghost doorway, tap or drag along the selected run, snapped to the nearest legal spot (an item at the spot
  moves it to the next legal one); Confirm sends `door(runId, at)`.
- Confirm accepted: idle. Refused by the server: the ghost stays red until it changes; `occupied` pulses the item,
  `sealed` the room outlines, `out_of_scope` shows nothing.
- X, Backspace, Escape, a still right click, the Cancel button or the wall tool button: one step back (drawing to the tool,
  move or door to the selected wall, selected to the tool, tool to idle). Phase leaving renovate, a locked house and
  opening the catalog end the tool.
- Touch: one finger draws (the wall tool consumes one finger drags while it is on), two fingers still pan, pinch and orbit
  (not our events). Mouse: left drag draws, right drag still orbits. Rays use `Camera:ScreenPointToRay` (`screenToRoom`,
  `planePoint`).

## Decisions and deviations (flag if wrong)

1. "show only the actions WallEdit says are legal": I hide an action when WallEdit says the wall can never take it, but
   keep `remove`, `move` and `close door` visible and dimmed when the refusal is `occupied` or `sealed`, because otherwise
   the player never sees why, and the brief asks occupied and sealed to pulse something. Hiding them would be one line in
   `WallDraw.actions` (`stateOf`).
2. The ledger line "skip Stub parts" in the selection highlights: I kept stubs (a cut wall's outline lives on the stub, and
   the task 8 Studio check expects the face to outline while cut) and added the cap with solid slabs first.
3. Remove and close door do not go through Confirm (like the item Remove); they leave the tool on with nothing selected.
4. "previous mode, then idle" is implemented as one step back per press, for the tool button too.
5. The wall tool button sits above the catalog button rather than in the belt row, because the belt row is the tier ladder of
   a selected target and is empty in idle.
6. Cut door cost is priced from the edits (`Budget.wallCost` difference), not a geometry build, so selecting a wall costs two
   `WallEdit.apply` runs (remove, close) and no more.
7. On PC the drawn run is confirmed with the Confirm button or Enter, not by tapping the ghost.

## Files touched

New: `src/shared/house/WallDraw.luau`, `WallMode.luau`, `src/shared/ui/WallModel.luau`,
`src/client/wall/WallToolController.luau`, `src/client/ui/react/WallBelt.luau`, `ToolButton.luau`,
`tests/shared/WallDraw.spec.luau`, `WallMode.spec.luau`, this report.
Changed: `src/shared/reno/Budget.luau`, `src/shared/ui/{InfoRows,LadderModel,BeltLayout}.luau`,
`src/client/{Main.client}.luau`, `src/client/ui/{Hud,UiStore,Icons}.luau`, `src/client/ui/react/ToolBelt.luau`,
`src/client/camera/{Cutaway,RoofGuard,RoomMarks}.luau`, `src/client/selection/SelectionController.luau`,
`tests/shared/{BeltLayout,LadderModel,InfoRows}.spec.luau`.
Not changed: `docs/plans/phase5.ledger.md` (the controller updates the row and the follow-ups).

## Concerns

- Nothing here ran in Studio. The input flow (dragStart position, ghost parent under the camera, BillboardGui label,
  Highlight tweens) is the main risk.
- `WallEdit.apply` on the client runs one or two `HouseGeo.build` (about 10 ms each on desktop, more on a phone) per verdict;
  throttled to every 0.12 s while dragging. Measure on a phone in task 14 or 15.
- A wall tool press while a confirm is in flight (`pending`) does nothing.
- Selecting a doorway uses the floor cell, so a doorway under a stub that is hidden behind a full wall in front may need a
  camera turn; the doorway is selectable from the stub side.
- Remove and close send straight away; a rate limit (2 per second) refusal shows as nothing (the button just stays).

## Studio checklist (task 15)

Per scope (kitchen, living, bath), touch emulator and mouse:
- Wall tool button: bottom left above the catalog button, icon only; press shows the name tag Wall and turns it accent;
  hidden in a preview and while the catalog drawer is open; drops to the belt line while placing or drawing.
- From idle, from placing, and with a tier armed: the button ends that mode and the wall tool is on. Tap again: idle.
- Tap a wall face in scope: that face outlines, three or four buttons show (remove, cut door, move; close only after
  tapping a doorway). Tap a doorway gap: blue marker, close appears. Exterior wall tap: nothing. Out of scope wall: no
  action buttons (or none that work).
- Remove on the load bearing `w_dining_kitchen` (kitchen scope): cost label includes the beam ($2,304 at start), budget bar
  previews it, wall and doorway vanish, tool stays on. Undo restores it.
- Draw: one finger drag on the floor makes a ghost run snapped to cells, axis follows the dominant direction, money label
  follows; red over a wall, an item, or one cell; release on a valid run keeps it, Confirm sends, idle after. Two fingers
  still pan, pinch and orbit while the tool is on; mouse left drag draws, right drag orbits.
- Sealed: draw a wall that would close a room without a doorway: red, release pulses the room outlines.
- Occupied: draw over an item: red, the item pulses. Press remove on a wall with a wall mounted item: button dimmed, shake,
  item pulses.
- Move: old run disappears (also on a load bearing wall), draw the new one, Confirm: one undo step puts it all back.
  Cancel mid move: the old run comes back.
- Cut door: ghost doorway 6 cells slides to legal spots only, clamps at the ends, jumps past an item; Confirm cuts it
  ($450 shown); a doorway frame appears. Close door: $380, wall returns.
- X, Backspace, Escape, still right click, Cancel: one step back each, down to idle. Opening the catalog ends the tool.
  Round end (phase change) ends it with no ghost left behind.
- Selection: a tapped face with many slabs outlines (cap 24), also when its wall is cut (stub), no stray outline on a stub
  that is hidden; the selection survives an edit elsewhere and drops when its run is removed.
- Roof stays hidden after a roof rebuild; cutaway of a freshly rebuilt wall snaps to the right state with no flash of the
  other walls.
- Strip patch preview: remove a wall, select the strip floor, replace shows $40 per metre; after both rooms' floors are
  replaced it shows $0.
- Phone and PC screenshots of the wall tool in idle, selected, drawing and door modes.

## Round 2

- placeDoor (WallToolController): now takes `force`. It returns early when the nearest spot and the snapshot are unchanged since the last run, and throttles to the eval gap (a held-back slide is replayed from onFrame via `pendingT`). Snapshot changes and the first placement force it. The first candidate is still tried before fallbacks.
- evaluateDraw gap is 0.2 s on touch, 0.12 s otherwise (InputActions.preferred, which reads PreferredInput).
- send: after a failed send, setSnapshot(snapshot) re-reads the verdict; a door ghost is then re-marked refused (red).
- Cutaway.apply: closure removed, alpha values computed inline.
- handleTap: tapping an exterior face while a wall is selected deselects.
- check.sh (cloud selene config, SKIP_ART=1): all pass. No new unit tests (client-only code).
