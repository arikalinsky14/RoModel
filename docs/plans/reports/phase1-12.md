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

## Review round 1 fixes
1. Hud:isOver(x, y) added (PlayerGui:GetGuiObjectsAtPosition, filtered to the HUD gui, visible and drawn). Mouse-follow skips it.
2. nudgeAxis snaps yaw to the nearest 90 degrees with a +1 degree bias; spec covers 45/135/225/315 with +-1e-6.
3. PC: a click inside the ghost confirms at the current cell; elsewhere it only moves.
4. Session counter; stale InvokeServer replies dropped; move, rotate, nudge, cancel ignored while pending (stop() still ends).
5. moveToPoint clamps to the room rect.
6. Hud HOLD_REPEAT 0.2.
7. Hit test also casts to the plane at half the item height; dragStart uses the touch start point; the grab offset uses the floor point at the start.
8. Start cell from ViewportPointToRay at the viewport centre.
9. restoreReal restores each part's previous LocalTransparencyModifier.
10. Touch: taps inside the ghost are consumed and ignored.
11. A session ending mid-drag swallows the drag until dragEnd.
12. Assembler resizes cloned mesh parts to the piece size before computing the pivot offset (Model templates are not resized).
