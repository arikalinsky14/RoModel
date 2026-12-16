# Task 17: Surface selection

Changed: `src/client/selection/SelectionController.luau`, `src/client/camera/Cutaway.luau` (`isCut(wallId)`, true while the wall's goal is cut), `src/client/Main.client.luau` (context gets `roomModel` and `cutaway`; outside the brief's list, needed to wire the controller).

- One ray with an Include list rebuilt per tap: furniture, floors, stubs and the Full part of uncut walls (flaw parts have no SurfaceId and CanQuery off, so they are never hit). Nearest hit wins, so furniture in front of a surface wins by ray order. A furniture part behind a wall from the camera is not selectable; that is the nearest-hit rule.
- `select(id)` takes item ids or surface ids (`wall_*`, `floor_*`); `selected()` returns the surface id, so Main sets `UiStore.target` and the Hud goes to selected.
- Highlight: Blueprint outline, FillTransparency 1, Occluded depth, on the Wall_ model or the floor part.
- Floor tap with a selection deselects (idle); tap on any other target selects it; empty tap deselects.
- Move, Remove and Rotate handlers return early for a surface target; setSnapshot does not drop a surface selection.
- No unit tests (Roblox-only code). Studio check deferred to task 22.
- Check: ALL CHECKS PASSED.
