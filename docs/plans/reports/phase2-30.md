# Task 30: Drag clamps to rooms and snaps with auto-rotate

## Changed
- `src/shared/placement/PlaceMath.luau`: new pure `dragTarget(zone, p, footprint, rot, allowSnap)`
  returning `cellX, cellZ, rot, wall`. Picks the room under p, or the nearest room rect. With
  `allowSnap`, snaps to the nearest face (perpendicular distance to the inner face, clamped at 0 so a
  point inside the wall counts as touching) within `footprint.z / 2 + 0.35`, turns to `facingRot`,
  and takes the along-wall cell clamped inward so the width fits the face; the perpendicular cell is
  `Grid.snap` of the flush centre. Each wall candidate is verified with `Grid.check` (no other
  items), so a wall result is never `bad_args` or `out_of_bounds`. Faces shorter than the item, or
  with no fitting grid cell, are skipped. Otherwise a free result: centre clamped by the rotated
  AABB half extents (exact for any rot, incl. 45 degrees), cell rounded inward.
- `wallSnap` and `SNAP_*` removed (only the controller and its tests used them).
- `src/client/placement/PlacementController.luau`: `moveToPoint` uses `dragTarget`; `snapAt` removed.
  Drag and tap clear suppression first, hover passes `not snapSuppressed`. A snap now shows even when
  overlapping (red, other item pulses via `evaluate`). Rotate/nudge/`unsnap` untouched.
- `tests/shared/PlaceMath.spec.luau`: old wallSnap tests replaced by dragTarget tests covering every
  listed case plus a sweep of points x rots x snap on/off that must pass `Grid.check`.

## Results
`SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix`: all checks pass.
Studio check (drag to each wall by touch and mouse) not done here.

## Notes
- Tie-break between faces: smaller perpendicular distance.
- A point in the doorway gap near KD_1/KD_2 snaps to the nearer face end, clamped along the segment.

## Round 2
- `wallCandidate` now rejects a face when the point is more than 0.1 m beyond its span along the
  wall (no candidate); the 1e-3 out-of-span score term is gone, score is the perpendicular distance.
  Doorway points (5.2, 2.1) and (5.47, 2.1) stay free with rot 0.
- Nits: typed `lo`, `hi`, `along`, `cx`, `cz`; `alongCell` computed once; comment on the score
  return; `fixedFootprint` moved to module level; comment that the room-middle fallback cannot occur.
- Test added: doorway points free, (5.2, 1.6) snaps to KD_1, (-0.05, -0.05) snaps.
- The earlier note about a doorway point snapping to the nearer face end no longer applies.
