# Phase 5 plan: Whole house and buildable walls

Source: Ari, 2026-12-17 (thread "Build Phase 3 of the alpha"): "render a whole house ... a
continuous realistic setting ... other rooms are there and so is an exterior ... for certain
rounds only certain rooms on limits. Walls should also be buildable ... floors should auto
segment around wall changes (possibility for open concept renovations)". Ari chose to build
this now, before the Gate B playtest (decision card, 2026-12-17 23:43 UTC). This reverses two
lines of the design doc ("one zone per round, not a whole house" and "knocking down walls" in
the not-in-alpha list); the design doc is updated in task 0.

Branch: `claude/project-thread-88zi52` (restarted from main 949311d). Ledger:
`docs/plans/phase5.ledger.md`. Reports: `docs/plans/reports/phase5-<n>.md`.
Checks after every task: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` in cloud
sessions (toolchain notes: `docs/plans/phase3.ledger.md` header, Blender: `scripts/setup_blender.sh`).
In-engine specs: `python3 scripts/engine_test.py` (needs a session that sees the API key secret).
Studio checks run on Sonnet through Remote Control on Ari's PC (Ari's rule, 2026-12-17).

Goal: one continuous 1990s house on every plot, furnished throughout, with a yard, a street side
and a roof. Each round unlocks a scope (a group of neighbouring rooms); the rest is visible and
locked. Inside the scope players can knock down, add and move interior walls and cut or close
doorways; rooms and floors re-form from the walls on their own.

## Ari's answers

Answered 2026-12-17 23:49 UTC (Ari agreed with the recommended answers, with these notes):

1. Interior walls only: yes. "We will need door parts though... I do want actual door parts
   eventually so we can make them sliding etc." Exterior walls stay fixed; expanding the house
   may be a future update or a special round type. "Love the load bearing column idea."
2. Both sides of a wall in scope to edit it: yes, "but wallpaper always fine" (a face whose
   own room is in scope can always be painted or papered).
3. "Find a real dated 90s ranch to base our design off of." One storey for now; multi storey
   later; a split level maybe one day ("if this will be a royal pain we won't").
4. Floor strip: yes, and "fixing strip shouldn't be super costly".

## Decisions

1. **What players build** (recommended answer 1). Interior walls only: remove, add, move
   (= remove plus add, one undo step), cut a doorway, close a doorway. Straight runs on the
   grid, axis aligned. Exterior walls, windows and the front door stay fixed (expanding the
   house is a later round type). Some interior walls are load bearing: removing one adds a
   beam cost and leaves a visible header beam at ceiling height with a post at each end, plus
   a column at mid span when the opening is longer than 4.2 m (28 cells). Beam, posts and
   column are built by HouseBuilder from the run, not catalog items.
   Doorways are real door parts, not just holes: every doorway (start or cut) gets a frame
   with casing, and its door is a `door` category item mounted in the doorway (decision 17).
2. **Scope** (answer 2). A round's scope is a set of room seeds (decision 6). Every placement,
   surface and wall edit must touch only cells inside scope rooms. A wall may change only when
   the rooms on both sides are in scope. A wall face is a surface of the room it faces, so
   paint and wallpaper on a face are allowed whenever that face's room is in scope, whatever
   is on the other side. Out-of-scope rooms are drawn, furnished and lit, and
   refuse every action (server `out_of_scope`, client shows no ghost there).
3. **The house** (answer 3). One storey, about 3 bed and 2 bath, built from the phase 4 rooms
   plus a main bedroom with ensuite, two small bedrooms and a laundry. It follows the common
   early 1990s builder "split bedroom" ranch (about 1,250 to 1,600 sq ft, for example the
   48 by 42 ft, 3 bed, 2 bath split plans still sold as stock ranch plans): entry foyer at the
   front centre, a vaulted great room behind or beside it, kitchen with breakfast area and a
   sliding glass door to a back deck, the main suite (walk-in closet, ensuite with garden tub
   and cultured marble vanity) at one end, the two small bedrooms and the hall bath at the
   other end, laundry and mudroom between the kitchen and an attached two car garage. Era
   finishes as `docs/design/house-1990s.md` (honey oak, brass, almond, beige carpet,
   wallpaper borders, popcorn ceilings, mauve). The layout is our own, drawn to these
   conventions, not a copy of a specific published plan (CLAUDE.md rule 8). Task 3 draws it
   as a top-down sheet for Ari's taste check before the data is final.
   Lot with front lawn, driveway, back yard, fence and a street edge. Roof hidden while renovating (dollhouse),
   shown in the showcase tour and lobby. Scopes in this phase: the three phase 4 zones
   (kitchen and dining, living and entry, bath and hall), now places in one house. New rooms
   are out of scope only (bedroom scopes are a later phase, so no bedroom catalog yet).
4. **Floors follow walls** (answer 4). Rooms are computed from the walls (decision 5). A floor
   finish belongs to a patch (the floor area a room had in the start house, plus strips from
   removed walls). Replacing the floor of a room replaces every patch in it. A strip left by a
   removed wall is a patch of its own with condition `damaged`, flaw `crack` (bare subfloor),
   fixed like any floor but cheap: patching a strip to match a neighbouring floor is $40 per
   metre of strip (decision 10), and replacing the whole room's floor covers it for free.
   Untouched patches keep their old finish, so a merged room
   can show two floors until the player replaces it.
5. **Cell model.** The house interior is a grid of 0.15 m cells (`Units.GRID`), indexed from
   the house origin. Each cell is `floor`, `wall` or `door`. An interior wall is a straight run
   of `wall` cells one cell thick (today's `interiorThickness` is exactly one cell), so wall
   edits flip cells and nothing else. Exterior walls sit outside the grid boundary as today.
   Rooms are the 4-connected components of `floor` cells; `door` cells join nothing (they are
   thresholds and take the floor of the patch they were cut from). Room ids: each component
   takes the id of the first room seed (in house data order) it contains; a component with no
   seed takes `room_<min cell index>`. Merging kitchen and dining gives `kitchen`.
5a. **Scope by origin** (amended after task 2 review). Each room carries `origins`: the seed
    ids of the start rooms its cells came from (strip cells take the origins of both sides,
    door cells of their run's two sides). A room is in scope when every origin is in a scope
    seed list. So a player who splits their kitchen keeps both halves in scope, and a wall
    over a seed cell renames nothing that matters. Room ids stay as decision 5 (names only).
    A floor patch spanning more than one current room is one floor surface per piece, id
    `<patchId>@<roomId>`, so replacing one room's floor never repaints the other half.
6. **Room seeds.** House data lists rooms as seeds `{ id, name, category, cell }`. Scope and
   fixes refer to seed ids, so they survive merges. Exactly one seed per start room (HouseCheck
   in task 3 asserts it). Scope follows decision 5a (every origin in scope); a merged room
   spanning a scoped and an unscoped start room cannot exist because the wall between them is
   not editable (decision 2). Finishes are never persisted by floor piece id (room ids change
   as walls move); they key on patch plus room membership. Run and door ids must be unique
   across start data and edits (server rejects duplicates, task 5).
7a. **Face pieces** (after task 3). A face that borders more than one room is one wall surface
    per room span, id `wall_<runId>_<side>@<roomId>`, the same way floor pieces split
    (decision 5a); a face bordering one room keeps `wall_<runId>_<side>`. So painting the
    living side of a run never paints its dining stretch, and the scope rule checks each
    span's room. Doorway thresholds (`floor_door_<doorId>`) are not player surfaces: they
    follow the finish of the larger neighbouring room.
7. **Wall faces.** A wall run has two faces, one per side. Surfaces are per face:
   `wall_<runId>_<side>` where side is `a` (the -x or -z side) or `b`. Paint and wallpaper act
   on one face; the "apply to room" toggle paints every face that borders the room. Costs use
   face area (run length times wall height minus openings).
8. **Wall runs as data.** Start walls are runs `{ id, a: Cell, b: Cell, loadBearing? }` (cells
   inclusive, axis aligned). Edits are stored compactly in the house state:
   `removed: { [runId]: true }`, `added: { { id, a, b } }`, `doors: { { id, run, at, width } }`
   and `closed: { [doorId]: true }`. The cell map is recomputed from start runs plus edits,
   never stored.
9. **Edit rules** (server, pure in `WallEdit`):
   - Remove: run exists, not exterior, both sides in scope, no wall mounted item on it (refuse
     `occupied`, client pulses the item), no opening in it other than doorways (they go with it).
   - Add: straight, length 2 to 60 cells, inside the grid, every cell is `floor` or `door`,
     no item footprint on those cells (`occupied`), both sides in scope, does not seal a room
     with no door (a room component with no `door` cell and no exterior door is refused as
     `sealed`; at least one way in).
   - Door: on an existing interior run, width 6 cells (0.9 m), whole width on that run and at
     least 1 cell from a run end or other door, both sides in scope.
   - Close: an existing doorway, both sides in scope, not sealing a room.
   - Every argument from the remote: reject wrong types, NaN and inf; test it.
10. **Costs** (in `Budget`, players see money only): demolition $120 per metre of wall
    removed, beam $1,800 extra per load bearing run, new wall $220 per metre (framing and
    drywall, finished in builder beige), doorway cut $450 (frame and casing included, door
    bought separately), doorway close $380. A floor strip is patched for $40 per metre of
    strip; it is free when the room's whole floor is replaced. Placeholders in the same bands as phase 4; tuned at Gate B.
11. **Walls and placed items.** Wall mounted items keep `wall = <runId>` plus a face side. A run
    that is removed or split by a doorway re-checks its wall items (refuse the edit when any
    item would lose its wall). Amended in task 16c: only hung items (mount `wall`, such as upper
    cabinets, prints, shelves and mirrors) block a removal or move. A floor item (anything not
    hung and not a doorway door) that stands against the run keeps its place and loses its `wall`
    and `face` (it becomes free standing, on the nearest cell where it still fits; the edit is
    refused `occupied` only when no cell fits). Undo restores the wall reference with the item
    history entry. A new wall that would cover a floor item is still refused (decision 9).
12. **Plots and streaming.** Every plot holds a whole house and lot. Plot spacing grows to fit
    the lot (about 40 by 30 m; `SLOT_SPACING` from 400 studs to 520). Plots stay `Persistent`
    for the showcase tour, so task 14 measures phone memory and frame time with 12 furnished
    houses; if it fails, out-of-scope furniture on other players' plots streams as normal
    models (not persistent) and only the scope rooms persist.
13. **Building the shell.** `RoomBuilder` becomes `HouseBuilder`: floors from merged rectangles
    per patch (greedy rectangle cover of each patch's cells), walls from runs with openings
    (phase 4 splitting code reused), exterior walls, roof from the footprint (hip roof from
    Parts and WedgeParts, no CSG), lot parts (lawn, driveway, path, fence, street edge).
    Rebuild only what an edit touches: the runs edited, and the floor patches whose cells
    changed.
14. **Camera and cutaway.** The dollhouse camera frames the scope rooms (bounds of their cells)
    and can pan to see the whole house. The cutaway works on runs; out-of-scope rooms keep the
    cutaway too, so the house reads as one. Out-of-scope rooms are drawn as normal (no
    greying); refusal shows as no ghost.
15. **Bots.** Bots sometimes open the kitchen to the dining room or the living room to the
    entry (remove the run between, about a third of kitchen and living rounds), sometimes cut
    a doorway, and pay the beam when needed. Bot voters treat an open plan as a small plus
    within the content term (decision 16 of phase 4).
16. **Mode transitions** (client, the one table every client brief keeps):

    | From | Event | To |
    |---|---|---|
    | idle | tap catalog card | placing |
    | idle | tap tool (clean ... remove) | tool armed |
    | idle | open catalog, structure tab, tap the Wall card | wall drawing armed (drawer closes) |
    | idle | tap a wall face | wall selected: one row of its surface tiers plus remove, cut door, move (costs, dimming and pulses as before) |
    | surface selected (wall face or floor piece) | tap another surface of the same kind | surface selection grows (multi-select; a tap on a selected one takes it out, the last one out gives idle) |
    | surface selected | tap an item or a surface of the other kind | that target selected alone (a floor tap no longer deselects, decision 22 amended) |
    | surfaces selected | tier, option, Confirm | one RenovateMany, one undo step, selection stays; the tier stays armed and a tap on it previews again |
    | wall selected (idle) | remove | idle after the edit |
    | wall selected (idle) | move or cut door | the wall tool on that run (the rows below) |
    | wall drawing armed | tap a wall face or doorway | wall tool selected (actions: remove, cut door, close door, move) |
    | wall drawing armed | press and drag on floor | drawing wall (ghost run snaps to cells) |
    | drawing wall | release on valid run | idle after Confirm, or wall drawing armed on cancel |
    | wall tool selected | move | drawing wall, old run hidden, one undo step |
    | wall tool selected | cut door | placing door (ghost doorway slides along the run, snapped to legal spots) |
    | placing door | Confirm | idle after the edit; cancel returns to wall tool selected |
    | any | X, Backspace, still right click | previous mode, then idle |
    | wall drawing armed | open the catalog | idle (the other mode ends) |
    | placing, tool armed | tap the Wall card | wall drawing armed (the other mode ends) |
    | any | phase leaves renovate | idle |

    There is no wall tool button: wall drawing is the Wall card of the catalog's structure tab
    (an icon only tab, which also holds the door items).

17. **Doors.** A doorway has an optional door: a `door` category catalog item with mount
    `doorway`, sized to the doorway width (0.75 m and 0.9 m variants), assembled from pieces
    (slab, hinges or track, handle). This phase ships a hinged six panel door in honey oak and
    white, plus a closed hollow core "dated" door for start rooms; the shared casing piece is
    part of the doorway, not the door. The recipe keeps a `kind` (`hinged`, later `sliding`,
    `pocket`, `bifold`) so sliding doors are new recipes, not new code. Removing a doorway
    removes its door (refunded like any item). Doors are drawn closed or half open per round
    (cosmetic only; no physics, CLAUDE.md load speed 3).
18. **Later (recorded, not built).** Multi storey houses; a split level (only if it stays
    simple); house expansion rounds that move exterior walls.

## Shared contracts (task 1)

```luau
-- Types additions
export type Cell = { x: number, z: number } -- integer cell indices from the house origin
export type CellKind = "floor" | "wall" | "door"
export type RunDef = { id: string, a: Cell, b: Cell, loadBearing: boolean? }
export type RoomSeed = { id: string, name: string, category: Category?, cell: Cell }
export type ScopeId = ZoneId -- "kitchen" | "living" | "bath" (renamed meaning: a scope of one house)
export type ScopeDef = {
	scopeId: ScopeId, seeds: { string }, reference: number, icon: string,
	fixes: { FixDef },
}
export type HouseDef = {
	id: string, cells: Cell, -- grid size
	runs: { RunDef }, exterior: { Wall }, -- exterior walls keep the phase 4 Wall shape
	seeds: { RoomSeed }, wallHeight: number, stubHeight: number,
	startItems: { Placement }, startSurfaces: { StartSurface }, -- floors by patch id, walls by face id
	scopes: { [ScopeId]: ScopeDef }, lot: LotDef,
}
-- Runs: a <= b on the varying axis (server normalises added runs).
-- Doors: `at` is the cell offset from the run's `a` end to the door's first cell; `width` is in
-- cells (6 for player cuts, 0.9 m). Start doorways live in HouseDef.doors with ids, so they can
-- be closed without being player edits.
export type DoorDef = { id: string, run: string, at: number, width: number }
export type WallEdits = {
	removed: { [string]: boolean }, added: { RunDef },
	doors: { DoorDef },
	closed: { [string]: boolean },
}
-- HouseDef adds: doors: { DoorDef } (start doorways)
-- Patch ids: `floor_<seedId>` for start patches, `floor_strip_<runId>` for strips.
-- Placement.cellX/cellZ are grid points = Units.cellCorner of area cell (cellX, cellZ);
-- footprints cover area cells.
-- Mount adds "doorway"; Category adds "door"; Placement for a door uses `wall = <doorId>`.
export type RoomInfo = { id: string, seeds: { string }, cells: { number }, rects: { CellRect } }
export type CellRect = { x0: number, z0: number, x1: number, z1: number } -- inclusive cells
-- Brief: `zone` stays as the scope id (no rename across the codebase)
-- Snapshot adds: walls: WallEdits (public: it is the player's own house)
-- Reason adds: "out_of_scope" | "occupied" | "sealed"
-- Placement adds: face: ("a" | "b")? for wall mounts
-- Remotes: EditWall(action: "remove" | "add" | "door" | "close" | "move", ...args) -> Result
--   remove(runId) | add(ax, az, bx, bz) | door(runId, at) | close(doorId) | move(runId, ax, az, bx, bz)
```

Require convention as before: pure modules in `src/shared` with relative string requires
(Lune), server and client reach them by instance path.

Streaming: the plot Model stays `Persistent` (phase 3 decision); new lot and roof parts live
under it. Task 14 may change this (decision 12).

## Tasks

Owner `luau-implementer` unless named; review tier in brackets.

0. **Design doc and roadmap** (main): update the design doc (whole house, buildable walls,
   scopes) and write `docs/design/roadmap-phase5.md` with this phase's lines and Ari's quotes.
1. **Contracts** [reviewer]: the types and remote above, `Units` helpers for cells, Remotes
   entry with server stub returning `bad_args`. Specs for the cell helpers.
2. **CellMap and RoomGraph** [reviewer]: pure `src/shared/house/CellMap.luau` (cells from runs,
   edits and doors) and `RoomGraph.luau` (components, room ids per decision 5, patches per
   decision 4, greedy rectangles, faces per run per decision 7, which rooms border a run).
   Specs: merging kitchen and dining keeps id `kitchen`; a new wall splits a room and the new
   part gets `room_<n>`; door cells join nothing; strip patches appear on removal; rectangles
   cover each patch exactly once; 50 random edit sequences keep invariants.
3. **The 1994 house** [reviewer]: first a layout sheet (top-down PNG from a script, rooms
   named, sizes in metres) per decision 3, added to `docs/design/house-1990s.md` and shown to
   Ari (taste check, the build continues meanwhile); then `src/shared/house/House1994.luau`
   with the new rooms, lot, load bearing runs (the kitchen to dining run is load bearing,
   kitchen to living is not), start items for every room (new rooms use the dated pieces from
   task 11 as greybox until art lands), start surfaces per patch and face, scopes from the
   three phase 4 zones with their fixes and references, surprises re-targeted in
   `ZoneSurprises` (server). `HouseCheck` replaces `ZoneCheck` (start items legal, scopes'
   seeds exist, runs on the grid, exterior encloses the grid). Zones registry becomes a scope
   view over the house (kept API: `Zones.get`, `Zones.available`, `Zones.isZoneId`).
4. **HouseState on the house** [reviewer]: state holds the house, scope and `WallEdits`;
   placements and surfaces checked against scope (`out_of_scope`), Grid and PlaceMath read
   rooms from RoomGraph instead of RoomRect lists, surfaces become patches and faces, Budget
   areas from faces and patches. Port every existing spec (they run on the kitchen scope).
5. **Wall edits on the server** [reviewer]: `WallEdit` pure rules (decision 9), HouseState
   `editWall` with undo and redo, costs (decision 10), strip patches, wall item checks
   (decision 11), the EditWall remote in HouseService with ArgCheck. Specs for every rule and
   threshold (2 and 60 cells, 1 cell from ends, sealing, both sides in scope, NaN, inf).
6. **HouseBuilder** [reviewer]: shell from the house and edits (decision 13), incremental
   rebuild on edit, exterior, roof, lot; PlotService builds houses, spacing (decision 12);
   floor patches render their finish and the strip flaw. Engine spec in `tests/engine/` that
   builds the house, applies a removal and a new wall, and checks no part pokes into a room.
7. **Rounds and scopes** [reviewer]: RoundBrief draws a scope; the house persists on the plot,
   each round resets the house to start and applies the scope (no shell swap); surprises per
   scope; to-do panel and fixes from the scope; lobby shows the whole house with the roof.
8. **Camera, cutaway and selection** [sonnet-review]: decision 14; selection of wall faces by
   run and side; out-of-scope rooms give no ghost; keep the mode table.
9. **Wall tool** [sonnet-review]: belt button, the mode table rows for the wall tool, drawing a
   run with a cell-snapped ghost and live cost, selecting a face to remove, cut a door, close a
   door or move; Confirm like placement; touch first (one finger draws, two fingers still pan),
   `Camera:ScreenPointToRay` for `InputObject` positions; no text, icons only.
10. **Bots and voters** [reviewer]: decision 15; 50 seeds per scope stay valid; spec that
    about a third of kitchen and living rounds open the plan.
11. **Art: out-of-scope rooms and doors** (asset-builder): dated bed, dresser, nightstand,
    washer, dryer, wire shelf; door pieces per decision 17 (hollow core slab, six panel slab,
    hinges, brass knob, shared casing) and the beam, post and column pieces of decision 1;
    caps as before; render sheet; upload in a fresh session. Catalog entries for the doors
    and the `doorway` mount (placement, budget, bots) go with task 5.
12. **Art: exterior textures** (asset-builder): vinyl siding, shingles, grass, asphalt, concrete,
    fence boards; baked like phase 4 materials; upload in a fresh session.
13. **Engine tests** (cloud, fresh session): run `scripts/engine_test.py` on the house build and
    wall edit specs.
14. **Performance pass** (Sonnet, Remote Control on Ari's PC, needs-ari): 12 furnished houses,
    phone emulator memory and frame time, compare against phase 4; apply decision 12's
    fallback if needed (code change goes back to a cloud task).
15. **Studio functional pass** (Sonnet, Remote Control): every scope, wall remove, add, move,
    door, close, load bearing beam, strip patch, merged floor replace, undo and redo, bots,
    showcase with roof, phone and PC screenshots.
16. **Fixes from tasks 14 and 15.**
17. **Phone check and Gate B** (needs-ari): Ari's real-phone check (touch drag untested since
    phase 4) and the Gate B playtest. Gate question: do friends ask for a second round without
    being prompted?

Order: 0 and 1, then 2 to 7 in order (each needs the last), 8 and 9 after 7, 10 after 5, 11
and 12 any time (art), 13 after 6, then 14 to 17.
