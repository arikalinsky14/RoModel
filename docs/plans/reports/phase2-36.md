# Task 36: Rooms in scope on the floor

Status: done. Check passes (stylua, selene, luau-lsp, rojo build, Lune tests).

## Changed
- New `src/client/camera/RoomMarks.luau`: `start(zone, origin)` builds once, `stop()` destroys. Folder `RoomMarks` in workspace (client only, never replicated). Per room: four flat SmoothPlastic parts in Theme.world.outline (0.06 m wide, 0.005 m high, lifted 0.003 m, inset 0.03 m, Transparency 0.15) and one invisible name part at the room centre with a Top-face SurfaceGui (Theme.fontBold, white, TextTransparency 0.25, soft dark stroke, part width is a third of the room width, LightInfluence 0, Active false). All parts Anchored, CanCollide/CanTouch/CanQuery off, CastShadow off.
- `src/client/Main.client.luau`: removed the RoomChips require and mount; `RoomMarks.start(TestZone, origin)` right after `Cutaway.start`. Main has no teardown path, so nothing calls `RoomMarks.stop()` yet.
- Deleted `src/client/ui/react/RoomChips.luau`, `src/shared/ui/RoomChips.luau`, `tests/shared/RoomChips.spec.luau`. Only the React chips used the pure helper (camera and Main did not), so all of it went.
- Left `Icons.room` in `src/client/ui/Icons.luau` (now unused; not in the brief's file list).

## Notes
- Cutaway: marks sit on the floor inside the room rect, inset from the wall, so no cut wall stub covers them. Nothing special needed.
- Selection raycasts use an Include filter, so the marks are never hit regardless of folder.
- Old docs/reports mention RoomChips; not edited.

## Studio checks
- Both rooms show an orange outline, no z-fighting with the floor, and the name flat near the centre.
- Name reads upright from the default camera angle; if mirrored or rotated 90 degrees on the Top face, rotate the label.
- Name fits the part and does not look too faint on the light floor.
- Tapping or dragging over marks still selects and places normally.
- Orbit and cut walls: marks stay visible; items placed on top cover them.
- Room chips no longer appear.
