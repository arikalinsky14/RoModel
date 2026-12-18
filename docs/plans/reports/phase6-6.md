# Phase 6 task 6: Eye mode camera

## Changed
- `src/shared/camera/CameraMath.luau`: pure eye state. `Eye` type, `scopeRoomAt`, `enterEye` (only under EYE_ENTER with
  the focus inside the room), `eyeLook` (pitch clamped EYE_MIN_PITCH..EYE_MAX_PITCH, yaw wraps), `eyeMove` (position
  clamped inside the room, EYE_MARGIN 0.25 m from walls), `eyeZoom`, `eyeLeaves` (zoom past EYE_ENTER), `leaveEye`
  (dollhouse state at the last yaw, the pitch from before, standing point as focus), `eyeInRoom`, `eyePose` (EYE_HEIGHT),
  `easeEye`, `eyeSettled`.
- `tests/shared/CameraMath.spec.luau`: 7 new specs (thresholds, scope lookup, pitch and yaw, position clamp, pose, leave,
  ease).
- `src/client/camera/DollhouseCamera.luau`: eye mode in the one camera. Zooming in (wheel or pinch) under 4 m with the
  focus in a scope room enters; zooming out past 4 m leaves; `reframe`, `stop`, `orbit(true)` and a wall edit that removes
  the room also leave. Eye input: one finger drag looks (touch, grab style), right drag looks (mouse, head style), wheel
  and pinch zoom, WASD and arrows walk at 2 m/s inside the room, Q and E turn. Pose eases like the dollhouse. New API
  `isEye`, `onEyeChanged(fn(on))`, `onEyeHint(fn)`. `getPose` and `getFocus` return the eye so Cutaway, placement and
  `screenToRoom` (Camera:ScreenPointToRay, floor hits below the horizon) keep working.
- `src/client/camera/Cutaway.luau`: `setSuspended(on)`: no wall is cut while suspended (eye mode).
- `src/client/Main.client.luau`: eye listener calls `CeilingGuard.setShown(plot, on)` and `Cutaway.setSuspended(on)`; the
  roof is untouched (stays hidden). The first-time hint calls `hud:pulse("zoom")`.

## Checks
check.sh (selene config cloud, SKIP_ART) all pass. Not run in Studio or the engine.

## Concerns
- There is no zoom control in the HUD, so `hud:pulse("zoom")` does nothing yet (Hud.pulse ignores unknown names). A zoom
  button named "zoom" needs adding to Hud; the hint fires once, when zooming in under 6 m inside a scope room.
- Entering and leaving snap (no transition ease between dollhouse and eye pose).
- Mode carry over: selection, placement and wall tool state are not touched by the camera. Wall tool and placement taps
  that raycast the floor still work from the eye, but ceiling picking and ceiling ghosts are task 7.
- Dollhouse zoom needs a wheel or pinch step to enter: a focusRoom fit that ends under 4 m (small bath) does not enter on
  its own.
