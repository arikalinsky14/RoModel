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
