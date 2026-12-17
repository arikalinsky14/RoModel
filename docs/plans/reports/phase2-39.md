# Task 39 report

- `PlaceMath.rotateOffWall` takes an optional `delta` (default 6). `PlaceMath.dragTarget` takes optional `currentWall` with 0.1 m hysteresis; the candidate loop now scores every wall and picks the best after.
- `PlacementController.rotateBy` on a wall-snapped ghost calls `rotateOffWall` with no placements (overlaps ignored), delta 6, 1 or -1. A pass leaves the ghost unsnapped, snap suppressed. If no step up to 3 cells passes, it unsnaps and rotates in place, so Grid.check marks it blocked (red). Drag passes the current wall.
- Tests: rotate by 6 and 12 from K_N flush (unsnapped, Grid.check ok); corner (0.2, 3.95) gives K_N with currentWall K_N and K_W with nil. The 0.15 m hysteresis release case is not covered by a spec.
- Checks: all pass. Studio recheck not run.

## Round 2

- Added pure `PlaceMath.rotateFree(zone, p, footprint, delta)`. It rotates about the cell centre. For each wall face of the ghost's room that is parallel to the turned front edge (local -Z), faces the same way as the face normal, and is within 0.1 m of it, it steps the cell opposite the normal until the front gap is at least 0.45 m (up to 6 cells, Grid.check with no placements must be ok). If no step fits, it returns the plain in-place rotation. Non axis-aligned fronts are never touched.
- `PlacementController.rotateBy` uses it for an unsnapped ghost (the case where rotateOffWall had already unsnapped it).
- Specs added: hysteresis release (0.05 m from K_W with currentWall K_N gives K_W); K_N cabinet rotated 6 then 6 ends with rot 12, ok, front gap at least 0.45 m; free middle cabinet rotates in place for 6, 12, 3; a ghost far from walls is unchanged. The 15 degree non-aligned case is only covered by the middle-ghost rot 3 turn, not by a near-wall spec.
- Checks: `SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix` all pass. Studio recheck not run.
