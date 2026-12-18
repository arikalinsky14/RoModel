# Phase 5 ledger: whole house and buildable walls

Branch: claude/project-thread-88zi52 (cloud session branch name), restarted from main 949311d. PR opens when task 1 lands.
Cloud checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` (see phase3 ledger header for the std).
Plan written on Claude's recommended answers to Ari's four questions (decisions 1 to 4); amend by number if Ari differs.

| Task | Status | Base | Commit |
|---|---|---|---|
| 0 design doc + roadmap | todo | | |
| 1 contracts | done (Opus review, round 2 read by controller) | 525b36f | ce81c75 |
| 2 CellMap + RoomGraph | done (Opus review x2, round 3 read by controller) | ee1a07a | 42fc901 |
| 3 House1994 + HouseCheck | done (3a to 3d, Opus review x2, 3d read by controller) | 882f515 | e960c62 |
| 4 HouseState | todo | | |
| 5 wall edits (server) | todo | | |
| 6 HouseBuilder + engine spec | todo | | |
| 7 rounds and scopes | todo | | |
| 8 camera, cutaway, selection | todo | | |
| 9 wall tool UI | todo | | |
| 10 bots | todo | | |
| 11 art: out-of-scope rooms | todo | | |
| 12 exterior textures | todo | | |
| 13 engine tests (fresh session) | todo | | |
| 14 performance pass (needs-ari) | todo | | |
| 15 Studio pass | todo | | |
| 16 fixes | todo | | |
| 17 phone check + Gate B (needs-ari) | todo | | |

## Follow-ups
- Task 4: make Snapshot.walls required (optional in task 1 so old builders compile).
- Task 5 (doors): Category "door" has no CatalogTabs entry; RoomFit treats "door" as a room category (decide fit rule); Grid.check refuses mount "doorway" with bad_args until door placement lands.
- Task 2: flood fill should loop offsets inline, not Units.neighbours (allocates 5 tables per call).
- Tasks 4 and 5 (from task 2 reviews): cache the RoomGraph per edit (7 to 10 ms build at 150x100), never per placement; "both sides in scope" is checked per face (refuse when a face has no rooms or any room out of scope); validate edits before storing (CellMap asserts on diagonal runs, cellKey on non-integers); reject duplicate run/door ids; face spans include doorway cells, subtract openings from face area.
- Task 3: HouseCheck asserts one seed per start room, start runs a <= b, seed ids must not start with strip_, door_ or room_.
- Task 4 (from task 3 reviews): decision 7a face pieces: split wall_w_wing_b_b (living/dining), wall_w_baths_bed3_a (bath/hall; mildew fix and surprise B_N go to @bath), wall_w_bed2_baths_b (bath/hall; B_S to @bath), wall_w_hall_south_a (laundry/closet/ensuite; ensuite stretch rose), wall_w_entry_laundry_b; HouseCheck coverage over face pieces. Drop floor_door_* from startSurfaces and the coverage rule; threshold finish from the larger neighbour. HouseGeo: replace Grid.inBounds rectangle rule with cell containment, honour edits, never persist virtual wall ids (run/side/n), un-hardcode zoneId/stubHeight/wallThickness, add the 0.8 m keep-clear strip at door cells. Collinear runs (kitchen south x3, dining west x2) make false wall ends. Re-target ZoneSurprises with the id map in docs/plans/reports/phase5-3.md (3b).
- Task 6: lot frontYard 12, depth 34, driveway 6 m.
