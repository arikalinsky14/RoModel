# Phase 2 task 1: Contracts

Added Condition, Flaw, PieceDamage, Tier, Reno, RoomRect, ZoneDef, Surface, FixDef, FixStatus, Revealed to Types; Placement gained optional fields; Reason gained "locked" and "time_up"; Snapshot gained surfaces, spent, budget, fixes, revealed, locked. Remotes gained Renovate and Replace (RemoteFunctions) with signature comments for Place/Move/Renovate/Replace. PlacementService stubs the two new remotes to return bad_args. PlacementState snapshot fills defaults; new test covers them.

Files touched beyond the brief list: src/server/placement/PlacementService.luau (stubs, required by "Done when"), src/client/placement/PlacementController.luau and src/client/selection/SelectionController.luau (initial Snapshot literals needed the new fields to type check).

Concern: Wall.room is `string?` (contract says required) because phase 1 TestRoom walls have no room; task 5 should make it required.

check.sh: ALL CHECKS PASSED.
