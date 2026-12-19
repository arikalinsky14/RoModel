# Phase 6 task 14d: Studio recheck of task 15d

Test and report only, no game code changed. Studio Play, phone emulator `iphone_7` (666x374, PreferredInput Touch), one `rojo serve`, Rojo Connect then Accept. Commit under test `fa4bb91`, except the first showcase run (`2fca1ae`). Real 15 s houses. Frame times and camera data come from a RenderStepped logger injected at runtime (not in the repo). Many checks are data only; where nothing was seen on screen this says so.

## Summary

| # | Check | Result |
|---|---|---|
| 1 | Spikes over 33 ms in showcases | Mostly pass: cuts 24 to 27 ms, a few single spikes of 43 to 51 ms |
| 2 | y -3000 clone and lift | Lift is exact by data; y -3000 only spot checked |
| 3 | No hidden or roof-only houses | Partly checked; one possible 1 s window; skip test not done |
| 4 | Own house keeps wall shadows | Pass by data |
| 5 | Ceiling picker and chips | Not done |
| 6 | Bath walks | Fail |
| 7 | Doors, stain, lit before view, ceilings and sun | Not proven or not rechecked |
| 8 | Debug attributes cleared, console | Pass |

## 1. Frame log

`2fca1ae` (one showcase): 65 to 69 ms at every house cut. On `fa4bb91` these are gone. The likely reason is the 15d round 2 `WallEdits` fix (unedited houses now build their clone ahead); I did not prove it.

| Run (`fa4bb91`) | Spikes over 33 ms | Cut frames | p99 / max |
|---|---|---|---|
| Bath | 51 ms once, when a clone starts building mid house | max 24 to 27 ms | not recorded for the showcase alone (session p99 22, max 51) |
| Kitchen A (own house first, deck items) | none | max 23 to 26 ms | 18.6 / 28.6 ms |
| Kitchen B (deck floor restain) | none in the tour (47 ms after it ended) | not broken out | 18.8 / 47 ms |
| Kitchen C (deck items) | 48 ms at a clone build start, 43 ms at the cut to the own house (house 4) | | |

Tour start (first 3 s): max 27 to 28 ms in the two runs broken out. Before-to-after switch: max 25 to 33 ms. The "finishing it in the cut frame" warning never appeared.

## 2. y -3000 and lift

- Lift: 5 lifts checked (every house of one showcase plus one more). Clone and plot bounding box centres differ by 0.0000 studs in x and z, and the bottoms match (y -1.43). The clone is 6.5 studs shorter than the plot, which I take to be the roof; not checked.
- y -3000: screenshot `01` (during the tour lead) shows only roof and ground. In the data the hidden clone's centre projects inside the view a few times during the lead, at about 3000 studs; the ground should cover it. One screenshot does not rule out every angle. A one frame jump at the lift was not checked by eye.

## 3. Hidden or roof-only houses

- The house being shown: at most 112 of about 800 parts hidden during the walk (cutaway and ceilings), never the whole house.
- The next house: its real parts are all hidden about 1 s before its turn. In the bath run its centre was on screen in 2 samples (0.9 s and 0.4 s before the cut) at about 500 studs, so an empty plot may be visible for about 1 s. Not confirmed by screenshot. No such sample in kitchen B.
- Skipping mid showcase (debug skip) and then checking the real house: not done.

## 4. Own house as house 1

After the tour, the own plot's visible parts with `CastShadow` off are only glass, cracks and flaws, the same as another plot (14 against 15). 32 more have it off while hidden by the cutaway. Not checked by eye.

## 5. Ceiling picker

Not done. A ceiling can only be picked in eye mode, and eye mode needs a zoom. Mouse wheel input from the Studio MCP and from computer use did not zoom the dollhouse camera, and I had no way to send a pinch.

## 6. Bath walks

| House | Start yaw (first eye level sample) | Walk |
|---|---|---|
| 1 | 135 | about 2.3 m (0.3 m/s), then parked about 5 s |
| 2 | 91 | about 2.3 m (0.3 m/s), then parked about 5 s |
| 3 | 109 | does not move, turns on the spot for about 11 s |
| 4 | 112 | 0.58 to 0.6 m/s, back and forth in a small area |

- Start facing spreads only 44 degrees over four houses. All walks that move end at the same spot.
- Glances and turning: yes. Upward tilt: none seen (at most 6 degrees).
- Target was about 0.7 m/s: not met.

## 7. Doors, stain, lit before view, sun

- Doors: walks rarely pass a doorway now. Real doors swung per house in the bath: 0 of 8, 0 of 8, 1 of 12, 1 of 9. In one kitchen showcase: none of 11 or 12 real doors, and 1 of 12 in one before view clone. So "doors swing in every house" is not proven.
- Ceiling stain decal, lit before view, sun through ceilings: **not rechecked** in this pass.

## 8. Console and attributes

- `RoundFast=true` and `RenovateSeconds=600` set in Edit were both nil on the server after Play started (no `KeepDebugAttributes`).
- No game script errors in the console. `rbxassetid://203785492` still logs "Asset type does not match" three times. The only other error was from my own test script.

## State left behind

Play stopped, Studio in Edit mode, device simulator off, debug attributes nil. The place was not saved. `rojo serve` is no longer running.

## Screenshots (`phase6-14d/`)

`01` overhead during the tour lead.
