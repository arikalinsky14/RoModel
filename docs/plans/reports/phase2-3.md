# Phase 2 task 3: two-finger rotate by twist or slide

Changed:
- `src/shared/input/Gestures.luau`: new `slide {dx}` event and `lockDistance` config (default 15 px).
  From pair formation it accumulates twist arc (radians times half finger distance), pinch distance
  change, midpoint dx and dy. Nothing is emitted until the sum passes lockDistance, then the largest
  locks (ties go twist, pinch, tilt, slide). Twist or pinch lock emits both twist and pinch; tilt
  and slide locks emit only themselves. Each keeps its dead zone (slide uses `orbitDeadZone`).
  Lock clears when the pair breaks or on reset. Movement made before the lock is emitted in one go
  on the lock tick, since the emit references stay at the pair start.
- `src/client/camera/DollhouseCamera.luau`: `slide` turns yaw by `-dx * DEG_PER_PIXEL` (0.3).
- `tests/shared/Gestures.spec.luau`: new tests for each required behavior; the twist wrap test now
  rotates 20 degrees about the midpoint through 180 (a 1 px move no longer passes the lock).

Slide yaw sign: yaw changes by `-dx * DEG_PER_PIXEL`, the same as mouse orbit (`orbitPixels`), so
fingers sliding right lower yaw and the room follows the fingers. (Twist stays +degrees.)

Tests: `bash scripts/check.sh --fix` reports ALL CHECKS PASSED.
Unsure: whether the slide direction feels right on a device; flip the sign in `handleGesture` if not.
