# Task 22: Studio functional pass

Run on Ari's PC in Roblox Studio (Rojo synced, Studio MCP), device emulation 667x375 (touch)
and 1920x1080 (mouse). Screenshots are in `phase2-22/`.

## Setup
| Check | Result |
| --- | --- |
| Branch `claude/nice-gates-szlgef`, Rojo synced, Studio MCP | PASS |
| `scripts/check.sh` | PASS. Format check fails on this Windows checkout only because of CRLF line endings |

## Results
| Check | Result | Screenshot |
| --- | --- | --- |
| New React HUD mounts | FAIL, fixed as task 24, then PASS | `hud-667-idle.jpg` |
| Icon story (`IconStory = true`) | PASS (debug grid clips at phone height) | `icon-story.jpg` |
| Idle HUD coverage well under 25%, no nudge arrows on touch | PASS | `hud-667-idle.jpg`, `hud-1920-idle.jpg` |
| Room chips: top centre, Kitchen at start, tap moves camera and flips chip, wall cut | PASS | `chips-dining-667.jpg` |
| Chips hide while placing or previewing at 667 | PASS | |
| Tap selection of wall, floor, item; outline; tap empty deselects | PASS | |
| Belt states for cabinet, wall, floor; locks and clean check | PASS | `belt-s3-667.jpg`, `belt-s3-1920.jpg`, `belt-floor-1920.jpg` |
| Belt clear of undo, redo and commit controls at 667x375 | FAIL, fixed as task 25, then PASS | `preview-overlap-667.jpg` |
| Belt press and long-press without errors | FAIL, fixed as task 26, then PASS | |
| Option pickers: paint swatches, reface prices, refinish | PASS | `picker-667.jpg`, `picker-reface-1920.jpg`, `picker-refinish-1920.jpg` |
| Confirm, undo, redo, budget figures | PASS | |
| Inspector report: four rows, all tick after fixes; clipboard then catalog pulse | PASS | `report-667.jpg`, `report-all-done-1920.jpg` |
| Info card: mouse hover and touch hold | PASS | `infocard-s3-hover-1920.jpg`, `infocard-kw-1920.jpg`, `infocard-s3-hold-667.jpg` |
| Mold surprise on replacing the west wall, no second reveal after undo and redo | PASS | |
| Draft receipt layout | FAIL, fixed as task 27, then PASS | `receipt-667-broken.jpg`, `receipt-over-1920-broken.jpg` |
| Report and receipt never open together; tap away or chip closes receipt | PASS | |
| Wall stain visible from inside the room | FAIL, fixed as task 28, then PASS | |
| Budget states Under, Near, Over | PASS | `budget-near-1920.jpg` |
| Wall snap flush on the west wall, move along it, rotate unsnaps | PASS (west wall driven; other walls rely on specs) | |
| Placement across the doorway or outside the room refused; corners and both rooms accept | PASS | |
| Camera turned: walls facing the camera stay cut | PASS | `yaw-turned-1920.jpg` |
| Timer expiry during a replace preview ends it cleanly | PASS | |
| Locked: every remote returns `time_up`; catalog toggle gone; undo and redo greyed; tap, R, Ctrl Z, Ctrl Y do nothing | PASS | `locked-1920.jpg` |
| Paint marks on a cut-away wall, placed and previewed | FAIL (found in the task 28 recheck), fixed as task 29, then PASS | `floating-mark-1920.jpg`, `recheck-29-preview-cut-1920.jpg` |
| Remove from the belt | PASS | |
| Painted-over stain, then refinish: report row ticks | PASS | |
| Starting surface colours and materials match the zone data (worn and damaged shade darker) | PASS | |
| Cabinet damage looks: sagging part visible on s3 | PASS (grime and scuff are very subtle, see notes) | `cabinets-close-1920.jpg` |
| Pointer moving along the top bar while placing leaves the ghost still | PASS | |
| Panning across the doorway flips the room chip (keyboard pan) | PASS | |
| Belt sits bottom centre at 1920 | PASS | |
| Holding Rotate repeats in 15 degree steps | PASS | |

## Not run
- Hover card clearing when the input type switches between mouse and touch: the simulator did not
  give a clean switch.
- Lock card held with the mouse on desktop: an implementer noted the hover timer may clear it
  after 0.3 s. Not confirmed. Touch hold works.
- Haptics need a phone (task 23).

## Notes for the phone check (taste, not failures)
- The catalog drawer at 667x375 shows about one card; price and swatches need a scroll.
- An open report covers undo and redo at 667x375.
- Belt prices are small grey text and hard to read over the scene.
- The mold reveal is hard to see from the default view because that wall is cut away.
- No landing segment on the budget bar while placing (known follow-up).
- Grime and scuff on cabinets are hard to see even zoomed in.
- The avatar stands on the plot, and a navy strip runs along the kitchen floor edges (likely shadow).
