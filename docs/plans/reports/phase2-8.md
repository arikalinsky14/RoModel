# Phase 2 task 8: Wall snapping in play

Changed
- `Grid.spanInFace` extracted; used by `Grid.check` and `PlaceMath.wallSnap`; new spec. Comment on the nil narrowing branch in Grid.check; PlaceMath.spec comment fixed (rot 21).
- `World.placementCFrame(origin, p, footprint, zone)` added; `itemCFrame` kept (no remaining users, left for task cleanup).
- PlacementService: Place/Move take `wall`, bad_args unless nil or a string of at most 32 chars; model pose uses placementCFrame and re-poses when `wall` changes.
- PlacementController: ghost snaps in moveToPoint (drag, tap, mouse move) via wallSnap, then a local Grid.check of the snapped placement; failing check shows unsnapped. Nudge along the wall keeps the snap, any step across it unsnaps; rotate unsnaps. Nudges and rotates never re-snap (only moveToPoint snaps), so no separate suppress flag. beginMove starts snapped. confirm sends wall.
- SelectionController rotate sends Move with explicit nil wall.

Tests: scripts/check.sh ALL CHECKS PASSED.

Notes
- A snapped candidate that fails only by overlap also shows unsnapped (and its red state comes from the unsnapped check).
- Unsnapping rounds the cell to the nearest to the flush centre; a rotate of a stored wall item via SelectionController uses that stored cell, so it can sit up to 0.05 m off the wall.
- Studio check deferred to task 22.
