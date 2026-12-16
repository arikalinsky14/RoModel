# Phase 1 task 8: Gestures and input actions

Status: done. All checks pass (`bash scripts/check.sh --fix`).

Files: src/shared/input/Gestures.luau, tests/shared/Gestures.spec.luau (13 cases), src/client/input/InputActions.luau, this report.

Gestures
- `Gestures.new(config?)`, `feed(id, phase, x, y, t)`, `tick(t)`, `reset()`. Defaults in `Gestures.defaults` (tap 0.25 s / 10 px, drag 10 px, hold 0.4 s, pinch dead zone 0.002 of scale, orbit dead zone 0.5 px).
- Events carry a `type` field. `dragStart` dx,dy is movement since begin; `drag` dx,dy is since the previous event; `dragEnd` dx,dy is 0.
- Unknown phases, NaN or infinite x/y/t, nil ids, stray end/move never error. A duplicate begin closes the lost touch first.
- Two fingers: pinch (ratio since last pinch event) and orbit (midpoint delta since last orbit event), each only above its dead zone; the reference only advances when the event fires, so slow movement accumulates.
- Lifting one of two fingers leaves the survivor ignored (no drag, tap or hold) until it lifts. A third finger is ignored. A finger beginning when two are live is not tracked.
- Hold fires once, suppresses tap. Drag beats hold if movement passes the threshold first.
- Note: if a client feeds each finger's move separately, a pinch then a reverse pinch can appear when both fingers move together. Net scale is 1 (tested). Consumers that care can batch moves per frame.

InputActions
- `preferred()` maps `UserInputService.PreferredInput` to "Touch" | "KeyboardAndMouse" | "Gamepad" (anything else is KeyboardAndMouse). `onPreferredChanged(fn)` returns a disconnect function.
- `bindKey(action, keys, fn, modifiers?)`: ignores gameProcessedEvent, requires every modifier in `modifiers` to be held (`IsKeyDown`); rebinding an action replaces it. `unbind(action)`.
- No shared modules required, so no instance-path requires. Not unit tested (needs Roblox); analyzed clean with luau-lsp.

Unsure: modifiers are exact keys (pass LeftControl; RightControl is a separate key). A bare key binding also fires while modifiers are held (Z fires on Ctrl+Z); task 13 may want to guard that.

Review round 1 fixes
- Pair moves only record positions; pinch and orbit are emitted from `tick(t)` once per tick when a pair finger moved. Consumers must call tick every frame (RenderStepped). This removes the pinch-then-reverse-pinch noise noted above.
- Pinch skipped when distance <= 1e-3 px, reference kept.
- New "cancel" phase: no tap; a drag gets dragEnd at its last known position.
- Survivor of a pair may start a new drag past the drag distance from where it was when the other finger lifted; never taps or holds.
- NaN id ignored. `Event` is a tagged union on `type`.
- InputActions: modifiers are logical ("Control" | "Shift" | "Alt", either side); a bare binding does not fire while any is held. This supersedes the earlier "Unsure" note.
