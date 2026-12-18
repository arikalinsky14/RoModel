# Phase 5 task 3: the 1994 house

## 3a: house shell and layout sheet

### Files
- src/shared/house/House1994Shell.luau (new): grid, runs, doors, seeds, exterior walls, lot, wallHeight 2.4 (frozen)
- src/shared/Types.luau: added `LotRect`, and optional `houseX`, `garage`, `deck` on `LotDef` (existing code unaffected)
- tests/shared/House1994Shell.spec.luau (new, 9 tests)
- scripts/dump_house.luau (new): prints shell plus RoomGraph rooms as JSON
- scripts/house_sheet.py (new): draws the plan, default output /mnt/project-files/phase5/house-layout.png (written, 68 KB)
- docs/design/house-1990s.md: "Phase 5 whole house" section with room table and total

### Layout
Grid 122 x 57 cells (18.3 x 8.55 m), 156.5 m2 gross (1,684 sq ft), room floor 147.7 m2. x east, z north, z = 0 is the street side.
- West wing: bed_2 (x0-28, z0-19), bath (x0-19) and hall (x21-28) at z21-34, bed_3 (z36-56). Hall opens east into living and to both bedrooms.
- Centre front (z0-27): living x30-65, entry x67-80 (front door on the south wall), laundry x82-94 (door to the garage on the south wall).
- Centre back (z29-56): dining x30-57 (window plus 1.8 m sliding glass door to the deck on the north wall), kitchen x59-94.
- East wing: closet_main x96-105 and ensuite x107-121 (z0-27, under the garage, ensuite frosted window on the east wall), bed_main x96-121 z29-56 (north and east windows).
- Lot: 30 x 28 m, frontYard 8, houseX 5.85; garage (x 12.3, z -6, 6 x 6 m) in front of laundry and the main wing; deck (x 4.5, z 8.55, 8.4 x 3.0 m) behind dining.
- 17 runs (all one cell thick, a <= b, no cell covered twice), 12 doorways. Load bearing: w_dining_kitchen (kitchen to dining) and w_ridge_dl (living to dining, the east to west line at z = 28). w_living_kitchen is not.
- Doors are 5 cells (0.75 m) except dining to kitchen (6, 0.9 m) and living to entry (8, 1.2 m cased opening at cells 10-17). Exterior doors (front, garage, sliding) are Wall openings, not DoorDefs.

### Changes from phase 4 (for 3b to move start items)
- Kitchen and dining are mirrored (dining west, kitchen east), sizes unchanged (5.4 x 4.2, 4.2 x 4.2). Needed so the kitchen sits on top of the laundry.
- Living 5.4 x 4.2 (was 5.7 x 4.5), entry 2.1 x 4.2 (was 2.4 x 4.5): both 0.3 m smaller each way. Living still west of entry; the cased opening is the same 1.2 m, at cells 10-17 instead of 11-18.
- Bath 3.0 x 2.1 and hall 1.2 x 2.1 (were 2.4 deep): 0.3 m shorter. Bath west of hall, door at cells 2-6 as before (same offset from the bath's south edge).
- Laundry 1.95 x 4.2 is narrow (a mudroom with washer and dryer side by side), kept so the kitchen, laundry and garage line up.

### Decisions worth a look
- The main bedroom has no door to the living side. Its only door is off the kitchen (w_east_b, d_kitchen_main), because the garage side (laundry, kitchen) is the neighbour of the east wing. A longer plan with a short main hall would need a new room seed.
- Main suite front rooms (closet, ensuite) sit behind the garage, the bedroom is at the back with north and east windows.
- Bedroom categories are unset (Category has no bedroom); closet and laundry too. The sheet colours by seed id.
- The ledger file docs/plans/phase5.ledger.md had an uncommitted change before I started; I left it alone.

### Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS PASSED (9 new tests). Spec covers: seeds on floor cells and in their own rooms, reserved prefixes, rooms = seeds (no room_<n>), runs a <= b on grid, door gaps and overlap, door graph walk from the entry reaching every room, gross and floor area bands, room minimum sizes and phase 4 rooms staying rectangles, load bearing flags, windows per room, frosted baths, exterior doors.

## 3a round 2: private main hall

Controller change: the main bedroom is no longer entered through the kitchen.

- New seed `hall_main` (name "Hall"), x82-121 z20-27 (6.0 x 1.2 m, 7.2 m2), along the north edge of the front east block, from the entry's east wall to the house's east wall. Wall run w_hall_south (z19) separates it from the rooms south.
- South of it, west to east: laundry x82-94 (1.95 x 2.85 m, garage door kept on the south wall), closet_main x96-105 (1.5 x 2.85), ensuite x107-121 (2.25 x 2.85, frosted east window, east end of the hall). All z0-18. Closet opens off the hall.
- Doorways (all 0.75 m): d_entry_hall_main (w_entry_laundry, cells 21-25), d_hall_main_bed_main (w_main_suite, 99-103), d_hall_main_kitchen (w_laundry_kitchen, renamed from d_laundry_kitchen), d_hall_main_laundry, d_hall_main_closet, d_hall_main_ensuite (w_hall_south). Removed d_entry_laundry, d_kitchen_main, d_main_closet, d_main_ensuite. 13 doorways.
- Runs: w_east_a and w_closet_ensuite shortened to z0-18, w_main_suite starts at x95 (closes the corner), added w_hall_south. 18 runs.
- Exterior: ex_e_ensuite now z0-20 (window re-centred at 10), new ex_e_hall_main (no openings). Seeds for laundry, closet, ensuite moved to z10.
- Room total 147.2 m2, walls 9.3 m2, gross unchanged 156.5. Specs unchanged and passing (reachability from the entry, one seed per room, area band).
- Docs: room table and bullets in docs/design/house-1990s.md. Sheet regenerated to /mnt/project-files/phase5/house-layout.png (76 KB, re-read and checked).
- scripts/house_sheet.py: door swing map and fill colour for the new door ids and hall_main (the sheet legend still folds it into "Baths, hall").
- Check: SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh: ALL CHECKS PASSED.

## 3b: house content and HouseCheck

### Files
- src/shared/house/House1994.luau (new): full Types.HouseDef (shell plus 58 start items, 78 start surfaces, 3 scopes), frozen
- src/shared/house/HouseGeo.luau (new, pure): shows a house to the phase 2 placement math. Room rectangles become RoomRects, exterior walls stay, every exposed stretch of a run face (per side and room, split at doorways and corners) becomes a virtual Wall. `localise` swaps `wall = <runId>` plus `face` for the virtual id before `Grid.check`; `onWall` and `free` build start items. Task 4 replaces it with RoomGraph-native rules.
- src/shared/house/HouseCheck.luau (new, pure): `HouseCheck.problems(def)`
- tests/shared/House1994.spec.luau (new, 18 tests)
- Untouched: Zones registry, TestZone, LivingZone, BathZone, ZoneCheck, ZoneSurprises, HouseState, builders and their specs.

### HouseCheck rules
Grid size; run ids unique, coordinates whole and on the grid, axis aligned, a <= b; door ids unique, run exists, `at`/`width` fit the run; seed ids unique, not starting `strip_`, `door_`, `room_`, on the grid and on a floor cell; exterior ids unique and distinct from run ids; exactly one seed per start room (a seed whose room is named after another seed, or a room with no seed, fails); item ids unique, wall items resolve to an exposed run face or exterior wall, then `Grid.check` (inside one room, no overlap, openings, heights, surface hosts); surface ids unique, every floor patch (rooms and doorway thresholds), every run face that borders a room and every exterior wall has a surface, no surface for an unknown id or of the wrong kind; scopes: key equals scopeId, seeds non-empty and existing, fix ids unique, every fix targets an existing item or surface. If run, door or seed structure is broken the check stops there (the cell map would fail).

### How the phase 4 items moved
Conversions (metres): kitchen zone x = 14.25 - xLocal, z = 4.35 + zLocal; living x = 4.5 + xLocal; bath z = 3.15 + zLocal. Ids: kitchen scope `k1`..`k16`, living `l1`..`l7`, bath `b1`..`b7` (same order as phase 4 s1..s16, s1..s7, s1..s7). Damage, parts and required fixes are unchanged. All 30 phase 4 items are placed; none dropped.

Kept on the same wall: k1 to k5, k15, k16 (kitchen north, exterior), k6 sink (south, now on w_entry_kitchen face b), k7 range and k8 fridge (east, w_east_b face a), k9 to k13 table and chairs, b1 tub, b2 vanity, b3 toilet, b5 mirror, b6 light bar, b7 towel bar, l2 recliner (south wall), l4 armoire (east wall north of the cased opening), l5 lamp (north wall), l6 plant (entry north).

Moved (refits, please look):
- k14 floor lamp (dining): the north wall now has a window (x 4.8 to 6.0) and the 1.8 m sliding door, so the lamp is a free item in the north west corner 0.13 m off the wall (the window keep-clear strip is 0.1 m). No `wall`.
- l1 sofa and l7 print (living): the living to dining doorway (d_living_dining) sits in the middle of the north wall and splits it into 1.65 m and 1.8 m stretches, so the 2.2 m sofa no longer fits there. Moved to the west wall (w_wing_a face b, z 0.85 to 3.05), print above it. l2 recliner moved east along the south wall (x 9.15) to clear the sofa. l3 coffee table turned 90 degrees (rot 6) in front of the sofa. l5 lamp is at the north wall's east end (x 8.4).
- b4 linen closet (hall): the hall has doorways on all four sides, so the north wall is gone. It stands on the east wall (w_wing_b face a) north of the d_hall_living doorway.
- b7 towel bar: still on the bath side of the bath to hall wall, shifted along to fit the shorter wall.
- Suggestion for a later shell tweak (not done): moving d_living_dining to the east end of its wall would let the sofa go back on the north wall.

### Surfaces
- Floors: every start patch has `floor_<seedId>`; each doorway threshold has `floor_door_<doorId>` copying a neighbouring room's finish (condition good). Phase 4 finishes and damage carried over for the scope rooms. Rest: bedrooms, closet and main hall oatmeal carpet (good), ensuite mauve tile (good), laundry cream vinyl (good).
- Walls: `wall_<runId>_<a|b>` for every face that borders a room (36 interior) plus `wall_<exteriorId>` (16). Phase 4 wear moved: K_S to the three faces of the kitchen's south wall, K_N to `wall_ex_n_kitchen`, K_W (stain, required fix) to `wall_w_east_b_a`, KD to `wall_w_dining_kitchen_b`, L_S (crack, required fix) to `wall_ex_s_living`, L_N to `wall_w_ridge_dl_a` and `wall_w_living_kitchen_a`, B_N (water, required fix) to `wall_w_baths_bed3_a`. Dining walls `#CDBF9A`, baths and ensuite dusty rose, everything else builder beige.
- Faces that span two rooms get one surface: `wall_w_baths_bed3_a` (bath and hall, so the tub surround mildew also covers the hall's north wall), `wall_w_bed2_baths_b` (bath and hall), `wall_w_wing_b_b` (living and dining, so a face crosses the kitchen scope and living scope), `wall_w_entry_laundry_b` (laundry and main hall), `wall_w_hall_south_a`, `wall_w_baths_bed3_a`. Task 4 should decide who owns a shared face (decision 7 says the face belongs to the room it faces).
- Phase 4 had no surface for the dining side of the kitchen door wall, the entry side of the living to entry wall or the hall side of the bath wall; the house needs them, so they are new (good, beige or dining colour).

### Scopes
kitchen {kitchen, dining} reference 9000, living {living, entry} 8000, bath {bath, hall} 6500. Fix ids kept; targets re-pointed (`k3` part 2, `k5` part 4, `floor_dining`, `wall_w_east_b_a`; `l1` part 2, `wall_ex_s_living`, `floor_living`, `floor_entry`; `b2` part 6, `wall_w_baths_bed3_a`, `b7` part 1). The spec checks that in each scope the only run with every bordering room in scope is the pair's own: w_dining_kitchen, w_living_entry, w_bath_hall (decision 2 holds).

### Surprises (ZoneSurprises, not changed)
The phase 4 pools reference ids that changed, but the Zones registry still serves the old zones until task 4, and ZoneSurprises.spec reads targets from them, so re-targeting now would break existing specs. Task 4 should apply this map when it switches the registry:
- kitchen: wall_K_W to wall_w_east_b_a, wall_K_S to wall_w_entry_kitchen_b, wall_K_N to wall_ex_n_kitchen, floor_kitchen unchanged
- living: floor_living, floor_entry unchanged, wall_L_S to wall_ex_s_living, wall_L_W to wall_w_wing_a_b
- bath: floor_bath unchanged, wall_B_N to wall_w_baths_bed3_a, wall_B_S to wall_w_bed2_baths_b
All new targets exist in House1994.startSurfaces. Item ids changed too (s<n> to k/l/b<n>); any code keyed on them (none in src/ that I found besides fixes) must follow.

### Out-of-scope furnishing (existing catalog items only) and what task 11 still owes
- Bedroom 2: rug, open bookshelf, arc floor lamp, side table with table lamp (nightstand stand-in). Needs bed, dresser, nightstand.
- Bedroom 3: rug, open bookshelf, fiddle plant, side table with lamp. Needs bed, dresser, nightstand.
- Main bedroom: rug, open bookshelf, arc lamp, fiddle plant, side table with lamp. Needs bed, dresser, nightstand.
- Laundry: oak base cabinet, snake plant, round rug. Needs washer and dryer.
- Walk-in closet: empty. Needs the wire shelf.
- Ensuite: almond tub (the garden tub), oak vanity with mirror and light bar, almond toilet, brass towel bar. Complete with existing art.
- Main hall: side table with lamp, brass print.
- Entry: phase 4 plant only (entry bench still has no item).

### Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS PASSED. House1994.spec: clean house has no problems; every phase 4 item present; scope data; each scope edits exactly one run; carried finishes; and each HouseCheck rule trips on a broken copy (overlap, outside rooms, missing wall, wrong face, off the wall stretch, run a after b, off grid, not axis aligned, duplicate run/door/seed/item/surface ids, two seeds in one room, no seed, reserved prefixes, unknown scope seed, fix to nothing, missing floor/face/exterior surface, unknown surface, door off its run).

## 3c (review fixes)

- HouseCheck now validates exterior walls: each grid edge is tiled with no gap or overlap, normals point outward, segment ends sit on cell boundaries, and each segment's room is the room of the floor cells beside it (cells under an interior run end are wall cells and are skipped). The ZoneCheck opening rules are ported as `HouseCheck.openingProblems` (kind, size, door sill, inside the wall, overlap, minimum pier, not taller than the wall).
- HouseCheck door rules: no overlap on a run, at least 1 cell from each run end, door ids must not clash with run or exterior wall ids, each start door joins two distinct rooms. The Shell spec door test now asserts through HouseCheck.
- Fix rules: an item target must sit in a room of the scope (wall mounts use the wall's room, decor its host's), a surface target must touch a room of the scope, and `part` must be a damaged part of the target item (and is rejected on surfaces). Specs on broken copies for every rule.
- d_living_dining moved to at = 21 (cells 51-55, x 7.65 to 8.4). Living arrangement restored: l1 sofa and l7 print on w_ridge_dl face a at x 6.1, l2 recliner on ex_s_living at x 5.2 (south-west corner, clear of the window), l3 coffee table rot 0, l5 lamp on w_living_kitchen face a at x 9.15 (9.3 overlapped the armoire l4). Dining chairs and table are over 1 m from the moved doorway.
- k14 lamp now on w_wing_c face b at z 8.0. Lot: frontYard 12 and depth 34, driveway is 6 m (spec added). hall_main is "Main hall". House1994 asserts with the door or seed id when a floor or threshold entry is missing. house_sheet.py dead code removed, sheet regenerated.
- Not touched: decision 7a work and HouseGeo (task 4).

## 3d (review fixes)

- HouseCheck "start door joins two distinct rooms" now samples every cell of the doorway (at to at + width - 1) and requires the same (roomA, roomB) pair on each. Spec: a copy of House1994 with `d_t` on w_hall_south at 11, width 5 (cells 93-97, crossing where w_east_a ends) is reported.
- `openingProblems` moved to `Openings.problems` in src/shared/zones/Openings.luau (MIN_PIER moved with it); HouseCheck and ZoneCheck both call it, so one copy exists and there is no require cycle.
- HouseCheck reports "starts before the grid" for an exterior segment that begins below cell 0; grid width and height locals renamed gridW and gridH.
- scripts/house_sheet.py draws the street line at z = -lot.frontYard so the 6 m driveway shows; /mnt/project-files/phase5/house-layout.png regenerated.
- Files touched beyond HouseCheck, house_sheet.py and the spec: src/shared/zones/Openings.luau and src/shared/zones/ZoneCheck.luau (for the shared opening rules).
- Tests: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: ALL CHECKS PASSED.
