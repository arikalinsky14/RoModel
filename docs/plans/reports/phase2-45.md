# Phase 2 task 45 report

## Changes
- `PlaceMath.dragTarget` now wraps a local `dragCore`. With snap suppressed, a free result whose
  front edge is parallel to, facing and within 0.1 m of a room face is recomputed as if snap were
  allowed (item turns to face out). The front-facing test is one shared local helper,
  `frontAgainstWall`, also used by `rotateFree`.
- `FloorLabel.rotationForYaw(yaw) = (270 - yaw) % 360`. `RoomMarks` keeps every name label and
  updates `Rotation` from a RenderStepped yaw compare (camera look vector in the zone frame,
  write only when yaw changes by at least 1 degree).
- Specs: new dragTarget case (K_N, rot 12 snaps to rot 0 on K_N; rot 0 stays free); FloorLabel
  at yaw 45 (225), 135 (135), 300 (330). The older "clamps a free ghost" spec no longer asserts
  `wall == nil` for rot 0, because a front facing the wall now snaps by design.

## Tests
`SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix`: all checks passed.

## Not verified
Studio recheck (label legibility at default and orbited yaw, PC hover after R) not run here.
`PlacementController.moveToPoint` needed no change, since `dragTarget` handles the case.
