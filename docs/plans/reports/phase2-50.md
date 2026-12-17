# Task 50 and 51 Studio checks

Interior walls cut by the focused room (decision F13), and the More button (F14).

1. Play solo. Default view: the kitchen is focused, so the kitchen and dining shared wall stands at
   full height as the kitchen's far wall. Exterior near walls are still cut.
2. Orbit 180 degrees around the kitchen: once the camera is on the dining side, the shared wall
   drops to a stub (it now sits between the camera and the kitchen).
3. Pan slowly from the kitchen into the dining room. The focus switches only once the view centre is
   about 0.75 m into the dining room: no flicker while panning across the doorway.
4. With the dining room focused from the kitchen side, the shared wall is a stub.
5. Tap a standing interior wall: it selects. Tap a cut one: it does not (SelectionController uses
   Cutaway.isCut).
6. Placement: drag a cabinet next to a standing interior wall; it still snaps flush, and taps on the
   floor behind a standing wall still reach the floor.
7. The top-left button shows three dots; tapping it opens the same theme sheet.

## Results (Studio pass on Ari's PC, 6f0af7a)

PC Play Solo, plus the phone default view. Screenshots in `phase2-50/`.

| Step | Result | Notes |
| --- | --- | --- |
| 1 Default view: shared wall stands | Pass | Also stands in the iPhone 16 default view (`../phase2-49/phone-start.jpg`). |
| 2 Orbit to dining side: stub | Pass | Cut at camera yaw -37 to -164, standing at 3, 45, 90, 154. |
| 3 Pan into dining, switch about 0.75 m in, no flicker | Pass | Switched between 0.47 and 0.85 m into dining, and between 0.73 and 1.14 m back into the kitchen. One change each way. |
| 4 Dining focused from kitchen side: stub | Pass | |
| 5 Tap standing wall selects, cut wall does not | Pass | Tapping where the cut wall was selects the floor or far wall behind. The visible stub itself still selects Wall_KD_1. |
| 6 Cabinet snaps flush by standing wall; taps behind reach floor | Pass | Ghost snapped flush, facing into the kitchen. A click on the standing wall's face placed the cabinet on the dining floor behind it (then undone). |
| 7 Three-dot button opens the theme sheet | Pass | PC. |
