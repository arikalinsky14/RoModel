# Phase 5 task 8: camera, cutaway and selection (client)

Check: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS PASSED
(Lune: 708 passed). Client code is Roblox only, so nothing below the specs ran in Studio; see the checklist.

## What changed
1. Camera (`CameraMath`, `DollhouseCamera`). `CameraMath.default(zone)` now frames the bounds of the scope
   rooms (`zone.scopeRooms`, every room when the zone has none), new pure helpers `boundsOf`, `frameBounds`,
   `frame`, `fitBounds`, `panBounds`. `pan` takes a `Bounds` instead of a zone. Pan bounds are the house plus
   `LOT_MARGIN` (6 m) of yard, held inside the lot rectangle (`Zones.house.lot`; West and east have 5.85 m).
   `MAX_DISTANCE` 14 to 32 so the whole house (diagonal 20.2 m, fit 25.3) fits at the farthest zoom.
   `DollhouseCamera.setRoom(zone)` swaps the live zone without moving the pose, `reframe()` eases back to the
   scope view. Main calls `reframe()` when the phase becomes renovate.
2. Cutaway (`Cutaway`). It follows the `Wall_*` models under the Room through `ChildAdded` and `ChildRemoved`
   (one coalesced, generation guarded reconcile): rebuilt runs (HouseBuilder.update) and the start walls
   put back by a round reset (same scope or not) are picked up, models that vanish are dropped. Per wall
   flaw hooks live on the wall state now. `Cutaway.setZone(zone)` swaps the room rects (focus test) after wall
   edits; `Cutaway.rescan()` is called at renovate start as a safety. `Cutaway.start` no longer yields.
   Every run and exterior wall takes part, in scope or not; there is no greying anywhere (none existed).
   `CutawayMath.focusOf` is the area weighted centre of all rects of a room id (merged and L shaped rooms),
   `focusedRoom` keeps the previous room by its nearest rect.
3. Live geometry. New pure `src/shared/zones/ZoneView.luau` (`key`, `build(scope, edits)`: HouseGeo.build with
   the edits, new rooms, walls, clearances, surfaceInfo and scopeRooms arrays on a clone of the scope view;
   nil for malformed edits). `ZoneClient.get()` returns this live zone; `ZoneClient.setWalls(snapshot.walls)`
   (called first in Main's `applySnapshot`) rebuilds it when the edit key changes (including the reset to no
   edits) and runs `ZoneClient.onGeometry` listeners: Placement, Selection, DollhouseCamera, Cutaway, RoomMarks.
   All UI readers of `ZoneClient.get()` (todo, ladder, info card) see the live rooms too.
4. Ghosts. `PlacementController.evaluate` uses the shared `Scope` helpers: a candidate whose room exists and is
   not in `scopeRooms` hides the ghost and its outline (no ghost, `blocked` true so Confirm refuses), and
   shows it again when it comes back. A spot outside every room keeps the ghost and its out_of_bounds colour.
   `setRoom` re-evaluates a live ghost.
5. Selection (`SelectionController`, new pure `src/shared/zones/WallFace.luau`). `WallFace.parse(sid, runs)`
   maps `wall_<run>_<a|b>[@room]` to run, side and room (exterior walls: run = wall id, no side); the run set
   is the start runs plus `snapshot.walls.added`. The `isCut` lookup now uses the parsed run id (it passed
   `w_x_a@room` before). Tapping a face selects that face's parts only (`findSurfaceParts`, one Highlight per
   slab), so the other side stays plain. New API for task 9: `SelectionController.selectedWall()` and
   `wallFaceOf(id)` return `{ run, side, room, base, exterior }`. A selected face that an edit rebuilt is
   outlined again, one that is gone is dropped. Floors outline all rectangles of the piece.
   `RevealEffect` plays on every `Full` and `Full_n` part of the surface (matching the exact piece id or its
   base id), uses the slab's own normal for the blotch side, and floor shimmer plays on every `Floor_*` rect.
6. Roof. Cutaway and selection never look at the roof (Wall_ models and SurfaceId parts only). New
   `src/client/camera/RoofGuard.luau`: while the plot attribute `RoofShown` is false every Roof part also gets
   `LocalTransparencyModifier` 1 (covers late replication and parts added later), back to 0 otherwise. The
   server keeps `Transparency` and `CanQuery`. Started in Main for the own plot.
7. RoomMarks now outlines only the scope's rooms (the zone view has the whole house; the comment always said
   "rooms in scope") and names merged rooms' rects with an index.
8. Mode table: untouched (no new modes; `wallFaceOf` and `selectedWall` are the hooks for the wall tool).

## Files
Source: `src/shared/camera/CameraMath.luau`, `src/shared/camera/CutawayMath.luau`,
`src/shared/zones/WallFace.luau` (new), `src/shared/zones/ZoneView.luau` (new), `src/client/round/ZoneClient.luau`,
`src/client/camera/DollhouseCamera.luau`, `Cutaway.luau`, `RoomMarks.luau`, `RoofGuard.luau` (new),
`src/client/placement/PlacementController.luau`, `src/client/selection/SelectionController.luau`,
`src/client/renovate/RevealEffect.luau`, `src/client/Main.client.luau`.
Specs: `tests/shared/CameraMath.spec.luau` (ported off TestZone to House1994 scope views, plus frame, pan bounds,
pan to every corner), `CutawayMath.spec.luau` (House1994 runs, out of scope focus, removed run, merged room;
the TestZone cases stay, they are not touched), new `WallFace.spec.luau`, `ZoneView.spec.luau`.
Not in the brief's list: `docs/plans/phase5.ledger.md` was not edited.

## Studio checklist (task 15)
Look at, per scope (kitchen, living, bath):
- Renovate start: camera opens on the scope rooms (kitchen scope: kitchen and dining), roof not visible,
  every interior wall in front of the camera is cut to a stub, including in the bedrooms and the main wing.
- Pan (drag, WASD, two finger) to the bedroom wing, the main suite and the front lawn: the focus stops at
  the lot margin; zoom out to the maximum shows the whole house; no greyed rooms; cutaway keeps working in
  out-of-scope rooms as the focus moves between rooms (wall stands behind the focused room, cut in front).
- Camera orbit by touch twist and mouse right drag, pinch and wheel still work; zoom out limit is larger.
- Ghost: pick a catalog item, drag the ghost out of the scope into a bedroom: the ghost vanishes, Confirm does
  nothing; drag back: ghost returns blue. Drag outside the house: ghost stays (red, out of bounds).
- Wall edit (task 5 remote, until task 9 has UI; use the console or a test button): remove
  `w_dining_kitchen` as the kitchen scope. Check: the Wall model is replaced and cut again right away (no
  full wall left standing in front of the camera), the room outline merges, ghost snaps and room checks work in
  the merged room, kitchen and dining items are in scope. Undo: wall comes back and is cut again.
- Round reset with the same scope twice in a row after an edit: walls reappear and are cut (the old bug:
  Cutaway scanned once).
- Tap a wall face (living side, then the dining side of one run): only that side outlines; a cut wall can be
  tapped on the stub; a standing wall's face under a roof-less view. Selected face survives an edit elsewhere.
  Hold on a face shows the info card.
- Surprise reveal on a wall that is a face piece (`@room` ids) and on a floor: mold blotches cover every slab of
  that face and fade with the cutaway; floor shimmer covers all rectangles.
- Roof: hidden during renovate on the own plot and on neighbours; shown in lobby and showcase tour; nothing
  blocks taps or placement rays.
- Phone and PC screenshots of the first view per scope.

## Open and for review
- `DollhouseCamera` has no UI to jump to the whole house; players pan and zoom out (no text, no new control).
- The wall tool (task 9) should call `ZoneClient.get()` for the live rooms; `PlacementController.setRoom` is
  the model for refreshing a controller.
- Cutaway treats a run as one unit (its two faces cut together), as the brief says "on runs".
- A selected wall face is dropped when a snapshot arrives and its parts are not there yet (a rebuilt face may
  replicate a moment after the snapshot); acceptable, the edit changed that wall anyway.
- `SelectionController` iterates the Room's descendants once per snapshot while a surface is selected.
