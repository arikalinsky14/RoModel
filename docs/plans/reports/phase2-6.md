# Phase 2 task 6: Zone in the world

Status: done (Studio check not run, no Studio MCP; controller collects it for task 22).

## Changed
- `src/server/plots/RoomBuilder.luau`: builds `Floor_kitchen` and `Floor_dining` (SurfaceId `floor_<roomId>`) and one `Wall_<id>` model per wall with `RoomId`, `Interior`, plus `SurfaceId` `wall_<id>` on `Full` and `Stub`.
- `src/server/plots/PlotService.luau`: `TestZone` rename; ReplicationFocus uses `Floor_kitchen`.
- `src/server/placement/PlacementService.luau`, `src/client/Main.client.luau`: `TestZone` rename; Main passes `origin` to `Cutaway.start`.
- `src/client/camera/Cutaway.luau`: works in room-local meters, passes the focus and each wall's `interior` flag to `cutSet`. Wall face midpoint is the part centre pulled back by half its thickness, so it matches the pure math's face line. It re-evaluates on every pose change (a superset of yaw changes and focus moves over 0.25 m; the eye also moves with zoom and pitch, so a focus threshold alone would miss cuts).
- `src/client/camera/DollhouseCamera.luau`: `getFocus(): Vec2` and `focusRoom(roomId)` (target becomes `CameraMath.fitRoom`; unknown id does nothing).
- Nits from task 5: `CameraMath` params `room` renamed `zone`; `CutawayMath` header says interior test uses the owning room's face line; new spec case in `tests/shared/CutawayMath.spec.luau`.

## Part layout (zone-local meters, t = 0.12, i = 0.15)
- Floors, top at y 0, thickness t, z from -t to 4.2+t: kitchen x -t..5.475, dining x 5.475..9.75+t. They meet at the interior wall's centre line, so the doorway has floor and nothing overlaps.
- Exterior walls (thickness t, outside the inner face): K_W and D_E run z 0..4.2 with no extension. Z-normal walls (K_S, K_N, D_S, D_N) extend at each end: by t at the zone edge, by i/2 at the inside end. So K_S/K_N span x -t..5.475, D_S/D_N span x 5.475..9.75+t. That closes both outer corners (corner square z -t..0 at x -t..0 is covered by the south wall's extension) and the strip behind the interior wall's ends (x 5.4..5.55, z -t..0 and 4.2..4.2+t), with abutting, non-overlapping faces.
- Interior walls KD_1 (z 0..1.65) and KD_2 (z 2.55..4.2): thickness i, x 5.4..5.55 (centre 5.475), full height, 0.9 m doorway between. Their ends touch the S/N wall parts.
- `endExtension` assumes every inside end of a Z-normal wall meets an interior wall (true for TestZone). RoomBuilder asserts exactly two rooms.

## Tests
`bash scripts/check.sh --fix`: ALL CHECKS PASSED. New spec: TestZone at yaw 45, zone view cuts D_S,K_S,K_W; after `fitRoom` to dining (yaw kept) it cuts D_S,K_S,KD_1,KD_2.

## Concerns
- No visual check of corners or the doorway; reasoned geometry only.
- luau-lsp wrongly flagged `local a: number, b: number = 0, 0` followed by conditional reassign (number? error); worked around with `if` expressions.
