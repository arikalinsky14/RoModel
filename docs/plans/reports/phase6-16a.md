# Phase 6 task 16a report: Ari's taste check notes

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes (unit tests included);
`python3 scripts/engine_test.py` 148 passed, 0 failed (place version 40). Nothing was tested in Studio.

## Per item

1. Continuous zoom. `CameraMath.blendWeight` (smoothstep, 1 at EYE_ENTER 4 m, 0 at EYE_LEAVE, now 7 m, was 5.5)
   drives `blendPose` and `eyeBlendedPose`: the dollhouse pose slides into the eye pose, in dollhouse mode
   and in eye mode, so entering and leaving have no snap. DollhouseCamera: entry starts from the eased
   dollhouse pose, leave picks up from the eased eye pose, the old `current = zoomed` snap is gone.
   `CameraMath.stepFactor` halves wheel and pinch steps from 3 m to 8 m. Ceilings fade in with the blend
   (`CeilingGuard.setFade`, driven from DollhouseCamera.onChanged in Main). Hysteresis and the enter at
   under 4 m are unchanged. The roof was already hidden by RoofGuard during renovate, so only ceilings fade.
   Specs: weight ends and monotonic, no pose jump at enter and leave, per-step movement bound, step factor.
2. Light through ceilings. Cause I believe (not reproduced, no Studio): a shown ceiling got its transparency
   changed before its CastShadow, and the new fade made partial states possible. `CeilingGuard.apply` now
   sets CastShadow first, visibility second, and a ceiling casts only from fade 0.5 up. Assumption: CastShadow
   is independent of LocalTransparencyModifier. I did NOT make hidden tour ceilings keep casting: that would
   shade the rooms in the overhead and dollhouse views. If the leak persists in Studio, the next suspect is a
   shadow-map frame of lag on LocalTransparencyModifier changes, which this cannot fix from code.
3. Close X: 44 point target at the bottom right of OptionPicker, icon only, calls
   `RenovateController.cancelPreview` (same as the HUD cancel: no change, disarms). The scroll area shrinks to
   make room.
4. Names: new pure `shared/ui/OptionNames` (id to one line, swatch name for reupholster). Mouse hover shows
   the name tag above the chip (PreferredInput = KeyboardAndMouse); touch shows it after 0.35 s held, and the
   release of a held press does nothing. A drag that scrolls the row cancels the hold.
5. Popcorn: `BotVoter.popcornCeilings` and `popcornTerm` (minus 0.06 at two or more, 0.03 at one, same size as
   the ceiling plus) in the content term. Popcorn is already last in the refinish list and bots never choose it
   (specs added). There is no separate "design score" beyond BotVoter content, so that is where it lives.
   Side effect: an untouched start house now rates 1 star not 2 at zero noise (the kitchen start ceiling is
   popcorn). Two older specs were updated for it (BotContent, BotVoter).
6. Walks: `TourPath.standPoint` rewards depth past the room entry (outdoor rooms excluded, the deck speed spec
   needs that). Bath walks now come within 0.19 of half the room width of the centre (was 1.2). Door leaves swing
   to the side the walk spends less time on (`TourDoors.plan`), and `DoorSwing.fadeNear` hides a swung leaf
   within 1.5 m of the camera (called each frame from TourCamera). Specs: depth in TourPlan, leaf side and hide
   distance in TourDoors.
7. Roof in frame: RoofGuard already hides the toured plot's roof for the whole tour (set when the slot starts),
   and the before clone has no roof, so the roof in frame was most likely neighbouring roofs. The overhead orbit
   is now pitch 62 (was 50) and 1.05 times the scope diagonal (`TourShot.overheadState`, applied through the new
   `DollhouseCamera.setView`). Spec: pitch, tighter than the dollhouse frame, still fits.

## Concerns for Studio

- The blend distance range (4 to 7 m) and pitch 62 are by feel, not tried on screen.
- The 0.35 s press and hold and the picker name tag position need a phone check.
- Item 6 depth changes every walk's route: re-check pacing and the 1.3 m/s cap by eye.
- Not done, by brief: loading screen walk-throughs.
