# Task 19: Touch twist and tilt

Replaced the Gestures `orbit {dx, dy}` event with `twist {degrees}` and `tilt {dy}`.

- Gestures: twist is the change of the a-to-b finger line angle (atan2 in screen space, wrapped to -180..180, new `twistDeadZone` = 0.5 degrees, reference updated only on emit). Tilt is midpoint vertical movement with the existing `orbitDeadZone`. Both come from `tick`. Pinch and one-finger drag unchanged. A twist is skipped when the fingers are nearly coincident.
- Camera: `handleGesture` maps twist to `orbit(t, +degrees, 0)` and tilt to `orbit(t, 0, dy * DEG_PER_PIXEL)`. Mouse keeps `orbitPixels`.
- Sign choice: screen y grows downward, so clockwise finger rotation gives positive degrees. `orbitPixels` lowers yaw when content is dragged right (counterclockwise room turn seen from above), so a clockwise twist raises yaw: the room turns with the fingers as if grabbed. Tilt keeps the mouse sign (moving down raises pitch). Not verified in Studio.
- Consumers: no other src code used "orbit" gestures. PlacementController and SelectionController handleGesture only match their own event types.
- Tests: new twist (clockwise, wrap past 180, dead zone), tilt (down and up), pinch alone cases.

Files: src/shared/input/Gestures.luau, tests/shared/Gestures.spec.luau, src/client/camera/DollhouseCamera.luau.
