# Phase 6 task 16e: Studio recheck of 16d and 17

Test and report only, no game code changed. Commit under test `b9f45c3`. Studio Play with mouse on a PC,
rounds 1 (kitchen) and 3 (bath), phases moved with the debug remote. Numbers come from a per frame logger
injected at runtime (not in the repo). Metres.

How the code got into Studio: not Rojo Connect. The computer-use approval for clicking the plugin was not
answered, so a temporary copy of the saved place had its Rojo managed trees replaced from a `rojo build`
(166 scripts; content hashes of the changed files matched disk). `RoModel.rbxlx` was not modified.

## Summary

| # | Check | Result |
|---|---|---|
| 1 | Lobby and brief walk-through, hand-off | Pass |
| 2 | Own roof hidden from the first showcase frame | Pass |
| 3a | Every wheel notch out of eye view moves | Pass |
| 3b | Glide | No stall or reverse. Speed steps up on each notch when scrolling fast (feel call) |
| 3c | Eye hint pulses a control | **Fail.** It never moves the camera, but it pulses nothing |
| 4 | Bath walks reach the room middle | Pass, 0.08 m from centre in all four houses |
| 5 | Cuts and console | Cuts 24 to 32 ms (one 51 ms), console clean apart from the known asset message |

## Open

1. **The eye hint is silent.** `DollhouseCamera.onEyeHint` has no subscriber anywhere in `src`. `fcc6aaf`
   removed the `hud:pulse("zoom")` subscriber from `Main.client.luau` when the camera nudge came in; 16d removed
   the nudge and did not put the subscriber back. The comment at `Main.client.luau:237` still describes the nudge.
2. **Mildew wall cannot be cleaned** (found in 16c, no code for it changed since). Clean is locked on
   `wall_w_baths_bed3_a@bath` because it is damaged. Not re-tested here.

## Detail

### 1. Lobby and brief (`01` to `04`)
- Five loops in one lobby, five different routes (26.5, 4.7, 11.7, 5.2 and 22.7 m), eye height 1.60.
- Speed: 0.600 m/s steady, 0.56 to 0.57 averaged over a loop. The only slower seconds are the ease at the start
  and end of a loop; the fifth loop's start is the longest (0.06, 0.17, 0.29, 0.39 m/s over its first 4 s).
- All 14 ceilings shown, 8 of 8 lights on, own roof never visible, in 244 samples.
- Doors: swung during the walk (9 of 12 pivots differed from closed); all 12 matched the server's after hand-off.
- Countdown, names and brief card read clearly. The brief card covers the middle of the view.
- Loop cuts 21 to 23 ms. Frames: median 16.8, p99 18.6, max 38.8 ms.
- Hand-off into renovate: dollhouse pose from the first renovate frame and still after 120 frames, ceilings 0 of
  14, roof hidden. That first frame took 60 ms. Some doors are then hidden because their walls are cut away.

### 2. Showcase roof (`07`)
- Round 1 (3715 frames) and round 3 (3720 frames): no frame showed a roof on the plot under the camera,
  including the first frame and the lead on the own house.

### 3. Zoom (`05`, `06`)
- Out of eye view: 14 notches, every one moved the camera. First notch 0.20 m, second 0.69 m, then 0.8 to 1.8 m.
- Into eye view: 13 notches move, further ones do nothing (the new eye zoom floor, expected).
- One notch: largest frame step 0.18 m at most, 95 percent of the way in about 0.5 s, no reverse.
- Four notches 150 ms apart: motion never stops, but per frame speed jumps at each notch (about 0.07 to 0.2 m
  per frame), so fast scrolling has a slight pulse.
- Eye view can still open very close to a wall cabinet (`05`), as in 16c.
- Pinch not tested: the MCP cannot send two touches.

### 4. Bath walks (`08`)
Round 3, one walk per house. Centre of the bath is (1.5, 4.2).

| Plot | Closest to centre | Time inside the bath |
|---|---|---|
| 0 | 0.08 m | 7.6 s |
| 3 | 0.08 m | 7.4 s |
| 2 | 0.08 m | 7.4 s |
| 1 | 0.08 m | 7.5 s |

### 5. Frames and console
- Showcase cut frames: round 3, 24 to 32 ms. Round 1 had 43 ms at the start and 51 ms at the first house cut.
  Showcase p99 about 19 ms. Studio on a PC, so not a phone measurement.
- Console: only `rbxassetid://203785492 failed due to: Asset type does not match requested type`.

## Screenshots (`phase6-16e/`)
01 and 02 lobby walk, 03 brief, 04 renovate hand-off, 05 eye view, 06 zoomed back out, 07 showcase start,
08 bath walk.
