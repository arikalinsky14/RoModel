# Task 38: Studio check of tasks 30 to 37

Run in Roblox Studio on Ari's PC (repo folder `C:\Users\arika\Documents\GitHub\RoModel`, branch
`claude/project-thread-26fcdk`, Rojo synced, Studio MCP). Device emulation 667x375 (touch) and
1920x1080 (mouse). Run each section in dark mode, then flip to light with the gear and recheck the
look items. Screenshots go in `phase2-38/`. Fix anything that fails as task 39 and up.

## Setup
- `git pull`, `rojo serve`, open `RoModel.rbxlx`, connect Rojo, Play.
- Output window: no errors or warnings at join (DataStore warnings are silenced in Studio).

## Placement (task 30)
1. Catalog, pick a 60 cabinet. Drag it toward each wall: K_W, K_S, the free ends of K_N, KD_1 and
   KD_2 from the kitchen, and D_S, D_N, D_E and both KD faces from the dining room. Each time it
   turns to face out and sits flush, with no part inside the wall. Same by mouse hover and click.
2. Drag the ghost into a wall and past it: it slides along the wall, never into it.
3. Drag through the doorway between the rooms: the ghost crosses freely, no jump to a wall end.
4. Drag onto an occupied stretch of K_N: the ghost snaps and turns red, the blocking cabinet
   pulses. Slide it along to the free end: it turns blue; confirm.
5. Rotate (button and R) on a snapped ghost: it steps off the wall and stays unsnapped until the
   next drag. Arrow keys still nudge on PC; no nudge buttons on screen anywhere.

## Theme and settings (tasks 31, 32)
6. First join: dark (slate panels, cream text, orange Confirm). No light flash before it.
7. Gear (top left, after undo and redo): sheet with sun and moon, current one orange. Tap sun:
   everything repaints light at once (top bar, to-do panel, belt, picker, info card, drawer, key
   caps, tags). Tap moon: back to dark.
8. Set light, stop, Play again: still light. (Needs Studio API access on; if it is off, note it and
   check on a published copy later.)
9. Gear sheet and catalog drawer never show together; tapping outside the sheet closes it.

## HUD layout (task 33)
10. 667x375: undo, redo, gear top left; timer pill top centre; budget top right with the to-do
    panel under it; belt bottom left; rotate, X and Confirm bottom right. Nothing floats in the
    middle. Nothing overlaps (watch the belt name tag against the to-do panel, and the drawer
    against the info card).
11. Watch the timer for 20 s: only its digits change; nothing beside or under it moves.
12. 1920x1080: same layout, larger. Confirm is the only large button and glows while placing.

## Points (task 34)
13. To-do panel: star and a +number, rows Doors, Counter, Floor, Stain (or the report names) with
    +values; no 800, no design line, no Under/Near/Over word.
14. Reface s3 and confirm: the door row ticks, fades, leaves; the header counts down.
15. Spend past the budget (replace K_W twice or several cabinets): a red minus tag appears at the
    end of the budget bar. Undo back under: it goes.
16. Do all four fixes: the panel hides. Stop and rejoin mid-round: nothing animates at join.

## Belt and sticky tools (task 35)
17. Tap s1, then Clean: Clean turns orange, its name shows above it for about 1 s, cabinets Clean
    fits get an orange outline. Tap s2: the preview moves to s2. Tap the floor: nothing happens.
18. Confirm: Clean stays orange; tap s5: preview starts straight away. Tap a target Clean does not
    fit: it selects and Clean disarms.
19. Re-tap Clean, X, Esc, undo, redo, catalog: each disarms. A long press during a preview shows
    the info card and keeps the preview.
20. Each belt button and the catalog button show their name on press. No $ or $$ chips.

## Rooms (task 36)
21. No room buttons. Kitchen and Dining have a thin orange floor outline and their names on the
    floor, readable from the default camera (not mirrored or sideways). Taps through the names
    still select the floor.

## Reface (task 37)
22. Select s3, Reface: the chips show honey oak doors with brass handles (raised, shaker with bar,
    shaker with knob). Pick one and confirm: the new door matches the chip colour. Note how much
    brighter it looks than the grimy neighbours; clean s1 and s2 and compare.
23. Repaint a cabinet, then open Reface on it: chips take the new paint colour.

## Results (run on Ari's PC, Studio emulator iphone_7 667x375 touch and hd_1080 mouse)

Code was mirrored from `src` into the open place by script (byte-for-byte match), not by the Rojo
plugin, which was not connected. Screenshots are in `phase2-38/`.

| Check | Result | Notes |
|---|---|---|
| Setup | pass with notes | No script errors. Console shows Studio DataStore warnings (API access off) and 3x `ContentId 203785492` asset type failures (id not in `src`) |
| 1 wall snap | pass | All 8 walls and both KD faces, tap and hover: flush (back edge on the wall face, 0.29 m from centre), facing out. In corners the side wall can win by a few cm, so the cabinet turns sideways |
| 2 slide along wall | pass | Drag past K_W and K_S stays flush and slides |
| 3 doorway | pass | Free crossing both ways |
| 4 occupied stretch | pass | Red on K_N; free end blue; confirm works. Pulse not captured in stills. At the K_W corner the counter lip overlaps s1 by about 2 cm and stays blue |
| 5 rotate | FAIL | Rotate and R turn in place; the ghost does not step off the wall, so it can face into the wall, stay blue and be confirmed. Arrow keys nudge; no nudge buttons |
| 6 first join dark | pass | `phone-hud-dark.jpg`. The budget figures (cream, no panel) are nearly invisible on the light sky |
| 7 theme switch | pass | `phone-hud-light-settings.jpg` |
| 8 theme persists | not testable | Studio API access is off |
| 9 sheet vs drawer | pass | Tap outside closes the sheet |
| 10 layout 667 | pass | Drawer shows one card; price and swatches need a scroll |
| 11 timer | pass | Label does not move |
| 12 layout 1920 | FAIL | Belt overlaps the catalog button (`pc-belt-over-catalog.jpg`) |
| 13 to-do panel | pass | |
| 14 door fix | pass, with a defect | Row leaves, header 289 to 228. The door showed +84 but gave +61, and the other rows then moved up (76 to 84, 68 to 76, 61 to 68) |
| 15 over budget | pass | Red tag -466, gone after undo |
| 16 all fixes | partly | Panel hides. Rejoin not testable in one Studio session |
| 17 sticky preview | pass | Tapping bare kitchen floor previews Clean on the floor (the floor fits Clean) |
| 18 confirm keeps tool | FAIL | Outlines stay armed but the Clean button turns grey and locked for the item just cleaned, and re-tapping it does not put the tool down (`phone-clean-locked-after-confirm.jpg`). A tap on s5 previews; a non-fitting s4 disarms |
| 19 disarm and long press | FAIL | X and undo disarm; long press keeps the preview. Re-tap fails after confirm (see 18). Opening the catalog does not disarm (only picking an item does). Esc opens the Roblox menu and does not cancel. Redo not exercised with something to redo |
| 20 name tags | pass | Catalog, Clean, Rotate seen; not every button was captured. No $ chips |
| 21 room names | FAIL | Outlines fine; names render as unreadable speckle at both sizes (`pc-room-name-zoom.jpg`). Raising them off the floor did not help |
| 22 reface chips | pass | Three styles with prices; brightness is left to Ari's taste |
| 23 repaint then reface | pass | On s4 (s3 repaint is locked because its door is broken) |

Likely causes: 5 `PlacementController.rotateBy`/`unsnap` keeps the cell; 12 `ToolBelt.luau` or
`BeltLayout.luau` PC position; 14 `TodoModel.build` takes positional receipt lines
(`FixFactor ^ i`); 18 and 19 `ToolBelt.luau` returns on `b.locked` before the re-tap disarm;
19 Esc is reserved by Roblox (`PlacementController` and the key cap); 21 `RoomMarks.luau` name
size and pale colour on a pale floor.

## Recheck (task 43)

Code at `5a9fd77` mirrored into the open place by script. Screenshots in `phase2-38/`.

| Check | Result | Notes |
|---|---|---|
| 1 corners | pass, note | Drag (phone) and hover (PC) along K_N stay on K_N into the corner; the cabinet turns onto the side wall once the pointer is within about 0.2 m of it, as task 39 specifies. `recheck-phone-corner.jpg` |
| 5 rotate, phone | pass | On all walls tried, rotate turns, then steps off; never faced a wall |
| 5 rotate, PC | FAIL | After R, mouse hover keeps the rotation and does not re-snap, so hovering against another wall leaves the front in the wall, blue. A click placed a cabinet facing into D_E. `recheck-pc-rotate-hover-wall.jpg` |
| 6 budget readable | pass | On a panel, dark and light. `recheck-phone-hud-dark.jpg` |
| 12 PC belt | pass | Belt starts at x 78, catalog ends at 73. Switching emulator size during Play is not possible in Studio; only fresh sessions at each size were checked |
| 14 to-do rows | pass | All +84; fixing the door took the header from 336 to 252; other rows unchanged. Task 44 is built while Ari's pick is still pending |
| 18 retap disarms | pass | After confirming Clean and Reface. `recheck-phone-retap-disarm.jpg` |
| 19 catalog, keys | pass | Opening the drawer disarms; Backspace and still right click cancel placement and preview; right drag orbits; key cap reads Bksp. `recheck-pc-keycaps.jpg` |
| 21 room names | FAIL | Sharp and not mirrored, but sideways from the default camera (reads bottom to top), Dining is half hidden behind the doorway wall, and both are upside down after orbiting. `recheck-pc-belt-and-names.jpg`, `recheck-pc-light-names-orbit.jpg` |
| Output | pass with notes | Same DataStore and `ContentId 203785492` messages as before |

## Recheck (task 45)

Code at `6621247` mirrored into the open place by script. Screenshots in `phase2-38/`.

| Check | Result | Notes |
|---|---|---|
| 5 rotate then hover, PC | pass | After each of 4 R presses, hovered all walls including D_E and both KD faces: the front never faced into a wall (it stays parallel or turns to face out). A click on D_E placed a cabinet facing out. `recheck45-pc-placed.jpg` |
| 5 free rotate in the middle | pass | Keeps its rotation at six mid-room points |
| 21 names upright, PC | pass | Upright at the default camera and at 7 yaws around a full turn. `recheck45-pc-names-default.jpg`, `recheck45-pc-names-orbit-a.jpg`, `-b.jpg` |
| 21 names readable | FAIL (occlusion) | The doorway wall hides part of "Dining" on PC and all of it on phone at the default camera, and at some other yaws. Phone "Kitchen" is upright but very small. `recheck45-phone-names-default.jpg` |
| Phone orbit | not testable | Two-finger orbit cannot be simulated |
| Output | pass with notes | Same DataStore and `ContentId 203785492` messages as before |

## Recheck (task 46)

Code at `8a8f4e4` mirrored into the open place by script. Screenshots in `phase2-38/`.

| Check | Result | Notes |
|---|---|---|
| "Dining" fully visible from the start, PC | FAIL | Larger and lower, but the doorway wall still covers the middle letters. `recheck46-pc-names.jpg` |
| "Dining" fully visible from the start, phone | FAIL | Still mostly hidden. `recheck46-phone-names.jpg` |
| "Kitchen" readable, phone | pass | Readable, still small |
| PC orbit, upright | pass | Upright at all 7 yaws |
| PC orbit, in view | FAIL (partly) | Both clear at 4 yaws; a wall covers part of "Dining" at 3, and a cabinet run or wall clips "Kitchen" at 1. `recheck46-pc-names-orbit.jpg` |

Cause: the full height wall between the rooms stands between the camera and the floor name, so
moving the name within the floor is not enough. Options: lower that wall in cutaway, or draw the
name over the walls.

## Recheck (task 47)

Code at `5d15aa7` mirrored into the open place by script. Screenshots in `phase2-38/`.

| Check | Result | Notes |
|---|---|---|
| Wall between rooms is a low stub, both rooms visible | pass | PC and phone. `recheck47-pc-start.jpg`, `recheck47-phone-start.jpg` |
| "Dining" fully visible from the start | pass | PC and phone |
| Tap the stub | pass | Selects `Wall_KD_1`; belt shows clean, repaint, refinish, replace (tapped at both sizes). `recheck47-pc-stub-tap.jpg` shows the PC state |
| PC orbit, exterior walls cut by facing | pass | Names upright and visible at 7 yaws; the cabinet run clips the end of "Kitchen" at one. `recheck47-pc-orbit.jpg` |
| Output | pass with notes | Same DataStore and `ContentId 203785492` messages as before |
