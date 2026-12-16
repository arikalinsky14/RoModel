# Phase 2 task 7: Back-to-wall snapping (pure)

## Changed
- `Grid`: added `facingRot`, `wallFace`, `center`; `check` now resolves wall-flush placements
  (bad_args for non-string or unknown wall, wrong facing rot, span outside the face;
  out_of_bounds when the cell centre is in no room or the wall does not face that room).
  Existing placements' wall-flush centres are used for overlap tests.
- `PlaceMath.wallSnap`: nearest wall face of the ghost's room, back extent within 0.25 m,
  rot within 3 steps (circular), span inside the face segment.
- `PlacementState`: `place`/`move` take trailing `wall: any`; copy and snapshot carry `wall`;
  perpendicular cell normalized to the cell nearest the derived centre.
- `PlacementService` passes `nil` for the new trailing arg (Luau needs the argument); task 8 wires the remote.
- Tests added in the three spec files.

## Results
`bash scripts/check.sh --fix`: ALL CHECKS PASSED.

## Notes
- `wallFace` returns a (Vec2?, Vec2?, Vec2?) triple, nil triple when not facing the room.
- `wallSnap` measures the back edge as the rotated footprint's extent toward the wall (equals the
  back edge at the facing rot), and requires the whole span inside the face, so no snap beside a doorway.
- Gap accepted on either side of the face (within 0.25 m), so slight penetration still snaps.
