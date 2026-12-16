# Phase 2, task 28: wall flaw mark on the room face

## Change
- `src/server/house/HouseService.luau` (`collectSurfaces`): passes the negated wall model
  normal, so `SurfacePainter` puts the stain or painted-over patch on the room face.
- `src/client/renovate/RenovateController.luau` (`surfaceParts`): same negation for the client
  preview marks. This file is outside the task's file list, but it is the other caller of
  `SurfacePainter.apply` and had the same bug.
- `SurfacePainter` keeps its contract (normal points into the room).
- `RevealEffect` (mold blotches) and `Cutaway` are untouched. Both read the attributes themselves,
  so the blotches are not flipped.

## Tests
`bash scripts/check.sh --fix`: all checks passed. No new spec: both changes are on Roblox-only
code (`Vector3`, parts), with no pure function involved.

## Not verified
- Studio recheck (the `Flaw` part is on the room side and visible) has not been run.

## Noticed, not changed
- `Cutaway` fades only `Full`, `Stub` and mounted furniture. `LocalTransparencyModifier` does not
  carry to child parts, so from reading the code, `Flaw` and `MoldBlotch` children of a cut wall
  would stay visible. Worth a look during the Studio recheck.
