# Phase 7 task 1: deck contracts and house data

Status: done. Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes (948 unit tests).

## Choice: separate outdoor cell rect, no rail runs

Growing the grid north by 20 cells was rejected. The grid edge is where the exterior walls sit and
HouseCheck requires exterior walls to tile every grid edge, so the dining and kitchen north walls
(with the window and sliding door openings) would have to become interior runs: new wall ids, new
surface ids and moved faces for existing rooms. That breaks "no existing id changes".

Instead an outdoor room is a seed with `outdoor = true` and a `rect` of cells north of the grid
(`z >= cells.z`). The grid stays 122 x 57, so every existing cell key, room id, run, start item and
surface is untouched. Because no run or door reaches the deck, wall edits cannot touch it (no wall
tool can target a deck edge). The rail needs no run: task 3 draws it from the deck rect (HouseBuilder
already draws the lot rail). The house wall on the deck side stays the exterior wall.

Size of the change: RoomGraph.build appends outdoor rooms after the indoor graph (one room, one patch,
one floor piece), and `roomAt` and `patchAt` no longer clip `z >= map.h`. Core cell maths
(CellMap, components, patches, faces) is unchanged.

## What changed

- `Types`: Category `deck`; `RoomSeed.outdoor`, `RoomSeed.rect`; `RoomInfo.outdoor`; `FloorPiece.outdoor`;
  `CatalogItem.outdoor: ("only" | "also")?` (no item sets it yet).
- `House1994Shell`: seed `deck` (category deck, rect x30..85 z57..76 = 56 x 20 cells = lot.deck, 8.4 x 3.0 m,
  seed cell (58, 66)), appended last so seed order of the others is unchanged. `lot.deck` now derives from the
  same cell constants.
- `RoomGraph`: outdoor rooms, `floor_deck` patch and floor piece (outdoor flag). `roomAt` and `patchAt` look up
  cells north of the grid.
- `HouseGeo.surfaceInfo`, `HouseState` (surface regeneration) and `HouseCheck`: no ceiling for outdoor floor
  pieces; HouseCheck validates outdoor seeds (rect north of the grid, cell inside rect, own room).
- `House1994`: surface `floor_deck` (WoodPlanks, `deck_boards`, `#8E8A82`, worn, grime), no `ceiling_deck`;
  kitchen scope seeds `kitchen, dining, deck`; fix `{ id = "deck", target = "floor_deck", icon = "floor" }`
  (appended last); reference 9000 to 10000.
- Reference +1,000: the deck is 25.2 m2 of boards (more than the 17.6 m2 dining floor) and a sensible reno
  restains or replaces it at about $40 a m2 (about $1,000) plus a few patio items.
- Files touched outside the plan list, to keep existing code working: `HouseBuilder.luau` (does not build floor
  or ceiling pieces for outdoor rooms yet, so the lot deck keeps drawing alone; task 3 builds `floor_deck`),
  `TourPath.luau` (the tour skips outdoor rooms until task 3 routes through the sliding door).

## Specs

- New `tests/shared/HouseDeck.spec.luau`: pinned fingerprints (hashes taken from the pre-deck house) of room ids
  and cell counts, the room of every in-grid cell, start items (id, item, cell), surfaces (except `floor_deck`),
  seeds (except `deck`), runs and exterior walls. Also deck cells and rect, zone room rect, floor piece and
  surface, no ceiling, wall edits leave the deck alone, scope and fix, HouseCheck rejects bad outdoor seeds.
- Updated for the new data (all intentional): CameraMath (scope and whole house frame the deck), BotContent
  (deck category has no catalog items yet), CeilingPieces, House1994 (+Shell), HouseState (85 surfaces, 5 fixes,
  budget 10000), HouseView, TourPath, WallEdit (kitchen scope now 4 rooms after a split), ZoneContent, Zones,
  `tests/engine/HouseBuilder.engine.luau` (ceiling cells skip outdoor; not run here, needs Open Cloud).

## Notes for tasks 2 and 3

- Zone `size` stays the grid (8.55 m deep); the deck lies beyond it. Pan bounds use the lot, so the deck is
  reachable. The first deck cell row (z = 57) overlaps the 0.12 m exterior wall thickness; the lot deck draws
  from `deck.z + wallThickness`.
- BotContent excludes the `deck` category until patio items exist (task 2 should drop that exception).
- A kitchen round now has a fix and surface on `floor_deck`; its ladder (Palette deck materials) is task 2.

## Round 2

Opus review changes, all done.

- Wall adds (`WallEdit.luau`): new `indoorRoomAt` treats outdoor rooms as no room, so the cell and side checks no longer see the deck at z = 57. Adding 31,56 to 40,56 in kitchen scope is out_of_scope as before (spec). A wall at z = 58 is out_of_bounds.
- Tour focus (`TourShot.focusPoint`) skips outdoor rooms; spec with the real house (kitchen scope focus is inside the grid, deck only gives nil).
- Placement: `Grid.inBounds` ignores outdoor rects (also in the multi rect groups), so every placement whose cells fall on the deck is rejected for players and bots (spec: sofa_curved and pendant_glass at 58,67). `BotPlanner` buys and ceiling lights pick only indoor rooms (`indoorRooms`); spec runs 20 seeded kitchen plans and checks no place action has cellZ in the deck. HouseState needed only `copyRooms` to carry `outdoor`.
- `RoomRect.outdoor: boolean?` added to Types and set in `HouseGeo.build` from `RoomInfo.outdoor`; used by Grid, TourShot, BotPlanner and `TourPath.spec` `scopeOf` (one lookup over zone rects).
- Decision: deck rect kept as is (matches lot, 25.2 m2); task 2 insets the house-side edge by wallThickness. Written into plan decision 1 and notes; ledger row 1 updated, plus the note that tasks 2 and 3 must land before any kitchen playtest (deck floor ladder, floor_deck build).
- `HouseDeck.spec` fingerprint now also covers House.doors, exterior openings (and count), living and bath scopes plus the kitchen fixes other than deck, and surface materialId, cond and flaw. Baseline recomputed from b744d4c^ in a temporary git worktree (removed afterwards); the old surfaces hash changed because it now includes the new fields, all other old hashes stayed equal.
- Check: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes.
- Not changed: the `RoomMarks` client still draws the deck as a scope room (Scope.rooms unchanged); task 3 concern.
