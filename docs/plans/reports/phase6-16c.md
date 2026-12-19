# Phase 6 task 16c: Studio recheck of Ari's taste fixes

Test and report only, no game code changed. Commit under test `beea057`. All 164 scripts in Studio matched
the files on disk (content hash) after `rojo serve` plus Connect. Studio Play with mouse, and the
`iphone_7` emulator for press and hold. Rounds shortened with the debug menu. Numbers come from a
PreRender logger injected at runtime (not in the repo). Metres and degrees.

## Summary

| # | Check | Result |
|---|---|---|
| 1 | Zoom into eye view and back | No jump between modes and no slab tops. Three things still make it feel uneven (below) |
| 2 | Sun through ceilings | No leak frames in the kitchen or bath showcase. Not reproduced |
| 3 | Picker close X, names on hover and hold, store cards and grid | Pass |
| 4 | Popcorn last in ceiling refinish | Pass |
| 5 | Clean preview | Pass on the bath ceiling stain. The mildew wall cannot be cleaned (below) |
| 6 | Walks, doors, overhead, bath default view | Mostly pass. The own roof shows at showcase start, and one bath walk stayed near the door side |
| 7 | Cuts and console | Kitchen cuts 17 to 28 ms. Console clean apart from the known asset message and my own probe errors |

## Issues to fix

1. **Own roof at showcase start.** For about 2 s after renovate ends, the camera looks down on the
   player's own house with its roof on and the star bar already up. Seen in both rounds
   (`10-roof-at-showcase-start.jpg`). The overhead orbit itself had no roof in 474 logged kitchen frames,
   nor in the bath overhead screenshot.
2. **Dead wheel notches when zooming out of eye view.** After zooming well in, the first 5 notches out
   changed nothing. From the code: eye zoom goes down to `MIN_DISTANCE` 3, the blend is flat under 4, and the
   step is halved there, so about 5.5 notches are dead and about 16 are needed to leave.
3. **One-time zoom hint reads as a jump.** On the way in, the hint nudge moved the camera from 7.56 to 8.31 to
   7.56 (x coordinate; about 1.4 m of travel each way) within about half a second, in the middle of scrolling.
4. **Stepped wheel motion.** Each notch finishes in about 0.1 s and then the camera rests. The largest single
   frame moves were about 0.6 m. A longer ease would smooth it (feel call for Ari).

## Detail

### 1. Zoom
- Positions change monotonically in and out (apart from the nudge); zooming out retraces the way in.
- Ceilings began fading in as the camera height passed under the ceiling plane (2.4 m) and were gone again
  above it. Walls were cut again after zooming out.
- Resting on a notch just under the plane leaves the ceiling partly transparent (modifier 0.31). Under fade
  0.5 it shows without casting a shadow, as coded.
- Eye view can open facing a wall cabinet from very close (`02-eye-view.jpg`).
- Pinch was not tested: the MCP cannot send two touches. It uses the same zoom code as the wheel.

### 2. Light
- Per frame, no ceiling was more than half visible with shadow casting off, in either showcase. This checks
  the flags, not the rendered shadow map, so a one-frame engine lag would not show in it.
- A video of the kitchen showcase was recorded on this PC:
  `%LOCALAPPDATA%\Roblox\tmp-capture-storage\mcp\B580EA05-822B-4335-98B7-A14F24390E52\wob-404976000509.mp4`
  (temporary folder, not committed, not reviewed frame by frame: no tool here to extract frames).

### 3 and 4. Picker, names, popcorn
- X at bottom right closed the preview with no change and no spend.
- Mouse hover showed names on colour swatches, ceiling textures and store grid tiles.
- Phone: holding an option or a store card showed its name; releasing picked nothing.
- Ceiling refinish lists knockdown, then popcorn.
- On the phone the score panel covers part of the open store's top edge (the last score row overlaps it).

### 5. Clean and mildew
- Bath ceiling water stain: the Clean preview hid it, cancel brought it back.
- The score line called "Mildew" is the bath wall `wall_w_baths_bed3_a@bath`. Clean is locked on it (damaged)
  and I found no mark part on it: the wall is only a darker mauve. If Ari pressed Clean on a mark they call
  mildew, it was most likely the ceiling stain, which now previews correctly. Ari should say if not.

### 6. Showcase
- Kitchen walks go well into the room (screenshots). The bath spans x 0 to 3: three of four walks reached x 0.4,
  the fourth stayed between x 2.5 and 3.8, so it barely entered.
- A room door was within 1.5 m in front of the camera for at most 11 frames per house (about 0.2 s).
- Bath default view is the dollhouse view, outside the eye blend.
- The player's avatar stands on the lawn beside the house during renovate and at showcase start.

### 7. Frames
- Kitchen cut frames 17 to 28 ms.
- Other spikes: kitchen 37 to 79 ms (the 68 and 79 ms ones about 2 s after a house starts, in the overhead
  orbit); bath 35, 39, 70 and 71 ms (cut frames not listed separately there). Studio on a PC, so not a phone measurement.

## Screenshots (`phase6-16c/`)

01 zoom blend, 02 eye view, 03 zoomed back out, 04 close X and hover name, 05 popcorn name, 06 grid hover,
07 phone hold in picker, 08 phone hold on store card, 09 kitchen overhead, 10 roof at showcase start,
11 bath walk, 12 to 14 bath stain before, Clean preview, after cancel.
