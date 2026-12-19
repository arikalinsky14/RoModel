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
2. Light through ceilings. Likely cause (not reproduced, no Studio): shadow-map lag or slab rebuild timing,
   not the order of the two writes (the writes happen in one frame, so their order cannot show on screen).
   `CeilingGuard.apply` still sets CastShadow first, visibility second, and a ceiling casts only from fade 0.5 up. Assumption: CastShadow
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

## Round 2 (Opus review changes)

1. BotVoter.content passes the scope zone to `popcornTerm` (was the live zone, which after a wall edit is
   the HouseGeo zone without startSurfaces and surfaceInfo, so the dock vanished). Spec: a wall-edited
   snapshot keeps the dock (open-plan gain stays at most 0.15). Header comment now says an untouched house
   carries the dock.
2. Ceiling fade and cutaway come from camera height, not from `setShown`. New `CameraMath.ceilingFade(y,
   ceilingY)`: 0 at or above the ceiling plane, 1 from 0.3 m under it. `DollhouseCamera.ceilingFade()` and
   `underCeiling()` (eye mode and height under WALL_HEIGHT) feed Main's `updateCeilings`, run on onChanged and
   onEyeChanged. Zooming out of eye mode lifts the camera, so the ceilings fade to 0 as it passes the plane
   and the cutaway resumes then, before slab tops can show or pop at 7 m. `setShown` is no longer called for
   the own plot; the showcase path is untouched (it still suspends the cutaway on eye change).
3. TourShot.overheadState distance clamps to at least EYE_LEAVE (and at most the default view, itself at
   least EYE_LEAVE). Spec asserts `blendWeight(o.distance) == 0` for kitchen, living, bath.
4. `CameraMath.default` never returns a distance under EYE_LEAVE (bath was 6.04 m). Spec covers every scope.
   Because tours and the round reframe go through `default`, every view after a tour is outside the blend.
5. Ceiling fade from eye height vs WALL_HEIGHT (see 2). Spec: 0 above, 1 well under, falls monotonically
   while the camera rises.
6. BotPlanner spec asserts no plan action refinishes a ceiling to popcorn across the seeds.
8. docs/plans/phase6.md mode table now says "past EYE_LEAVE (7 m)".
9. Item 2 above restated (shadow-map lag or slab rebuild timing).

Nits: OptionPicker bumps holdToken on unmount and clamps the tag x to the picker width; DoorSwing.fadeNear
takes the nearer of the two distances and calls `hides` once; CeilingGuard caches slabs per plot (dropped on
any tagged add or remove, so a slab tagged before it is parented under its plot could be missed until the
next add or remove); DollhouseCamera carries the eye look pitch into the blend after leaving eye mode and
into a re-entry, cleared once the zoom is out of the blend. OptionPicker hooks stay `any`: the codebase
types every React hook as `any` (`local useState: any = React.useState`), so there is no typed form to use.

10. Names in the store: new `Parts.nameTags` (one tag per view, one line, `tagBg`/`tagInk`). CardsView and
    GridView attach it to every item card, the Wall card and every grid tile: mouse hover when PreferredInput
    is KeyboardAndMouse, a 0.35 s touch hold (OptionNames.HOLD_SECONDS) shows it and the release of that hold
    picks nothing (`consumed()` swallows the one Activated). A scroll drag cancels the hold. Picker (category)
    cards already read their name in the footer and got no tag.
11. PreviewMarks deleted (with its spec), not wired. The controller already hides every Flaw part (and its
    decals) in the "after" preview and redraws the marks the new look still has through SurfacePainter and
    `Look.surface`. Hiding only removed marks would draw the surviving ones twice, so the decision function
    has no job. The 16b report mentions it as unwired; that stays true of history only.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` ALL CHECKS PASSED;
`python3 scripts/engine_test.py` 148 passed, 0 failed (place version 41). Nothing tried in Studio.

Studio checks for Ari: zoom out of eye mode (no slab tops, no pop, walls cut again once above the ceiling);
store name tags on a phone (hold) and mouse (hover), tag position near the top edge of the dock; the
bath opens at 7 m now (a wider first view than before).
