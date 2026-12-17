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

## Round 1
- M1: `snapSuppressed` flag in PlacementController. Rotate and a nudge off the wall set it; drag, drag start and tap or click moves clear it; mouse hover moveToPoint skips snapping while set. Comment moved next to the flag. Reset on session start and finish.
- M2: my round 0 edit had not applied; sync now re-poses on `wall` change (`or current.placement.wall ~= p.wall`).
- S1: `World.itemCFrame` deleted.
- S2: `PlaceMath.rotateOffWall(zone, footprintOf, placements, p)` clears wall, turns about the derived centre, steps the cell opposite the face normal up to 3 cells until Grid.check passes; nil if none. SelectionController uses it (Context gains `room`, Main passes TestZone). Spec: 0.9 x 0.58 cabinet rotates at K_N and KD_1. There is no shake effect in the code, so a failing rotate silently stays put.
- N1: dead `if not w and wall` branch removed.
- check.sh: ALL CHECKS PASSED.
- The locked-tier shake planned for task 16 can be reused later for a rotate that finds no fit (now silent).

## Round 2
- M1: removed the `snapSuppressed = false` line from setCell, so rotate and nudge keep the flag. Only moveToPoint(explicit) and session begin/finish clear it.
- Nits: split the World.placementCFrame comment; fixed the K_N comment in PlaceMath.spec.
