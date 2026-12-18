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
