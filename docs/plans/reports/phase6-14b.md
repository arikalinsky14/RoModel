# Phase 6 task 14b: Studio recheck of the task 15 fixes

Run by Sonnet in one Studio Play session (phone emulator viewport 666x374, PreferredInput Touch). Test and report only, no game code changed.

- **Commit under test:** `21a3737` (branch `claude/project-thread-88zi52`, fast-forwarded from faef79d). One `rojo serve` (pid 424992 is the real listener and its parent 430492 is the rokit shim, so neither is stale; nothing was killed). 16 key scripts (TourPath, TourDoors, Ladder, Materials, SurfacePainter, MaterialDecalAssets, Pieces, Catalog, HouseState, LadderModel, BotPlanner, DoorSwing, ShowcaseTour, BeforeView, CeilingGuard, LightController) match disk character for character, so the plugin is connected and synced.
- Round zones seen: bath, living, kitchen, kitchen, bath. Debug remote worked (skip, fast, setRenovate, clear). `RoundFast` workspace attribute was true at the start, so the first showcase ran at 6 s per house; the numbers below come from rounds with real 15 s houses.
- Screenshots are in `docs/plans/reports/phase6-14b/`, referenced as `NN`.

## Limits of this pass (read first)

- The Studio display had gone to sleep, so rendering was frozen (0 frames) until I nudged the mouse. Anyone repeating this unattended needs keep-awake first.
- The MCP mouse wheel did nothing in the phone emulator, so eye mode was entered by a pinch gesture sent to the real `DollhouseCamera` through a runtime-only LocalScript (not in the repo, gone after Play stopped). Taps and the belt buttons were real MCP clicks.
- Frame times were logged by a RenderStepped logger. Some runs shared the Studio with my screenshot and polling calls, which add their own spikes. The clean numbers are marked.
- Door hinge side was not judged visually (no screenshot caught an open leaf). Door state was checked by pivot data.

## Failures (most severe first)

1. **First house of every showcase: doors stay closed and the camera walks through one.** Round 3 and round 4 both. Data: 48 door leaves (`dr_d_*`) sampled every 0.5 s. During house 1 `swung = 0` for the whole walk, and the camera got to 0.6 studs (0.17 m) of the closed `dr_d_dining_kitchen` leaf at t=11.4 s (closed at 1.0, 0.6). Houses 2, 3 and 4 all show `swung = 2` from about 3 s into the house, camera never closer than 1.3 studs to a leaf, and all leaves back to 0 swung in every overhead. Screenshot 11 is the closed door in the first house. So the task 15 door fix works except for slot 1. Guess: `ShowcaseTour` applies `DoorSwing` when the path switches, but the first house starts from the before view and the first path switch never calls it for the real plot (or the prebuild cache for slot 1 skips it).
2. **Frame hitches are still over 33 ms at every house change and also mid-walk.** Phone emulator, clean logger rounds:
   - Round 2 (bath, only the logger running): 64, 66, 64 ms at the three house changes (t=11.2, 26.2, 41.2) plus 40 to 42 ms one second later each time. Max 66 ms.
   - Round 5 (kitchen, clean logger): 99 ms at tour start, 65 ms, 65 ms and 128 ms at the first change, 78 and 52 ms at t=25.3 and 87 and 47 ms at t=40.3 (both about 5 s before a change, which is where `prepareNext` runs), 38 and 39 ms at the other changes. Max 128 ms.
   - Round 3 (living, screenshots running meanwhile): 103 and 94 ms at t=10.2 (about 5 s before the first change), 86 and 74 ms at t=25.1, and 70, 99, 102 ms around the third change at t=44.6. Max 103 ms.
   - p50 16.7 ms and p99 18.5 to 18.9 ms in every run, so only the hitches are the problem. Before (task 14) the worst was 96 ms. The prebuild moved some cost from the change instant to the last 5 s of the previous house (one build step lands as a single 78 to 87 ms frame), and the change itself still costs 64 to 128 ms. Likely suspects: the staged before clone and path build in `BeforeView.prepare` and `ShowcaseTour.prepareNext`, then `LightController.setViewed` (one descendant walk), `Cutaway` start and `setReal` at the switch. The in-Studio MicroProfiler was not run.
3. **Ceiling stain decal does not render.** The Flaw part is now 4.29 x 4.29 studs (1.2 m) and the same colour as the slab, so there is no square edge, but the Decal `Stain` (texture `rbxassetid://133442516258973`) fails to load: the console prints "ContentId: rbxassetid://133442516258973 failed due to: Asset type does not match requested type" three times as soon as Play starts. Nothing is visible on the bath ceiling (01, 02). The id the task 15 report called the Decal asset id is not accepted as a Decal texture here. Guess: the uploaded asset is an Image (or a different type), so the generated `MaterialDecalAssets.luau` still carries the wrong id.
4. **Ceiling selection still survives leaving eye mode.** With the bath ceiling selected in eye mode I pinched out to the dollhouse. The belt (`ToolBelt.Belt`) stays visible with the ceiling's tier costs (clean $9, repaint $50, refinish $63, undo -$189) and no outline (08). Task 15 said it clears on leaving eye mode; it does not.
5. **Walks hold still for most of the house when the focus is a small area or the route is short.** Round 3 (living): houses 2 and 3 reached their last point after about 5 s and then the camera did not move for about 10 s (positions repeat from t=21 s to the next overhead, and t=36 to 44). In the round 2 bath, the route is a 1 m back and forth line at the same spot in all four houses, turning around in place. Speed itself is right (see passes) and the spec says short routes hold, so this may be intended, but the walk reads as a still shot for two thirds of a slot. Variety is also partial (point 6).
6. **Routes: variety is partial.** Round 3 (living): houses 2 and 3 (plots 1 and 3) ended with the same path (-9, -6 from the plot pivot) and houses 1 and 0 differed, so 3 distinct routes of 4. Round 2 (bath): all four houses identical. The start of every route is the same point per zone (about (-15, 2) from the plot pivot in living, followed by a 21 stud cut to the first stand point about 0.3 s later, which is the likely 1 frame jump).
7. **Refinish swatches for the ceiling are nearly the same.** Knockdown and popcorn chips use different images (ids 135886609115804 and 132683371899818, tiled 13 px) but at phone size both read as a pale grey square, and the cream background colour is shared (04, 05). The previews themselves are clearly different (big blobs versus fine grain). Wall swatches (plaster warm, floral, plaster cool, linen, stripe) are distinct colours or images.
8. **Glass pendant globe still reads as a plain white ball when lit** (15). It is much better than the huge white blob of task 14 (it is a normal sized globe with a brass rod and no bloom), so only a taste call.

## Passes

1. **Doors swing open and close again** in houses 2, 3 and 4 (swung 2 during the walk, 0 at every overhead; failure 1 covers house 1). Hinge side not judged visually.
2. **Start is inside the first room, not on a door**: screenshots 10 and 11 start in a living room. Walk speed is **0.70 m/s** for a full second at a time (`meters per second 0.7` for seconds 3 to 12 of a living house). Overall average over a whole 13 s slot was 0.59 to 0.71 m/s including the held end. Different houses mostly take different routes in the living round (failure 6 for the rest).
3. **Overhead 2 s shot shows rooms with no ceiling tops** (09). During the overhead `lights = 0` and ceilings hidden, during the walk `lights = 8`.
4. **Popcorn ceilings** use the `RM_popcorn_ceiling` variant on SmoothPlastic (probe of all Plot_0 ceilings: popcorn variant on living, entry, hall, hall_main, bedrooms, closet, dining; none on kitchen, bath, laundry, ensuite) and render as a fine speckled popcorn texture, not cobblestone (13). The knockdown preview shows big soft blobs (04), the popcorn preview fine grain (05). Smooth is not offered when refinishing a smooth bath ceiling: options were knockdown $88 and popcorn $63. After a ceiling Replace ($189 spent) the refinish options were still only knockdown $88 and popcorn $63, smooth not offered (07). The bath started smooth, so this does not by itself separate "replaced" from "was smooth". A popcorn start ceiling replaced then offered smooth was not tried.
5. **Lights not blown out**: ceilings and walls in lit walks read as normal cream and white (10, 12, 13, 15). Enabled PointLights in the toured plot: brightness 0.48 to 0.72, range 9 to 14, exactly 8 on.
6. **Pendant geometry**: placed `pendant_glass` (kitchen, then bath). Model bottom at y=7.232 studs, floor top -0.143, so the bottom is 7.375 studs = **2.07 m** above the floor. Model height 1.339 studs (0.375 m), rod 0.39 x 0.46 x 0.39 studs (0.11 x 0.13 x 0.11 m), so it is not squashed (14).
7. **Ceiling refinish to the current finish is not offered**, and the stain patch is 1.2 m without a square edge (it just does not show, failure 3).
8. Console: no script errors in the Play sessions. Only content-id noise (133442516258973 Asset type does not match requested type, 203785492).

## Frame time summary (phone emulator, 666x374, real 15 s houses)

| Run | Frames | p50 | p99 | Max | Spikes over 33 ms |
|---|---|---|---|---|---|
| Round 2 bath, clean | 3956 | 16.7 | n/a | 66 | 64, 40, 64, 42, 66, 41 (at and just after each change) |
| Round 5 kitchen, clean | 3758 | 16.7 | 18.5 | 128 | 99, 65, 65, 128, 78, 52, 38, 47, 87, 39 |
| Round 3 living, with my screenshots | 3947 | n/a | n/a | 103 | 103, 94, 74, 86, 70, 99, 102 and smaller |

Target under 33 ms: **not met**.

## Screenshots

01 eye mode in the bath looking up; 02 aimed at the stain spot (nothing visible); 03 ceiling selected (blue outline); 04 knockdown preview; 05 popcorn preview; 06 belt after Replace; 07 refinish picker after Replace (two options); 08 dollhouse after leaving eye mode, belt still up; 09 tour overhead (no ceiling tops); 10 and 11 first house walk, closed door; 12 and 13 living with lit fan, popcorn ceiling; 14 kitchen pendant (not lit, renovate view); 15 bath pendant lit in the tour.

## State left behind

Debug overrides cleared (`clear`). Studio is in Edit mode, `rojo serve` still running, no game files changed. Only this report and the screenshots were committed.
