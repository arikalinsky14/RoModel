# Task 10: Wall cutaway

Status: done.

Files: src/shared/camera/CutawayMath.luau, tests/shared/CutawayMath.spec.luau, src/client/camera/Cutaway.luau.

- CutawayMath.cutSet(walls, eyeX, eyeZ) returns an entry per wall id, true when dot(normal, eye - mid) > 0. Non-finite eye or wall numbers cut nothing. Spec covers the four default views (yaw 45: S,W; 135: N,W; 225: E,N; 315: E,S), NaN or infinite eye, eye inside the room.
- Cutaway.start(roomModel) waits for each Wall_<id> Full and Stub (10 s timeout, warns and skips), sets every Stub to LocalTransparencyModifier 1, evaluates once with a snap, then subscribes to DollhouseCamera.onChanged. Wall midpoint comes from Full.Position (world, outer face centre), eye from getPose, so everything is world space.
- Throttle: re-evaluates only when the eye moves more than 0.25 studs on the floor plane (about 0.6 degrees of orbit at default distance). This is the "cheap equivalent" to the 1 degree yaw rule and also reacts to pans and zoom.
- Fade: TweenService cannot reliably tween LocalTransparencyModifier (not a serialized property), so Cutaway owns a per-frame lerp on RenderStepped over 0.15 s, connected only while a fade runs.
- Mounted items: Furniture sibling of Room is scanned for MountedOn = wallId when the cut set changes and when furniture is added; all BaseParts fade with the wall.
- CastShadow on a cut wall's Full goes false at once and is restored on uncut and on stop.
- stop() disconnects everything, cancels the fade and restores all walls.

Checks: bash scripts/check.sh --fix ends ALL CHECKS PASSED.

Concerns: not exercised in Studio (needs-ari batch). The camera require uses a relative string ("./DollhouseCamera") per decision 24.
