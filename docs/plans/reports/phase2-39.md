# Task 39 report

- `PlaceMath.rotateOffWall` takes an optional `delta` (default 6). `PlaceMath.dragTarget` takes optional `currentWall` with 0.1 m hysteresis; the candidate loop now scores every wall and picks the best after.
- `PlacementController.rotateBy` on a wall-snapped ghost calls `rotateOffWall` with no placements (overlaps ignored), delta 6, 1 or -1. A pass leaves the ghost unsnapped, snap suppressed. If no step up to 3 cells passes, it unsnaps and rotates in place, so Grid.check marks it blocked (red). Drag passes the current wall.
- Tests: rotate by 6 and 12 from K_N flush (unsnapped, Grid.check ok); corner (0.2, 3.95) gives K_N with currentWall K_N and K_W with nil. The 0.15 m hysteresis release case is not covered by a spec.
- Checks: all pass. Studio recheck not run.
