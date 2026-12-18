# Phase 5 ledger: whole house and buildable walls

Branch: claude/project-thread-88zi52 (cloud session branch name), restarted from main 949311d. PR opens when task 1 lands.
Cloud checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` (see phase3 ledger header for the std).
Plan written on Claude's recommended answers to Ari's four questions (decisions 1 to 4); amend by number if Ari differs.

| Task | Status | Base | Commit |
|---|---|---|---|
| 0 design doc + roadmap | todo | | |
| 1 contracts | done (Opus review, round 2 read by controller) | 525b36f | ce81c75 |
| 2 CellMap + RoomGraph | in progress | ee1a07a | |
| 3 House1994 + HouseCheck | todo | | |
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
