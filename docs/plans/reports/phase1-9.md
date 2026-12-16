# Task 9 report: Dollhouse camera

Files: src/shared/camera/CameraMath.luau, tests/shared/CameraMath.spec.luau, src/client/camera/DollhouseCamera.luau.

## Conventions
- Degrees for yaw and pitch. Yaw 0 looks along +Z; forward = (sin yaw, cos yaw) on (x, z), right = (-cos yaw, sin yaw). This is decision 4's rotation applied to the +Z vector.
- Pitch is elevation above the floor. Eye = focus - forward * d*cos(pitch), height d*sin(pitch). Target is the focus on the floor.
- quarterTurn(+1) goes to the next larger yaw on 45+90k, (-1) the next smaller; a yaw already on a snap angle moves a full quarter. The eye rotates a quarter turn about the focus (tested).
- Every function takes NaN or infinite input (or a bad state) and returns the same state object unchanged.
- pan takes the room as an argument: pan(s, room, dRight, dForward) (needed for the clamp).

## CameraMath extras (pure, tested)
default(room), ease(from, to, alpha) (short-way yaw), settled, metersPerPixel, dragToPan (pixels to meters, vertical stretched by 1/sin(pitch)), rayToFloor.

## DollhouseCamera
start(room, origin), stop(), handleGesture(e), quarterTurn(dir), onChanged(fn): unsub, getPose(), screenToRoom(x, y).
- origin is the CFrame of room-local (0,0) (PlotOrigin attribute).
- Own input: right-drag orbit 0.3 deg/px, middle-drag pan, wheel zoom (0.9 per notch), WASD pan (skipped while a TextBox is focused). Ease: exponential, tau 0.04 s (~0.12 s to settle).
- handleGesture: dragStart/drag pan, pinch zooms (factor 1/scale), orbit orbits; dragEnd returns true only if the camera was panning. tap/hold return false.
- screenToRoom uses Camera:ScreenPointToRay, so x, y are the same space as Gestures events (input.Position, no GUI inset).

## Tests
bash scripts/check.sh --fix: ALL CHECKS PASSED. CameraMath spec: 11 tests (clamps, quarter-turn from odd yaws, pose, pan direction, NaN, ease, drag mapping, rayToFloor).

## Concerns
- DollhouseCamera is untested in Studio (no Studio in this session); drag-to-finger mapping and sign of orbit are by derivation only. Verify in task 15.
- The camera does not disable character controls or set CameraType back on stop (task 13 owns that per decision 19).
- Default distance is diag*1.25 clamped to 3..14 (about 8 m for the test room); tune on device.
