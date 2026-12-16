# Task 6: Plots and room builder

Status: done.

## Changed
- `src/shared/rooms/TestRoom.luau`: frozen RoomDef, 5.4 x 4.2 m, wall 2.4, thickness 0.12, stub 0.45, walls S, N, W, E with outward normals.
- `tests/shared/TestRoom.spec.luau`: size, wall ids, outward normals, segment length and boundary, frozen.
- `src/server/plots/RoomBuilder.luau`: `build(room, origin)` returns Model `Room` with `Floor` and `Wall_<id>` models (`Full`, `Stub`, `NormalX`, `NormalZ`). Wall parts sit outward by thickness/2 and run length + 2*thickness. Normals rotated by origin rotation only.
- `src/server/plots/PlotService.luau`: `start(onAssigned)` (once, asserts), `getPlot(player)`. Slots 0..7 at x = i*400, lowest free slot, ninth player warns and gets no plot. Handles existing players, PlayerAdded, CharacterAdded (PivotTo beside the west wall, fire PlotAssigned), PlayerRemoving (destroy plot, free slot). Sets `ReplicationFocus` to the floor.
- `default.project.json`: Workspace StreamingEnabled, StarterGui ScreenOrientation LandscapeSensor.

## Tests
`bash scripts/check.sh --fix`: ALL CHECKS PASSED (rojo build included).

## Notes and concerns
- Added a `Ground` part per plot (3 m margin, top 0.1 m below the floor) so the character does not fall when spawned beside the room. Not in the brief; also a `Plots` folder in Workspace is created by `start`, and `Plot_<n>` has an extra `Slot` attribute and a `Furniture` Folder.
- `PlotAssigned` fires on each CharacterAdded only. A client script that connects after the first spawn will miss it (RemoteEvents are not replayed). Task 13 should either connect before spawn or Main should re-fire; consider a RemoteFunction/attribute fallback (`OwnerUserId` on the plot) if this shows up.
- `onAssigned` fires once per plot on assignment, not per respawn.
- `Stub` is inflated by 0.02 studs to avoid z-fighting with `Full`; the client sets its LocalTransparencyModifier to 1.
- Studio look-check is in task 15 (not run here).

## Review round 1 (decision 25)
- `assign()` sets Player attributes RoomId, PlotSlot, then PlotOrigin last, and fires `PlotAssigned` once there. CharacterAdded only moves the character. The earlier concern about missed `PlotAssigned` is resolved by the attributes.
- Room has `ModelStreamingMode = PersistentPerPlayer` and `AddPersistentPlayer(player)`; Furniture and Ground stay default.
- `RequestStreamAroundAsync` (pcall) before PivotTo, with `records[player] == record` and character rechecks.
- Slot claimed after `buildPlot` returns; CharacterAdded connected before `onAssigned`, which runs via `task.spawn`; connection stored in the record and disconnected on leave; warn on WaitForChild timeout; Floor lookup asserted.
- RoomBuilder: only N and S walls extend by 2*thickness; Stub inflates outward and upward only (0.02 studs), same length as Full.
- Checks: ALL CHECKS PASSED.
