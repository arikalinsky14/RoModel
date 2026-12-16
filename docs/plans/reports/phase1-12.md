# Task 12 report: Placement controller

Files: src/client/placement/PlacementController.luau, src/shared/placement/PlaceMath.luau (pure: insideGrown, nudgeAxis, stepRot), tests/shared/PlaceMath.spec.luau.

Behavior follows the brief. Notes:
- Confirm is not sent while the local check says blocked (server stays authoritative; stale snapshot could only cause a refusal, handled by staying red until the ghost moves).
- Nudge direction uses camera.getPose forward converted to room space, then PlaceMath.nudgeAxis.
- PC: ghost follows the mouse only when the mouse moved and no drag is active, so keys and nudges are not undone each frame. A tap on PC moves then confirms.
- beginMove re-hides the real model on every snapshot (the model may be recreated).
- begin during an active session ends the old one (fires onEnded(nil)).
- Blocked pulse: Highlight on furniture[id] for 0.6 s, restarted only when the overlapped id changes.
- Ghost start cell: screen centre via screenToRoom, clamped to the room, falling back to the room centre.
- Not exercised in Studio; feel check is tasks 15 and 16.

check.sh: ALL CHECKS PASSED.
