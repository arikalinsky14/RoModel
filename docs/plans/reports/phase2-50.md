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
