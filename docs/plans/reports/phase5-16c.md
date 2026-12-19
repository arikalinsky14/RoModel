# Phase 5 task 16c report: Ari's Studio notes, walls and structure

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes (stylua, selene, luau-lsp, rojo, Lune, engine place build). The engine spec was not run (no cloud run from here): the controller runs `python3 scripts/engine_test.py`.

## 1. Floor items no longer block wall removal
- `WallEdit.removeRun` refuses `occupied` only for hung items (mount other than floor). A floor item with `wall == runId` is listed in a new `Outcome.detach`. `WallEdit.apply` then frees each one: the nearest cell (3x3 around its old centre, nearest first; only its own cell when decor sits on it) where `Grid.check` passes in the new geometry, wall and face cleared. If none fits the edit is refused `occupied` naming it. This was needed: l4 (armoire) cannot keep its exact cell, because flush to the wall and cell centred differ, and it then overlapped the floor lamp l5.
- `HouseState.editWall` records the detach as item changes (before with wall ref, after without) in the same history entry as the walls change, so undo restores the wall ref and redo detaches again. Saved placements are just the item list, so they follow. Bots passed unchanged.
- decision 11 in `docs/plans/phase5.md` amended.
- Specs (`tests/shared/WallEdit.spec.luau`): removing w_living_entry in the living scope succeeds with l4 in place, l4 loses wall and face and stays within one cell, undo restores wall, face and cell, redo detaches again. The "hung item still blocks" case is the existing bath towel bar test (b7).
- Files: `src/shared/house/WallEdit.luau`, `src/shared/house/HouseState.luau`.

## 2. New wall invisible
- Root cause (found by reading; I could not reproduce in Studio): the server builds `Wall_w_add_N` fine (the existing engine spec already found `Wall_t_wall`, and surfaces/paint are not involved). The client `CutawayMath.cutSet` treats every interior wall as "behind or in front of the focused room": it orients the stored normal away from the focused room's centre and cuts the wall when the eye is on that side. A free standing wall inside the focused room borders only that room, so it is classed as "in front" whenever it sits between the room centre and the camera. It is then cut to its 0.45 m stub (16b made this per part, but the rule is the same), which reads as no wall, while the room floor highlights still react.
- Fix: `HouseBuilder` sets a `Rooms` attribute (comma list of the rooms the faces look into) on every `Wall_` model; `Cutaway` reads it into `WallInfo.rooms`; `CutawayMath.cutSet` never cuts an interior wall whose rooms are only the focused room (`CutawayMath.onlyRoom`). Walls shared with another room, and walls of other rooms, cut as before.
- Specs: `tests/shared/CutawayMath.spec.luau` ("a wall only the focused room looks into stands ..."). `tests/engine/HouseBuilder.engine.luau` now asserts for `Wall_t_wall` (before any cutaway): Full and Stub parts exist, every part Transparency < 1 and LocalTransparencyModifier 0, the tallest Full is wall height, Interior is true and Rooms names at least one room.
- Files: `src/server/plots/HouseBuilder.luau`, `src/shared/camera/CutawayMath.luau`, `src/client/camera/Cutaway.luau`.

## 3. Outline ignores stray walls
- `CellOutline.close(cells, gap, blocked?)` now repeats until nothing more fills (so the corner or junction cell of a bent free standing wall, which has a filled wall cell on one side, is taken in) and never fills a `blocked` cell. `RoomMarks` passes the floor cells of rooms outside the scope as blocked, so walls to non-scope rooms stay outside the outline. Doorways and walls between scope rooms stay inside as before.
- RoomGraph unchanged (4-connected floor cells). Specs: `CellOutline.spec` (bent stray wall gives one loop, with a doorway too; wall to a blocked room is not filled), `RoomGraph.spec` (a wall with a gap of one cell or more, and a free wall with gaps at both ends, do not split a room; closing the gap does; a closed loop with a doorway makes its own room; opening one corner does not).
- Files: `src/shared/camera/CellOutline.luau`, `src/client/camera/RoomMarks.luau`.

## 4. Structure tab in the catalog
- The wall tool button is gone. `CatalogTabs`: the `door` tab became `structure` (always present, icon only via `Icons.structure`); `CatalogTabs.tabOf` maps door items to it. The tab starts with a "Wall" card (icon, name, no price) that fires the new `Hud.onWallPick`; Main arms wall drawing (`armWallTool`, same teardown the old button did) and the drawer closes.
- Selecting a wall face in idle mode: `WallToolController` subscribes to the store, works out `WallDraw.actions` once per (target, snapshot) and writes `UiStore.wallActions`. `ToolBelt` appends those buttons (remove, cut door, close door, move; costs, dim when refused, shake, name tags on press and hover) after the surface tiers in the same row. `WallToolController.actOnSelection`: remove sends at once; move and cut door arm the wall tool on that run and continue as if selected there; a refused button pulses its cause. Close door only shows when a doorway is selected, which still happens in the armed wall tool (tap a doorway there), where `WallBelt` still shows the old action row.
- Mode table in `docs/plans/phase5.md` rewritten for the new rows.
- Removed dead `BeltLayout.wallToolBottom` and its spec. `Doors.spec` now expects the structure tab.
- Files: `src/shared/ui/CatalogTabs.luau`, `src/client/ui/Hud.luau`, `src/client/ui/Icons.luau`, `src/client/ui/UiStore.luau`, `src/client/ui/react/ToolBelt.luau`, `src/client/ui/react/WallBelt.luau`, `src/client/wall/WallToolController.luau`, `src/client/Main.client.luau`, `src/shared/ui/BeltLayout.luau`, tests `CatalogTabs`, `Doors`, `BeltLayout`.

## Open concerns
- Item 2 root cause is a diagnosis from code, not a Studio repro. If the wall is still invisible, check the `Rooms` attribute on `Wall_w_add_N` and the Cutaway warn output.
- A start interior wall that only the focused room sees (a jog in one room) now never cuts; none were checked in Studio.
- Items 2 (client) and 4 (UI) have no Lune coverage (Roblox globals); needs a Studio look: the Wall card, the merged belt row width on a phone, the wall tool still entering from a selected wall for move and cut door.
- Doorway selection and close door remain only inside the armed wall tool.
- A freed floor item can shift by up to one cell from its flush spot.
