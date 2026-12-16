# Phase 1 plan: Foundation

Source: `docs/design/roadmap-phase1.md` (copied from the design doc). Branch: `phase/phase1`.
Ledger: `docs/plans/phase1.ledger.md`. Reports: `docs/plans/reports/phase1-<n>.md`.
Checks after every task: `bash scripts/check.sh`.

Goal: one test room per player, a dollhouse camera with wall cutaway, tap to select, ghost
placement with confirm, undo and redo, and kitchen cabinets built by the furniture assembler,
working by touch first and by mouse and keyboard. Gate A at the end.

## Decisions made while planning

1. **Roadmap file.** `docs/design/roadmap-phase1.md` did not exist; it was copied from the
   design doc's roadmap and the sections phase 1 touches.
2. **Units.** All shared math is in meters, Y up. 1 stud = 0.28 m (from the furniture skill).
   Conversion happens only at the Roblox edge (`Units.toStuds`).
3. **Grid.** Floor grid step is 0.15 m, so 60 and 90 cm cabinets centred on a grid point have
   edges on the grid. Rotation is stored as an integer `rot` in 15-degree steps, 0 to 23.
4. **Rotation convention.** Angle = `rot * 15` degrees about +Y, applied as
   `CFrame.Angles(0, math.rad(angle), 0)`. Pure math rotates a local offset `(x, z)` as
   `x' = x*cos(a) + z*sin(a)`, `z' = -x*sin(a) + z*cos(a)`, which matches that CFrame.
   An item's front faces local -Z (Roblox LookVector).
5. **Origins.** Every piece and every catalog item has its origin at its base centre (bottom
   face centre). Room-local coordinates have (0, 0) at the inner floor's minimum corner.
6. **Requires.** String requires (`require("./Types")`) everywhere, so the same file runs in
   Studio and under Lune. Pure modules (grid, recipes, placement state, camera math, gestures,
   cutaway math) never touch Roblox globals, so Lune tests can cover them.
7. **Tests.** Lune runs `tests/**/*.spec.luau` through `tests/run.luau` (task 0). No TestEZ.
8. **Undo lives on the server.** Each player's history (place, move, remove; cap 100) is
   server state. Undo and redo are remotes. Undo always restores a state that was valid, so it
   is not re-validated against collisions.
9. **Remotes.** RemoteFunctions for requests (the client waits for ok or a reason), one
   RemoteEvent per server push. Server never invokes a client. Rate limit: token bucket of 20,
   refilled at 10 per second, per player, shared by all placement remotes.
10. **Full snapshots.** After every change the server sends that player's whole placement list
    plus `canUndo` and `canRedo`. A zone holds tens of items, so this is small and avoids
    delta bugs.
11. **Plots.** Each player gets a private copy of the test room on join, in slot `i` at
    x = `i * 400` studs. Slots free on leave. Round state and 8-plot layout are phase 3.
12. **Phase 1 catalog.** Kitchen base cabinets only: 2 frames (60, 90 cm), 4 doors (raised
    oak and shaker, 45 and 60 cm), 2 handles, 4 tops, combined into 4 catalog items with 2 or
    3 colour options each. Prices are placeholders. Wall cabinets, wall snapping and
    back-to-wall snapping wait for phase 2.
13. **Greybox fallback.** The assembler uses a MeshPart from `ReplicatedStorage.Assets.Pieces`
    named after the piece id if it exists, otherwise a box Part of the piece's size. So all
    code works before Ari imports meshes, and import needs no code change.
14. **Sockets as data.** Piece sizes and socket offsets live in `src/shared/furniture/Pieces.luau`.
    Blender reads them from a JSON dump (`lune run art/tools/dump_pieces`), so the numbers have
    one source.
15. **Blocked placement shows no words.** Hard rule 3 wins over the doc's "short reason": a
    blocked ghost turns brick red and the item it overlaps pulses brick. Out of bounds just
    shows red.
16. **Icons.** Placeholder icons are drawn from Frames and UIStroke in `src/client/ui/Icons.luau`
    (check, cross, arrows, rotate, undo, redo, move, remove). No glyph fonts, no emoji, no
    image assets until the icon family exists.
17. **UI library.** Phase 1 UI is plain Instances built in code. React-lua (design doc) comes
    with Wally in phase 2, when there is enough UI to justify it. No Wally in phase 1.
18. **Input.** A small `InputActions` module maps actions to keys and touch buttons and tracks
    `UserInputService.PreferredInput`. Moving it onto the Input Action System later only
    changes that module. Gamepad is out of scope.
19. **Character.** On spawn the avatar is moved beside the plot and its movement controls are
    disabled on the client, so WASD pans the camera instead of walking. `StarterPlayer`
    `DevComputerMovementMode` and `DevTouchMovementMode` are `Scriptable` in the Rojo project;
    `GetControls():Disable()` stays as a backup.
20. **Not in phase 1:** tall-furniture see-through (only walls and wall-mounted items cut),
    long-press condition info (conditions are phase 2), room chips (one room), haptics,
    multi-room zones, saving.
21. **Load speed.** `Workspace.StreamingEnabled = true`, furniture models are
    `ModelStreamingMode = Atomic`, each player's `ReplicationFocus` is their plot, and catalog
    thumbnails are built lazily when the drawer first opens. Pieces are cloned from one shared
    asset folder so meshes load once.
22. **Lean Blender previews.** One preview per family (not per piece), 512 px, Workbench
    (material colour, studio light) or Cycles CPU at 16 samples, Standard view transform.
    EEVEE runs on software GL in the cloud container and takes 40 s even for a cube; avoid it. The 1024 px render is only for Ari's
    review in the last art round.
23. **Studio MCP is not connected in this cloud session**, so every Studio and device step is
    batched into tasks 15 and 16 as `needs-ari`.

24. **Require paths (added during task 4).** Rojo puts `src/server`, `src/client` and
    `src/shared` in different services, so a relative string require cannot cross them.
    Every pure module lives under `src/shared` and uses only relative string requires inside
    that tree. Scripts in `src/server` and `src/client` require shared modules by instance
    path (`require(ReplicatedStorage.Shared.placement.Grid)`) and their own siblings by
    relative string. No `.luaurc` aliases.

25. **Plot hand-off (added during task 6).** On assignment the server sets Player
    attributes `RoomId` (string), `PlotSlot` (number) and `PlotOrigin` (CFrame, set last), and
    fires `PlotAssigned` once. Clients read the attributes (waiting on
    `GetAttributeChangedSignal("PlotOrigin")` if unset) and treat the event as a hint only.
    The plot's `Room` model is `PersistentPerPlayer` for its owner, so walls never stream out
    under the camera; client code still `WaitForChild`s each wall's `Full` and `Stub`.

26. **One input router (added after task 8).** Only the client entry (task 13) reads touch
    and mouse button 1 from `UserInputService`. It feeds one `Gestures` instance, calls
    `tick` every RenderStepped, and offers each event in order to the placement controller,
    then the selection controller, then the camera; the first one that returns true consumes
    it. So the camera exposes `handleGesture(e): boolean` instead of reading touches itself,
    and `setDragClaimed` is dropped. Right-drag, middle-drag, wheel and WASD stay inside the
    camera module, since nothing else uses them.

No open question changed what gets built, so nothing was sent to Ari before building.

## Shared contracts (fixed by task 1, quoted by later tasks)

```luau
-- src/shared/Units.luau
Units.METERS_PER_STUD = 0.28
Units.GRID = 0.15            -- meters per grid cell
Units.ROT_STEP_DEG = 15
Units.ROT_STEPS = 24
Units.toStuds(m: number): number
Units.toMeters(studs: number): number

-- src/shared/Types.luau
export type Vec3 = { x: number, y: number, z: number }   -- meters
export type Vec2 = { x: number, z: number }               -- meters, floor plane
export type PieceKind = "frame" | "door" | "handle" | "top"
export type PieceDef = {
	id: string,
	family: string,                  -- "cabinet"
	kind: PieceKind,
	size: Vec3,                      -- bounding box, meters
	sockets: { [string]: Vec3 },     -- offsets from this piece's origin (base centre)
	slot: string,                    -- "paint" | "wood" | "metal" | "stone"
	price: number,                   -- dollars
}
export type RecipePart = { piece: string, to: number?, socket: string? }
	-- parts[1] is the root (no to/socket); others attach their origin to parts[to].sockets[socket]
export type Finish = { color: string, material: string }  -- hex "#RRGGBB", Enum.Material name
export type Swatch = { name: string, finishes: { [string]: Finish } }  -- slot -> finish
export type CatalogItem = { id: string, parts: { RecipePart }, swatches: { Swatch } }
export type ResolvedPart = { piece: string, offset: Vec3, size: Vec3, slot: string }
export type Resolved = { parts: { ResolvedPart }, footprint: Vec2, height: number, price: number }
export type Placement = { id: string, itemId: string, swatch: number, cellX: number, cellZ: number, rot: number }
export type Wall = { id: string, a: Vec2, b: Vec2, normal: Vec2 }   -- inner-face segment, outward normal
export type RoomDef = { id: string, size: Vec2, wallHeight: number, wallThickness: number, stubHeight: number, walls: { Wall } }
export type Reason = "ok" | "bad_args" | "unknown_item" | "out_of_bounds" | "overlap"
	| "not_found" | "rate_limited" | "nothing_to_undo" | "nothing_to_redo" | "no_plot"
export type Result = { ok: boolean, reason: Reason, id: string? }
export type Snapshot = { placements: { Placement }, canUndo: boolean, canRedo: boolean }

-- src/shared/Remotes.luau  (Folder "Remotes" in ReplicatedStorage)
-- RemoteFunction Place(itemId: string, swatch: number, cellX: number, cellZ: number, rot: number) -> Result
-- RemoteFunction Move(id: string, cellX: number, cellZ: number, rot: number) -> Result
-- RemoteFunction Remove(id: string) -> Result
-- RemoteFunction Undo() -> Result
-- RemoteFunction Redo() -> Result
-- RemoteEvent    PlotAssigned(roomId: string, origin: CFrame)       server -> client
-- RemoteEvent    PlacementsChanged(snapshot: Snapshot)              server -> client
Remotes.setupServer(): Remotes   -- creates the folder and instances; call once
Remotes.get(): Remotes           -- client: waits for the folder (timeout 10 s, then errors)
-- Remotes is a typed table: { Place: RemoteFunction, ..., PlotAssigned: RemoteEvent, ... }
```

Instance conventions (task 6 and 7 create them, client tasks read them):

- `workspace.Plots.Plot_<slot>`: Model with attribute `OwnerUserId`. Children: `Room` (floor
  and walls) and `Furniture` (placed items).
- Each wall is a Model `Wall_<id>` with attributes `NormalX`, `NormalZ` (outward, room-local
  rotated into world), children `Full` (Part, full height) and `Stub` (Part, `stubHeight`,
  starts with `LocalTransparencyModifier = 1` set on the client).
- Each placed item is a Model named by placement id, attributes `PlacementId`, `ItemId`,
  `Swatch`, with `PrimaryPart` = `Hitbox` (invisible, CanCollide false, CanQuery true, size of
  the footprint by `height`).

## Tasks

Order: contracts, pure logic with tests, Roblox adapters, server, client, art, then the
needs-ari batch. Tasks 1 to 14 need no Studio.

Every pure module (Grid, Recipe, Pieces, Catalog, PlacementState, RateLimit, CameraMath,
Gestures, CutawayMath) must never require `Remotes`, `Assembler`, `World` or anything that
touches `game` at load, even indirectly, or its Lune tests crash.

### Task 1: Shared contracts
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Write the units, types and remotes modules exactly as quoted above.
- **Files:** `src/shared/Units.luau`, `src/shared/Types.luau`, `src/shared/Remotes.luau`,
  `tests/shared/Units.spec.luau`.
- **Interfaces:** the "Shared contracts" block above, verbatim names and fields.
- **Done when:** `bash scripts/check.sh` passes; Units spec covers `toStuds(0.28) == 1` and
  the round trip; `Remotes.setupServer` is idempotent (second call returns the same
  instances); `Remotes.get` errors with a clear message after 10 s. Remotes.luau may use
  Roblox globals (it is not unit-tested).
- **Report:** `docs/plans/reports/phase1-1.md`.

### Task 2: Grid and footprint math
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Pure module that both server and client use to snap, rotate and validate a
  placement.
- **Files:** `src/shared/placement/Grid.luau`, `tests/shared/Grid.spec.luau`.
- **Interfaces:** `Units`, `Types.Vec2`, `Types.Placement`, `Types.RoomDef`, `Types.Reason`.
- **API:**
  - `Grid.cellCenter(cellX, cellZ): Vec2` (meters, room-local)
  - `Grid.snap(p: Vec2): (number, number)` nearest cell
  - `Grid.angle(rot): number` radians; `Grid.rotate(v: Vec2, rot): Vec2` (decision 4 formula)
  - `Grid.corners(center: Vec2, footprint: Vec2, rot): { Vec2 }` 4 corners
  - `Grid.overlaps(a: {Vec2}, b: {Vec2}): boolean` 2D separating-axis test; touching edges
    (within 1e-4 m) do not overlap
  - `Grid.inBounds(corners, room): boolean` all corners inside `[0, size.x] x [0, size.z]`
    with 1e-4 tolerance
  - `Grid.check(room, footprintOf: (itemId) -> Vec2?, placements: {Placement}, candidate: Placement, ignoreId: string?): (Reason, string?)`
    returns `"unknown_item"`, `"out_of_bounds"`, `"overlap"` (plus the id it hits) or `"ok"`
  - `Grid.validArgs(cellX, cellZ, rot): boolean` integers, finite, |cell| <= 1000, 0 <= rot <= 23
- **Done when:** tests cover snapping at cell edges, rot 0/6/12/18 and a 15-degree step,
  two 0.6 m squares side by side (touching, ok), overlapping by 1 cm (overlap), a 45-degree
  item clipping a corner, out of bounds by one cell, NaN and 1.5 rejected by `validArgs`;
  check script passes.
- **Report:** `docs/plans/reports/phase1-2.md`.

### Task 3: Pieces, catalog and recipe resolver
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** The phase 1 cabinet data and the pure resolver that turns a catalog item into
  positioned parts, a footprint and a price.
- **Files:** `src/shared/furniture/Pieces.luau`, `src/shared/furniture/Catalog.luau`,
  `src/shared/furniture/Recipe.luau`, `tests/shared/Recipe.spec.luau`,
  `art/tools/dump_pieces.luau`.
- **Interfaces:** `Types.PieceDef`, `RecipePart`, `Swatch`, `CatalogItem`, `ResolvedPart`,
  `Resolved`.
- **Pieces** (meters; sockets are offsets from the piece's base centre; front is -Z):

  | id | kind | size x, y, z | sockets | slot | price |
  |---|---|---|---|---|---|
  | frame_base60 | frame | 0.60, 0.87, 0.58 | TopSocket (0, 0.87, -0.02); DoorSocket (0, 0.10, -0.30) | paint | 900 |
  | frame_base90 | frame | 0.90, 0.87, 0.58 | TopSocket (0, 0.87, -0.02); DoorSocketL (-0.225, 0.10, -0.30); DoorSocketR (0.225, 0.10, -0.30) | paint | 1200 |
  | door_raised_60 | door | 0.596, 0.72, 0.02 | HandleSocketL (-0.25, 0.60, -0.01); HandleSocketR (0.25, 0.60, -0.01) | wood | 350 |
  | door_raised_45 | door | 0.446, 0.72, 0.02 | HandleSocketL (-0.175, 0.60, -0.01); HandleSocketR (0.175, 0.60, -0.01) | wood | 280 |
  | door_shaker_60 | door | 0.596, 0.72, 0.02 | same as door_raised_60 | paint | 420 |
  | door_shaker_45 | door | 0.446, 0.72, 0.02 | same as door_raised_45 | paint | 330 |
  | knob_brass | handle | 0.03, 0.03, 0.03 | none | metal | 25 |
  | pull_bar_black | handle | 0.012, 0.16, 0.035 | none | metal | 40 |
  | top_laminate_60 | top | 0.60, 0.03, 0.62 | none | stone | 180 |
  | top_laminate_90 | top | 0.90, 0.03, 0.62 | none | stone | 260 |
  | top_quartz_60 | top | 0.60, 0.03, 0.62 | none | stone | 520 |
  | top_quartz_90 | top | 0.90, 0.03, 0.62 | none | stone | 760 |

  Door origins sit at the door's base centre, so DoorSocket z -0.30 puts the 2 cm door just
  in front of the 0.58 frame. Handle origins are their mounting point on the door face.
- **Catalog** (4 items): `cab_base60_oak` (frame_base60, door_raised_60 at DoorSocket,
  knob_brass at the door's HandleSocketR, top_laminate_60 at TopSocket); `cab_base90_oak`
  (frame_base90, door_raised_45 at DoorSocketL and DoorSocketR, knobs at the inner edges:
  left door HandleSocketR, right door HandleSocketL, top_laminate_90); `cab_base60_shaker`
  and `cab_base90_shaker` (same shapes with shaker doors, pull_bar_black, quartz tops).
  Oak swatches: "Honey oak" and "Dark oak" (wood and paint slots both oak colour, material
  Wood; brass metal; almond laminate stone, SmoothPlastic). Shaker swatches: "White",
  "Sage", "Navy" (paint, SmoothPlastic; black metal; white quartz, Marble). Pick plain,
  non-branded hex values.
- **Recipe API:** `Recipe.resolve(item): Resolved` (offsets accumulate through `to` chains;
  footprint = root frame size x, z; height = max part top; price = sum of piece prices),
  `Recipe.validate(item): { string }` (list of problems: unknown piece, bad `to`, missing
  socket, swatch missing a slot used by a part, material not in an allowed list),
  `Recipe.footprintOf(itemId): Vec2?` and `Recipe.get(itemId): CatalogItem?` (cached).
- **Dump tool:** `lune run art/tools/dump_pieces` writes `art/out/pieces.json` with every
  piece (id, kind, size, sockets, slot) for Blender.
- **Done when:** tests resolve `cab_base90_oak` and check the right knob lands at
  x = 0.225 - 0.175 = 0.05, y = 0.10 + 0.60 = 0.70, z = -0.30 - 0.01 = -0.31; every catalog
  item validates with no problems; a broken test item reports each problem; prices sum
  correctly; the dump tool runs; check script passes.
- **Report:** `docs/plans/reports/phase1-3.md`.

### Task 4: Placement state and undo history
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Pure per-player state: placements plus an undo/redo history, with every change
  validated by `Grid.check`.
- **Files:** `src/shared/placement/PlacementState.luau`, `tests/shared/PlacementState.spec.luau`.
- **Interfaces:** `Types.Placement`, `Reason`, `Result`, `Snapshot`, `RoomDef`;
  `Grid.check`, `Grid.validArgs`; `Recipe.get`, `Recipe.footprintOf`.
- **API:** `PlacementState.new(room: RoomDef): State`; methods `place(itemId, swatch, cellX,
  cellZ, rot): Result`, `move(id, cellX, cellZ, rot): Result`, `remove(id): Result`,
  `undo(): Result`, `redo(): Result`, `snapshot(): Snapshot`, `get(id): Placement?`.
  Ids are `"p" .. n` from a per-state counter. Swatch must be an integer in
  `1..#item.swatches`. Any new change clears redo. History cap 100 (oldest dropped).
  Undo of place removes; of remove re-adds with the same id; of move moves back. Returned
  placements are copies; callers can never mutate internal state.
- **Done when:** tests cover place, overlap rejection, bad args, unknown item, move onto
  itself (allowed, ignoreId), move into overlap, remove unknown id, undo/redo chains across
  all three op types, redo cleared by a new change, the 100 cap, snapshot copies; check passes.
- **Report:** `docs/plans/reports/phase1-4.md`.

### Task 5: Assembler and world transforms
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** The Roblox side of the furniture system: build a Model from a catalog item and
  swatch, and place it in a plot.
- **Files:** `src/shared/furniture/Assembler.luau`, `src/shared/placement/World.luau`.
- **Interfaces:** `Recipe.resolve`, `Recipe.get`, `Units`, `Grid.cellCenter`, `Grid.angle`,
  instance conventions above.
- **API:** `Assembler.build(itemId, swatchIndex, opts: { ghost: boolean? }): Model` (pieces
  from `ReplicatedStorage.Assets.Pieces[pieceId]` cloned if present, else a box Part sized in
  studs; colour and material from the swatch's finish for the piece's slot; anchored,
  CanCollide false for ghosts; adds the `Hitbox` PrimaryPart; pivot at the item's base
  centre; `ModelStreamingMode = Atomic`). `World.itemCFrame(origin: CFrame, cellX, cellZ,
  rot): CFrame`; `World.toRoomLocal(origin: CFrame, worldPos: Vector3): Vec2` (meters).
  Ghost mode: all parts `Transparency = 0.5`, `CastShadow = false`, `CanQuery = false`.
- **Done when:** check script passes; a Lune spec builds `World.itemCFrame` round trips with
  `World.toRoomLocal` using `@lune/roblox` datatypes injected through a small parameter (only
  if this stays simple; otherwise note it for the Studio check in task 15).
- **Report:** `docs/plans/reports/phase1-5.md`.

### Task 6: Plots and room builder
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Give each joining player a private copy of the test room and free it on leave.
- **Files:** `src/shared/rooms/TestRoom.luau` (RoomDef: 5.4 x 4.2 m, wall height 2.4,
  thickness 0.12, stub 0.45, four walls N, E, S, W with outward normals),
  `src/server/plots/RoomBuilder.luau`, `src/server/plots/PlotService.luau`,
  `default.project.json` (Workspace `StreamingEnabled = true`; StarterGui
  `ScreenOrientation = LandscapeSensor`).
- **Interfaces:** `Types.RoomDef`, `Units`, `Remotes.PlotAssigned`, instance conventions.
- **API:** `RoomBuilder.build(room, origin: CFrame): Model` (floor Part, `Wall_<id>` models
  with `Full`, `Stub`, normal attributes); `PlotService.start(onAssigned: (player, plot:
  Model, origin: CFrame) -> ())`, `PlotService.getPlot(player): (Model?, CFrame?)`.
  On spawn: move the character beside the plot (outside the walls), set
  `player.ReplicationFocus` to the plot floor, fire `PlotAssigned`. Max 8 slots; a ninth
  player gets no plot and a server warning.
- **Done when:** check passes; RoomDef walls are unit-tested (normals point away from the room
  centre, segments match the size); Studio look-check is in task 15.
- **Report:** `docs/plans/reports/phase1-6.md`.

### Task 7: Placement service and server entry
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Wire the remotes to `PlacementState`, rate-limit them, keep each plot's models
  in step with its state, and push snapshots.
- **Files:** `src/shared/net/RateLimit.luau`, `tests/shared/RateLimit.spec.luau`,
  `src/server/placement/PlacementService.luau`, `src/server/Main.server.luau` (replace the
  smoke print).
- **Interfaces:** `Remotes`, `PlacementState`, `Assembler.build`, `World.itemCFrame`,
  `PlotService`, `Types.Result`, `Snapshot`.
- **Rules:** check every argument's type with `typeof` before use (`bad_args` otherwise);
  rate limit first (`rate_limited`); a player can only touch their own plot's state; after
  any ok result rebuild only the models that changed (add, move by `PivotTo`, destroy) and
  fire `PlacementsChanged` to that player only; clean up state and connections on leave.
  `RateLimit.new(capacity, perSecond, now: () -> number)` with `take(key): boolean`, clock
  injected so it is testable.
- **Done when:** RateLimit spec covers burst, refill and per-key isolation; check passes.
- **Report:** `docs/plans/reports/phase1-7.md`.

### Task 8: Gestures and input actions
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Turn raw touch and mouse input into tap, drag, pan, pinch, orbit and hold, and
  give the rest of the client one place to bind actions and read the preferred input.
- **Files:** `src/shared/input/Gestures.luau` (pure), `tests/shared/Gestures.spec.luau`,
  `src/client/input/InputActions.luau`.
- **Gestures API:** `Gestures.new(config?)` with `feed(id, phase: "begin"|"move"|"end",
  x, y, t)` returning a list of events: `tap {x, y}` (one finger, under 0.25 s and 10 px),
  `dragStart/drag/dragEnd {x, y, dx, dy}` (one finger past 10 px), `pinch {scale, cx, cy}`
  and `orbit {dx, dy}` (two fingers: distance change is pinch, shared movement is orbit),
  `hold {x, y}` (one finger still for 0.4 s, checked on `move` and by `tick(t)`). A second
  finger cancels a one-finger drag with `dragEnd`.
- **InputActions API:** `InputActions.preferred(): "Touch" | "KeyboardAndMouse" | "Gamepad"`
  and `onPreferredChanged(fn)` from `UserInputService.PreferredInput`;
  `InputActions.bindKey(action: string, keys: { Enum.KeyCode }, fn)`; `unbind(action)`.
  Never guess the device from `TouchEnabled`.
- **Done when:** Gestures spec covers each event and the tap-versus-drag threshold;
  check passes.
- **Report:** `docs/plans/reports/phase1-8.md`.

### Task 9: Dollhouse camera
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** A 3/4 orbit camera around the player's room with touch and mouse controls.
- **Files:** `src/shared/camera/CameraMath.luau` (pure), `tests/shared/CameraMath.spec.luau`,
  `src/client/camera/DollhouseCamera.luau`.
- **Interfaces:** `Types.RoomDef`, `Units`, `Gestures` events, `InputActions`,
  `Remotes.PlotAssigned`.
- **CameraMath:** state `{ yaw, pitch, distance, focus: Vec2 }`; defaults yaw 45 degrees,
  pitch 50, distance fits the room; `orbit(s, dYaw, dPitch)` with pitch clamped 25 to 75;
  `zoom(s, factor)` clamped 3 m to 14 m; `pan(s, dRight, dForward)` camera-relative, focus
  clamped to the room rect plus 1 m; `quarterTurn(s, dir)` snaps yaw to the next 45 + 90k
  degrees; `pose(s): (Vec3 eye, Vec3 target)` in room-local meters.
- **Controls:** touch one-finger drag on empty floor pans, pinch zooms, two-finger drag
  orbits; mouse right-drag orbits, middle-drag and WASD pan, wheel zooms. Quarter-turn
  buttons come from the HUD (task 11) through `DollhouseCamera.quarterTurn(dir)`. The camera
  eases toward its target pose (about 0.12 s) instead of snapping. Camera type Scriptable.
  Per decision 26: `DollhouseCamera.start(room: RoomDef, origin: CFrame)`,
  `handleGesture(e: Gestures.Event): boolean` (drag pans, pinch zooms, orbit orbits; returns
  true when used), `quarterTurn(dir)`, `onChanged(fn): () -> ()` (fires after the pose
  changes, for the cutaway), `getPose(): (Vector3, Vector3)` in world space, and
  `screenToRoom(x, y): Vec2?` (ray from the camera through the screen point onto the room's
  floor plane, in room-local meters; nil if it misses).
- **Done when:** CameraMath spec covers clamps, quarter-turn from odd yaws and pose;
  check passes.
- **Report:** `docs/plans/reports/phase1-9.md`.

### Task 10: Wall cutaway
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Drop walls that face the camera to knee-high stubs, with the items mounted on
  them, and fade them back when the camera moves on.
- **Files:** `src/shared/camera/CutawayMath.luau` (pure), `tests/shared/CutawayMath.spec.luau`,
  `src/client/camera/Cutaway.luau`.
- **Interfaces:** wall instance conventions, `Types.Wall`.
- **Rules:** a wall is cut when `dot(normal, eye - wallMidpoint) > 0`. Cut walls fade
  `Full.LocalTransparencyModifier` to 1 and `Stub` to 0 over 0.15 s; restoring reverses it.
  Items tagged with attribute `MountedOn = <wallId>` fade with their wall (none exist in
  phase 1; support it anyway). Re-evaluate only when the camera's yaw changes by more than
  1 degree, not every frame. No remotes.
- **Done when:** CutawayMath spec covers the four default quarter-turn views (exactly two
  walls cut at each 45-degree yaw); check passes.
- **Report:** `docs/plans/reports/phase1-10.md`.

### Task 11: HUD layout
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** The phase 1 screen: catalog drawer on the left, tool belt along the bottom,
  commit cluster bottom right, undo and redo, quarter-turn buttons, all touch-first.
- **Files:** `src/client/ui/Theme.luau` (palette, corner radius 12, Builder Sans),
  `src/client/ui/Icons.luau`, `src/client/ui/Hud.luau`.
- **Interfaces:** `InputActions.preferred`, `Catalog`, `Assembler.build` (thumbnails).
- **Hud API:** `Hud.new(): Hud` building one ScreenGui (`ScreenInsets = CoreUISafeInsets`,
  `ResetOnSpawn = false`). Signals (plain callback lists are fine): `onCatalogPick(itemId,
  swatch)`, `onConfirm`, `onCancel`, `onRotate(kind: "tap" | "hold")`, `onNudge(dx, dz)`,
  `onUndo`, `onRedo`, `onQuarterTurn(dir)`, `onMove`, `onRemove`. Setters:
  `setMode("idle" | "placing" | "selected")` (shows the right controls),
  `setCanUndo(b)`, `setCanRedo(b)`, `setBlocked(b)` (confirm greys out), `pulse(control)`
  and `stopPulse()`. Catalog thumbnails are ViewportFrames built the first time the drawer
  opens. Key hints (small key caps on buttons) show only when preferred input is keyboard
  and mouse and swap live.
- **Rules:** buttons at least 44 x 44 points with gaps; scale-based layout with
  `UISizeConstraint` and `TextSize` limits; layouts switch on `GuiService.ViewportDisplaySize`;
  nothing in the top corners; no explanatory text, labels only for swatch names; remove is
  brick; confirm is safety orange with charcoal icon.
- **Done when:** check passes; layout look-check is in task 15.
- **Report:** `docs/plans/reports/phase1-11.md`.

### Task 12: Placement controller
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Ghost placement from the catalog: snapped ghost in the middle of the view, drag
  or tap to move, nudge, rotate, red when blocked, confirm sends `Place`.
- **Files:** `src/client/placement/PlacementController.luau`.
- **Interfaces:** `Remotes.Place`, `Remotes.Move`, `Grid.check`, `Grid.snap`,
  `Recipe.footprintOf`, `Assembler.build({ ghost = true })`, `World`, `Hud` signals,
  `Gestures` events, `DollhouseCamera.screenToRoom`, latest `Snapshot`.
- **Rules:** `begin(itemId, swatch)` places a ghost at the cell under the screen centre
  (ray to the floor plane). A drag that starts on the ghost moves it (snapped per frame; it
  returns true from `handleGesture`, so the camera never sees that drag); a tap on empty floor moves the ghost there; nudge moves
  one cell; rotate tap is +6 steps, hold repeats +1 step every 0.2 s; R rotates 90, Q/E 15;
  Esc cancels; Enter or a left click on the ghost confirms. Preview runs `Grid.check`
  against the last snapshot; blocked turns the ghost brick and pulses the item it overlaps.
  Confirm sends the remote, keeps the ghost until the reply, and on `ok` ends placing;
  on a refusal it stays in placing mode, red. `beginMove(id)` reuses the same flow for an
  existing item (hides the real model locally, sends `Move`).
- **Done when:** check passes; feel check is in tasks 15 and 16.
- **Report:** `docs/plans/reports/phase1-12.md`.

### Task 13: Selection, remove, undo and client entry
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Tap or click a placed item to select it (outline plus tool belt), move or
  remove it, undo and redo from the HUD and keys, and bootstrap the client.
- **Files:** `src/client/selection/SelectionController.luau`,
  `src/client/Main.client.luau`.
- **Interfaces:** `Remotes` (Remove, Undo, Redo, PlacementsChanged, PlotAssigned),
  `PlacementController`, `DollhouseCamera`, `Cutaway`, `Hud`, `Gestures`, `InputActions`.
- **Rules:** raycast from the tap through `Camera:ViewportPointToRay` against the player's
  `Furniture` folder only; select shows a `Highlight` (Blueprint outline, no fill) and
  `Hud.setMode("selected")`; tap on empty floor deselects; Move calls
  `PlacementController.beginMove`; Remove sends `Remove`; Ctrl+Z / Ctrl+Y and the HUD buttons
  send `Undo` / `Redo`; `PlacementsChanged` updates the HUD's undo state and drops a selection
  whose item is gone. Main disables character controls (`PlayerModule:GetControls():Disable()`),
  waits for `PlotAssigned`, then starts the camera, cutaway, HUD and controllers. First
  session teaching: the catalog button pulses until the first pick, confirm pulses on the
  first ghost. No text.
- **Done when:** check passes; feel check is in tasks 15 and 16.
- **Report:** `docs/plans/reports/phase1-13.md`.

### Task 14: Cabinet piece kit in Blender
- **Owner:** asset-builder. **Review:** sonnet-review (render and triangle counts).
- **Goal:** Script-built 1990s raised-panel oak and modern shaker cabinet pieces matching
  `art/out/pieces.json`, exported as FBX with triangle counts.
- **Files:** `art/cabinet/pieces.py`, `art/cabinet/preview.py`, `art/tools/tricount.py`,
  `art/out/cabinet/*.fbx`, `art/out/cabinet/preview.png`.
- **Interfaces:** `art/out/pieces.json` from task 3 (sizes and sockets are binding: a mesh's
  bounding box must match its piece size within 2 mm and its origin must be the base centre).
- **Export frame (added after task 5):** export at stud scale (meters divided by 0.28),
  Y up, one mesh per piece. The assembler pivots a cloned mesh at the bottom centre of its
  bounding box, so each piece's bounding box must be centred on the piece origin in x and z
  (handles too: model them centred on their socket point).
- **Rules:** follow the romodel-furniture skill; lean previews (decision 22): one 512 px
  family preview per round, 1024 px only for the final render; one material slot named by
  the piece's slot; `tricount.py` takes a folder, prints a table, exits non-zero above
  20,000 per mesh and warns above 3,000 per catalog item (sum the item's pieces using
  `pieces.json` and the catalog composition listed in the brief's task 3 section).
- **Done when:** all 12 FBX files exist, every catalog item is under 3,000 triangles, the
  final render shows no overlaps, black faces, wrong grain or floating parts; check passes.
- **Report:** `docs/plans/reports/phase1-14.md`.

### Task 15 (needs-ari): Studio import and PC playtest
- **Owner:** Ari. **Review:** none.
- **Goal:** Import the meshes and confirm phase 1 works in Studio with mouse and keyboard.
- **Steps:** listed in the final hand-off message and in `docs/plans/reports/phase1-15.md`.
- **Done when:** Ari confirms the checklist.

### Task 16 (needs-ari): Phone test and Gate A
- **Owner:** Ari. **Review:** none.
- **Goal:** Play on a real phone and answer the gate.
- **Gate A:** does placing furniture feel good on a phone?
- **Done when:** Ari answers yes, or lists what feels wrong (that becomes the first work of
  phase 2, before anything else).

## Playtest fixes (tasks 17 to 20)

Found in Ari's PC playtest (task 15) and confirmed through the Studio MCP in Play. Branch
`phase/phase1-fixes`. Ari's rule from here on: functional checks are automated (Lune plus MCP
checks in Play); Ari only does taste checks.

### Task 17: Catalog cards show no cabinet
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Cause (verified in Play):** each card's `Pick` TextButton in `src/client/ui/Hud.luau` has
  `Size = UDim2.fromScale(1, 0)` plus a `UIAspectRatioConstraint` inside an
  `AutomaticSize.Y` card, and its AbsoluteSize is 0 x 0. The thumbnail models build fine, so
  the drawer shows only swatch names and dots and nothing can be picked. Task 11 hit the same
  trap (scale inside AutomaticSize collapses).
- **Files:** `src/client/ui/Hud.luau` only.
- **Do:** give `Pick` a real height without scale-inside-AutomaticSize (for example an
  offset height computed from the drawer width on layout change, or a fixed offset height
  per display size, as task 11 did for other controls). Keep the swatch-name label and dots.
  Keep the drawer clear of the top-left chat window: its top edge must sit below
  `GuiService.TopbarInset` plus the chat window's height, or the drawer must be shorter;
  choose and say why in the report. No new text labels (hard rule 3).
- **Done when:** check passes. Add a note in the report of the AbsoluteSize you expect for
  `Pick` at 1920x1080 and 667x375; the controller verifies in Play.
- **Report:** `docs/plans/reports/phase1-17.md`.

### Task 18: Mouse drag camera does nothing
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Cause (verified in Play):** `DollhouseCamera.onInputChanged` drives right-drag orbit and
  middle-drag pan from `InputObject.Delta`, which is 0,0 for MouseMovement while
  `MouseBehavior` is `Default`. Left-drag works because it goes through Gestures, which
  uses positions. WASD and the wheel do work.
- **Files:** `src/client/camera/DollhouseCamera.luau`, `src/shared/camera/CameraMath.luau`,
  `tests/shared/CameraMath.spec.luau`, `src/client/Main.client.luau`,
  `src/client/ui/Hud.luau`, `src/client/ui/Icons.luau` if an icon is dropped.
- **New PC scheme (city-builder style):**
  - Drag deltas come from `input.Position` minus the last position seen (reset on button
    down), never from `Delta`.
  - Right-drag and middle-drag both orbit freely: yaw and pitch (pitch keeps its clamp).
    Left-drag on empty floor keeps panning (Gestures path, unchanged).
  - WASD and the arrow keys pan. Arrow keys pan only while placement is not active
    (placement uses them to nudge). Text box focus still blocks keys.
  - Holding Q or E rotates yaw smoothly (about 90 degrees per second, a constant in the
    module), only while placement is not active (placement uses Q and E). Remove the 90
    degree quarter-turn: the HUD turn buttons, `onQuarterTurn`, the Q/E bindings in Main,
    and `CameraMath.quarterTurn` plus its tests (CutawayMath's quarter-view tests stay; they
    test walls, not this function).
  - Wheel zoom unchanged.
- **Done when:** CameraMath spec covers any new pure helper (for example continuous yaw);
  check passes; the controller verifies in Play with simulated input.
- **Report:** `docs/plans/reports/phase1-18.md`.

### Task 19: Touch twist and tilt
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** two fingers rotate the camera by twisting, and tilt it by moving up or down
  together, instead of the current midpoint-drag orbit.
- **Files:** `src/shared/input/Gestures.luau`, `tests/shared/Gestures.spec.luau`,
  `src/client/camera/DollhouseCamera.luau`.
- **Gestures:** replace the `orbit {dx, dy}` event with `twist {degrees}` (change in the
  angle of the line between the two fingers since the last twist event, wrapped to
  -180..180, with a dead zone in the config) and `tilt {dy}` (midpoint vertical movement in
  pixels since the last tilt event, with the existing orbit dead zone). Both come from
  `tick`, like pinch. One finger pan and pinch zoom are unchanged.
- **Camera:** twist turns yaw by the twist angle (fingers turning clockwise on screen turns
  the view the same way the room appears to turn: say which sign you chose and why);
  tilt changes pitch with the existing degrees-per-pixel.
- **Done when:** Gestures spec covers twist (including wrap past 180), tilt, and that pinch
  still fires alone; check passes.
- **Report:** `docs/plans/reports/phase1-19.md`.

### Task 20 (main): Template parts under the plot
- **Owner:** main (controller, through the Studio MCP).
- **Cause (verified in Play):** the Baseplate template leaves `Workspace.Baseplate` (top at
  y 0) and `Workspace.SpawnLocation` at the origin, where plot slot 0 builds its floor (top
  at y 0). They z-fight and the spawn pad pokes through.
- **Do:** delete both from Ari's place in Edit mode and save. No code change: plots and spawns
  are fully code-driven.

Task 18 addendum (found while verifying task 17): on a fresh Play the camera sat at pitch 15
(outside the 25 to 75 clamp) until the first input, then snapped to the dollhouse pose.
`step()` only calls `applyPose()` when the eased pose changes, so anything that resets the
camera after `start()` (character spawn) wins until the player moves. Fix it so the pose is
reapplied when the camera's CFrame no longer matches it, and verify a fresh Play opens in the
dollhouse pose with no input.
