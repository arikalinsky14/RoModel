# Phase 6 task 14c: Studio recheck of the Phase 6 fixes

Test and report only, no game code changed. Studio Play with the phone emulator (`iphone_7`, viewport 666x374, PreferredInput Touch), one `rojo serve`, Rojo plugin connected (Connect, then synced; `syncWalk` and `CastShadow` in CeilingGuard confirmed in Studio). Screenshots are in `docs/plans/reports/phase6-14c/`, referenced as `NN`.

- **Commits under test:** `070a7f1` for run 1 (kitchen), `5e81c7f` (adds "shown ceilings cast shadows") for runs 2 (living) and 3 (bath) and everything else.
- **Method:** a RenderStepped logger injected at runtime (not in the repo): frame time per frame, and every 0.25 s the camera, door leaves (`dr_d_*`, swung or closed against a baseline pose), enabled lights near the camera, wall `Full` parts standing (run 2), ceiling `CastShadow` (run 3). No screenshots were taken during the logged runs. Real 15 s houses (`Debug fast false`). The display did not go to sleep, so no mouse nudging was needed (a keep-awake request was denied by the classifier and not needed).
- Round zones seen: kitchen, living, kitchen, bath, kitchen (the zone is random; the bath round was found by skipping rounds in fast mode).

## Results

| # | Check | Result |
|---|---|---|
| 1 | Doors swing open in every showcase house, including the first | **Pass** (bath), see notes |
| 2 | Frame log, spikes over 33 ms | **Fail**: only at tour start and at each cut, max 98 to 121 ms; nothing mid-house |
| 3 | No walls popping at a house start | **Pass** (living run, caveat) |
| 4 | Before view is lit | **Pass**: 8 lights on in the before clone |
| 5 | Bath ceiling stain decal renders | **Pass** |
| 6 | Leaving eye mode clears belt and outline | **Pass** |
| 7 | Walks keep moving; bath routes differ | **Moves: pass. Bath routes differ: fail** |
| 8 | Ceiling chips: knockdown vs popcorn at phone size | **Fail (marginal)**, judged from a replica |
| 9 | Console | **Pass**: no game script errors |
| 10 | No sun through ceilings (CastShadow) | **Pass** by data, visual diff small |

### 1. Doors

Bath round (run 3), leaves swung per house (before view clone first, then the real house): house 1 (plot 3) 4 leaves (`bath_hall`, `bed2_hall`, `hall_bed3`, `hall_living`), house 2 3, house 3 4, house 4 3. The first house swings like the others. Closest the camera got to a leaf that was still closed: 16.1, 6.9, 16.6 and 6.9 studs (1.9 m) in the four houses, so it never walks through a closed door (14b: 0.6 stud, first house). Closest to any door 5.8 studs (the start point in the bath).
Living round (run 2): houses 1 and 2 swung 0 leaves, but the route never came within 6.8 studs of any door (it stays in the living room), so that is not a door test. House 3: `entry_hall_main` swung from the first real-house frame; house 4: swung in the clone from the first walk frame. Kitchen screenshot of an open leaf: `09`, `10`.
Limit: hinge side not judged. Only the bath round proves "first house" because its walks do cross doorways.

### 2. Frame log (RenderStepped, phone emulator, real 15 s houses)

| Run | Frames | p50 | p99 | Max | Spikes over 33 ms (s after showcase start: ms) |
|---|---|---|---|---|---|
| 1 kitchen, `070a7f1` | n/a | n/a | n/a | 71 | 0: 71, 15: 63, 45: 50 |
| 2 living | 3583 | 16.7 | 22.5 | 121.5 | 0.1: 121, 14.9: 39, 30.0: 70, 44.9: 64 |
| 3 bath | 3584 | 16.6 | 22.0 | 97.9 | 0.1: 98, 15.0: 80, 30.0: 85, 45.0: 77 |

Every spike is at tour start or exactly at a house cut. None in the last 8 s of a house, none mid-walk, none at the before to after switch about 1 s into the walk. That is much better than 14b (spikes mid-walk and 5 s before each change, max 128), but the target (under 33 ms at the cut) is **not met**: 39 to 85 ms at the cuts and 71 to 121 ms at tour start. The tour start was a known unfixed item (no lead time).

### 3. Wall pops (run 2, living, per-frame count of standing walls, 34 walls)

The real house counts are constant from the first frame (30/34 in house 1 and 2, 34/34 in 3 and 4): no frame with all walls up followed by a drop. The clone (before view) shows 32/34 at the overhead and goes to 34/34 when the walk drops to eye level, again with no intermediate counts. Caveat: the logger picks the scope (clone or real) every 0.25 s, so the first 1 to 2 frames after a cut could be read from the previous house, and a one frame pop at the very first frame is not excluded. Kitchen and bath runs did not log walls.

### 4. Before view lit

Lights enabled in the `BeforeView` clone: 8 in every bath house, 8 in living houses 1 and 2, 4 in houses 3 and 4 (the cap per zone, not a failure); 14b assumed none. During the walk in the real house 8 are on in the bath. A sconce is lit in `10`. In the overhead (`12`) the lamps are hard to see in daylight, so the number is the evidence, not the picture.

### 5. Ceiling stain

The `Stain` decal on the bath ceiling now uses `rbxassetid://132494525401268`, and the patch renders as a brown blotch (1.2 m, 4.29 studs, no square edge): `03`. The console no longer prints "Asset type does not match" for the stain id. Only `rbxassetid://203785492` still logs that message three times at the start of Play (it did in 14b too; not traced).

### 6. Eye mode leave with a ceiling selected

Selected the bath ceiling in eye mode (belt shows $9, $50, $63, $189 and the ceiling highlight is on): `04`. Pinched out to the dollhouse: highlights 0, `ReactHud.ToolBelt` gone, only the catalog button left: `05` (the pale panel on the left of `05` is my chip replica from check 8, still on screen). 14b failed this; it is fixed.
Note: an earlier attempt looked like a failure but the selection had moved to a wall, so it was not a test.

### 7. Walks

- Moving: bath showcase, 45 samples per house of 0.25 s, camera speed averages 0.58 to 0.69 m/s, still samples (under 0.05 m/s) 0 to 1 of 45 (the ease at the end of a slot). Living: house 1 0.75 m/s, house 2 0.35 m/s (slowed to `MIN_SPEED`, still moving), house 3 1.13 m/s, house 4 1.16 m/s (long routes cruise up to `MAX_SPEED` 1.2). No frozen hold. In house 2 the speed decays to about 0 in the last second.
- Bath route variety: **not different**. In all four bath houses the camera stays inside a box about 1.2 x 0.6 m (x -6.7 to -5.2, z 1.7 to 2.4 from the plot pivot), going back and forth about 0.4 m and turning the look direction (1100 to 1300 degrees of look turn per house). Start points differ by only 0.1 to 0.3 m. So the walk does not freeze, but every bath house shows the same view from the same spot. The bath is small, but this reads as a wobble, not a walk.
- Taste notes: the 1.1 m/s walks (living houses 3 and 4) are faster than 14b's 0.7 m/s.

### 8. Ceiling chips

I could not open the real refinish picker: Studio MCP mouse clicks on the React belt (tier buttons) fell through to the world and selected walls or doors instead (taps on the catalog button did nothing either), so I rebuilt the chips at runtime with the real `ChipLook`, `Palette.ceilingFinishes` and `Materials` (52 px chips, 0.66 swatch, tile 34 px): `06`. Smooth reads as a plain pale square; knockdown and popcorn both read as a pale grey speckled square and are still hard to tell apart at 666x374. Better than 14b (both were plain grey) but not clearly readable apart. Needs a real-picker look on a phone or a stronger difference (darker backdrop contrast or larger blobs for knockdown).

### 9. Console

No script errors from the game in any Play session (rounds 1 to 4). Messages seen: `203785492 failed due to: Asset type does not match requested type` (x3 at Play start, see 5). One error was from my own throwaway test script (hex parse), not the game.

### 10. Sun through ceilings

- Data (run 3 and eye mode): ceiling parts `CastShadow` is 13/13 when shown, in eye mode and during every walk (13 of 13 visible), and 0/13 in the dollhouse where the ceilings are hidden. That is what `CeilingGuard` now sets.
- Visual: eye mode in the bath, same view with the ceiling casting shadows (`07`) and with `CastShadow` forced off to simulate the old leak (`08`): with shadows the tub and floor are visibly darker and the room reads shaded; without, they are bright as if sunlit. I did not capture a clean "before" of the real leak on the old build (`01`, `02` are the pre-pull eye views, no obvious patches in those angles). The yellow bands along the wall bases in `07` and `08` are the same in both and are not from the ceiling (not traced).
- During the walk (`10`, `11`) ceilings show and rooms read as lit interiors; no sun patches seen.

## Other observations

- Popcorn and knockdown start ceilings render with big soft blobs in the kitchen walk (`11`).
- `RoundFast=true` and `RenovateSeconds=600` are workspace attributes saved in the local place file (not in the repo); the Debug `fast false` override was used for real 15 s houses.

## State left behind

Debug overrides cleared (`clear`). Play stopped, Studio in Edit mode, device simulator reset to default. `rojo serve` stopped. Only this report and the screenshots are committed.

## Screenshots

01 eye bath ceiling (pre-pull); 02 eye bath wall (pre-pull); 03 stain renders; 04 ceiling selected in eye mode; 05 dollhouse after eye leave, belt gone (chip replica panel on the left); 06 chip replica (smooth, knockdown, popcorn); 07 eye bath with ceiling shadows; 08 same view, shadows forced off; 09 and 10 walk with open door leaf and lit sconce; 11 popcorn ceiling in a walk; 12 before view overhead; 13 brief overlay (round 4).
