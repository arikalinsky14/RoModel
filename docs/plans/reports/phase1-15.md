# Phase 1, tasks 15 and 16: steps for Ari

Nothing below could be checked in the cloud session (no Studio, no device).
Work top to bottom; note anything that fails next to its number.

## Setup (once)

1. `git fetch origin && git checkout phase/phase1`, then `rokit install`.
2. `rojo serve`, open a new Baseplate in Studio, connect the Rojo plugin.
3. Game Settings > Security: leave defaults. Players > MaxPlayers: set to 8 (Rojo cannot set it).
4. Confirm require-by-string works: Play, and the Output shows no "require" errors from
   ReplicatedStorage.Shared. If it does, report the exact line.

## Import the cabinet meshes

5. Create `ReplicatedStorage.Assets.Pieces` (a Folder inside a Folder) if it is missing.
6. 3D Importer: import each of the 12 files in `art/out/cabinet/*.fbx` with default settings
   (file units are studs, Y up). Each import gives a Model with one MeshPart.
7. Move every MeshPart into `Assets.Pieces` and rename it to its file name without `.fbx`
   (for example `door_raised_60`). Set each MeshPart's CollisionFidelity to Box (load-speed
   rule 3; scripts cannot set it). Delete the empty import Models.
8. Check one door: its front faces -Z, its bottom is at y 0 of its bounds. If the front faces
   +Z, the FBX axis setting is wrong: report it, do not rotate by hand.

## PC playtest (task 15)

9. Play. You spawn at your plot; the camera is a dollhouse view of the test room.
10. Walls nearest the camera fade out as you orbit; the far walls stay. Faded walls cast
    no shadow on the floor.
11. Camera: right-drag orbits (drag right turns the view right), middle-drag or WASD pans,
    wheel zooms. Clicking a chat box and pressing W does not pan.
12. HUD layout: check in the Device emulator at 667x375 (phone) and at 1920x1080.
    Nothing overlaps or is cut off; buttons stay a thumb size on the phone.
13. Pick a cabinet from the catalog. A ghost follows the cursor over the floor, but freezes
    when the cursor moves over a HUD button (it must not jump under the button).
14. Rotate (Q and E in 15 degree steps, R or the rotate button for 90), nudge (arrow keys,
    they follow the camera's facing), place by clicking the ghost or pressing Enter. The
    quarter-turn buttons turn the camera 90 degrees. Try overlapping another cabinet or
    going outside the room: it turns red and will not place.
15. Undo and redo (Ctrl+Z, Ctrl+Y and the buttons), including undo of a delete.
16. Tap or click a placed cabinet to select it; move, rotate and delete it. Click empty floor
    to deselect. Escape cancels placement and still opens the Roblox menu when idle.
17. The placed cabinet shows real meshes (from step 7), not grey boxes, with no gap at the
    floor. Handles sit on the doors, not above them.
18. Leave and rejoin: you get a plot again with no errors in Output.
18a. Reset your character (Esc > Reset): the camera stays in the dollhouse view and the
    character does not walk with WASD. On the Device emulator, no jump button shows.
18b. A slow mouse click (hold about half a second) on a cabinet: note whether it still
    selects. Taps must be under 0.25 s today; say if that feels too strict.
18c. Alt-tab away mid-drag and come back: taps and drags still work normally.

## Phone test and Gate A (task 16)

19. Open `RoModel.rbxlx`, then File > Publish to Roblox As > Untitled Bigred Project
    (place 82250033676337). Saving to Roblox is not publishing: the dashboard must stop
    showing "Your game has not been published". Fill in the content rating questionnaire
    if asked, keep the audience private to Ari, then play on a real phone signed into the
    same account, in landscape.
20. One-finger drag pans, two-finger twist orbits, pinch zooms. Resting a second finger by
    accident does not jump the camera. A single tap selects (if every tap acts like a
    pinch, a touch is also raising a mouse event: report it).
21. Place, rotate, nudge, undo, select and delete three cabinets using touch only.
22. Gate A: does placing furniture feel good on a phone? Answer yes, or list what feels
    wrong. Those items become the first work of phase 2.

## Ari's first phone look (2026-12-16, older build without tasks 18 and 19)

Taste notes for phase 2 planning:
- The HUD is too big on a phone. Scale controls down for small screens.
- The four placement nudge arrows feel redundant: dragging furniture is obvious. Drop them on
  touch, or remove them (keyboard arrows still nudge on PC).
- Runs and places cabinets on a real phone. Twist "worked but was super unreactive": that build
  still had the old two-finger midpoint orbit, which barely moves on a twist. Task 19's real
  twist is untested on a phone; recheck its feel after republishing. (Original note: twist and tilt not yet tried, that
  build predates them).
- Ari wants two-finger rotate to accept both styles, whichever feels natural: a twist, or
  both fingers sliding sideways together. Proposed design for phase 2 (Gestures): both fingers
  sliding sideways also turns yaw; sliding up or down stays tilt. Decide per gesture which
  motion leads in the first ~15 px (twist angle, pinch distance, sideways slide, vertical
  slide) and lock that axis, except pinch and twist may combine as in map apps. Lune specs for
  each style and for the lock.
