# Phase 2 plan: Renovation layer

Source: the alpha roadmap (Claude Doc "RoModel alpha roadmap", phase "Renovation layer",
weeks 5 to 6) and the design doc sections "Renovation actions: fix or replace", "Budget and
scoring", "What players see", "Houses, eras, required fixes and surprises", "Controls and
cross-platform" and "UI layout". Excerpts used are copied into
`docs/design/roadmap-phase2.md` by task 0 (see below).

Branch: `phase/phase2` (fetch and merge `main` before task 1). Ledger:
`docs/plans/phase2.ledger.md`. Reports: `docs/plans/reports/phase2-<n>.md`.
Checks after every task: `bash scripts/check.sh`.

Goal: the test zone becomes a dated two-room fixer-upper. Every object and surface has a
condition, and the Keep to Remove ladder fixes, restyles or replaces it at a cost. An
inspector report lists the required fixes, one hidden surprise sits behind a wall, a live
budget bar shows spend and the points it costs, and an 8-minute timer locks the house.
Phase 1's deferred items land too: back-to-wall snapping, Wally with React-lua, long-press
info, room chips, haptics, and Ari's phone taste notes. The phase ends with the phone check
and Gate A, which phase 1 deferred.

Roadmap lines for this phase:

- Keep to Remove action ladder, driven by worn, damaged and broken condition.
- Inspector report with required fixes; one hidden surprise behind a wall.
- Live budget bar and the 8-minute renovate timer.

The roadmap has no gate after this phase (Gate B follows phase 3). The last task asks Gate A,
deferred from phase 1.

## Ari's answers (2026-12-16)

The plan's seven open questions, as answered in chat. Each is folded into the decision named.

1. **React-lua now:** yes. Ari left this dev choice to the planner; React-lua with vendored
   packages, as recommended. (Decision 3.)
2. **Two-room test zone:** yes, kitchen and dining room. (Decision 4.)
3. **Condition is per piece**, so damage and fixes are modular: a cabinet can have a sagging
   door, a loose knob and a cracked top at once, each fixed its own way. (Decisions 8 and 9.)
4. **Spend is the difference between the current house and the starting house**, not the sum
   of actions. Players can try colours freely and pay once. (Decision 11.)
5. **The water stain is a required fix too.** The mold behind it is only a cost, met by
   players who open the wall instead of treating the stain. (Decisions 14 and 15.)
6. **Nudge arrows** are removed on touch only; keyboard and mouse players keep them, and
   keyboard arrows still nudge. (Decision 21.)
7. **The points chip reads as an expectation, not a result**: it is styled as a projection
   at 4 stars and opens into a draft receipt. Ari judges the framing in task 23.
   (Decision 13.)

## Decisions made while planning

Phase 1 decisions 2 to 5, 7 to 16, 18, 19 and 21 to 26 still hold. Decision 17 (no
React-lua) is replaced by decision 3 here. Decision 12's "wall cabinets wait for phase 2" is
moved again, to phase 4 (decision 27).

1. **Roadmap excerpt.** Task 0 (main, before task 1) copies the roadmap lines and the design
   doc sections named above into `docs/design/roadmap-phase2.md`, as phase 1 did. The doc is a
   Claude Doc: read it with the Docs connector, not the artifact reader.
2. **Studio checks.** Functional checks are automated: Lune specs for pure modules, and Studio
   MCP checks in Play when a session has Studio. A task whose done-when lists a "Studio check"
   runs it at the end of the task if the session has the Studio MCP; otherwise the check is
   collected into task 22, which a session on Ari's PC runs. Ari's own playtest (task 23) is
   taste only.
3. **React-lua and Wally.** Wally manages packages. `jsdotlua/react` and
   `jsdotlua/react-roblox` (exact versions pinned by task 2) are installed into `Packages/`,
   which is committed (vendored) so cloud sessions and Lune need no registry. Rojo maps it to
   `ReplicatedStorage.Packages`. Client code requires it by instance path
   (`require(ReplicatedStorage.Packages.React)`). Formatting, lint and analysis skip
   `Packages/`. New phase 2 UI (top bar, tool belt, inspector report, info card, room chips)
   is React. The phase 1 `Hud.luau` stays plain Instances; it only gains the small edits named
   in tasks 4, 15, 16 and 18.
4. **Test zone.** `TestRoom` becomes `TestZone`: two rooms, a kitchen (5.4 x 4.2 m) and a
   dining room (4.2 x 4.2 m), joined by a 0.9 m doorway in a 0.15 m interior wall (full height,
   no header). Coordinates are zone-local meters with (0, 0) at the kitchen's inner minimum
   corner. The interior wall is 0.15 m thick so the dining room's minimum corner (x 5.55) sits
   on the 0.15 m grid. The type `RoomDef` is replaced by `ZoneDef` (zone) and `RoomRect` (one
   room). An item must lie wholly inside one room.
5. **Wall roles.** Every wall segment has an owning room. Exterior walls use phase 1's cut rule
   (cut when its outward normal faces the eye). Interior walls are cut when the eye and the
   camera focus are on opposite sides of the wall's line. An interior wall is one surface: both
   faces share its finish.
6. **Back-to-wall snapping is data.** A placement may carry `wall` (a wall id). Then its back
   sits flush against that wall's inner face, its rotation is the wall's facing rotation (front
   away from the wall), and only the along-wall coordinate comes from the cell. The server
   validates the wall and recomputes the centre; it stores the perpendicular cell as the cell
   nearest the derived centre, so equal positions compare equal. The client snaps when the
   ghost's back edge is within 0.25 m of a wall face of its room and its rotation is within
   45 degrees of the facing rotation. An interior wall has two faces: its segment line (the
   owning room's face) and that line moved by `interiorThickness` along the normal (the other
   room's face, normal reversed). Snapping, centring and checks use the face on the item's
   room side. Wall-mounted items (wall cabinets, shelves) are not in phase 2. Rotating a selected
   wall-snapped item (amended after task 8 review) clears `wall`, turns it about its derived
   centre, and if the turned box fails the local `Grid.check`, steps the cell away from the old
   wall along the face normal's opposite, up to 3 cells, until it passes; only then does it
   shake. A wide cabinet turned against a wall otherwise always leaves the room. On the ghost,
   a rotate or a nudge away from the wall suppresses re-snap until the next drag, tap or click;
   mouse hover never clears it.
7. **Ladder.** Tiers, in belt order: `keep`, `clean`, `repaint`, `refinish`, `reface`,
   `replace`, then `remove` set apart. `keep` reverts the target to its starting state (free;
   shown only when the target has changes). `reface` exists only for items with fronts
   (cabinets). `remove` exists only for items. Surfaces: walls offer keep, clean, repaint,
   refinish, replace; floors offer keep, clean, refinish, replace.
8. **Condition per piece** (Ari's answer 3). Each piece of a starting item, by part index,
   has a condition (`good`, `worn`, `damaged`, `broken`) and a flaw kind that says how it
   looks: `grime`, `scuff` (worn); `water`, `crack`, `rot` (damaged); `sag`, `loose`
   (broken). A starting item lists only its damaged pieces as
   `damage = { { part, cond, flaw } }` (an array, so it crosses remotes safely); unlisted
   pieces are good. A surface is one piece: `cond` and `flaw` (`stain` is a damaged wall
   flaw). Bought items have no damage. Effective condition per piece is derived from the
   start and the `Reno` (decision 9), never stored.
9. **Which tier covers which piece, and what it fixes.** Coverage by piece kind:
   clean covers every piece; repaint covers `frame` and `door`; refinish covers `frame`,
   `door` and `top`; reface replaces every `door` and `handle` with the front style's new
   pieces (which are good); replace swaps the whole item. Surfaces are one piece covered by
   every surface tier. For a covered piece (best result wins when several tiers apply):

   | Applied | good | worn | damaged | broken |
   |---|---|---|---|---|
   | clean | good | good | damaged | broken |
   | repaint | good | good | damaged, painted over | broken |
   | refinish | good | good | good | broken |
   | reface (doors, handles) | good | good | good | good |
   | replace | good | good | good | good |

   Locks (server rejects with `locked`, the belt greys the button and shows the glyph of the
   piece condition that locks it): `clean` when no covered piece is worn; `repaint` when a
   covered piece is broken; `refinish` when a covered piece is broken. So a sagging door
   locks repaint and refinish until the cabinet is refaced, which teaches the ladder. A
   painted-over flaw is visible and does not count as fixed. A broken frame or top can only be
   fixed by replace.
10. **Reno state.** What has been done to a target is `Reno = { cleaned, paint, finish, front,
    replaced }` (all optional). Repaint sets `paint` and keeps `finish`. Refinish sets `finish`
    and clears `paint`. Reface sets `front`. Replace on a surface sets `replaced` (a material
    id) and clears `paint`, `finish` and `cleaned`. Replace on an item is a new placement with
    `replaces = <old id>` and the old item removed, in one history entry. Keep clears `Reno`.
11. **Spend is a diff** (Ari's answer 4). `spent` compares the current house with the starting
    house: for each starting item and surface, each `Reno` field that is set costs its tier
    once; starting items that are gone and not replaced pay demolition; every bought item
    costs its price; each revealed surprise adds its cost. The order and number of actions
    never matter: trying five colours costs one repaint, and undo or keep refunds exactly.
    Each cost is `math.floor(basis * percent / 100 + 0.5)` in whole dollars, then summed.
12. **Prices** (placeholders, one table in `Budget.Tuning`). Item tiers cost a share of the
    prices of the pieces they cover, using the item's current pieces (after any reface):
    clean 5% of all pieces, repaint 10% of frame and door pieces, refinish 25% of frame, door
    and top pieces. Reface costs the full price of the new door and handle pieces. Remove
    costs 5% of the item's price. Surfaces use a basis of area times a rate: walls (length x
    wall height) at $30 per m², floors at $45 per m², with the same shares. Surface replace
    costs the area times the option's rate (drywall $30, tile $60, plank $45, carpet $30).
    Moving an item is free. Bought items cost their catalog price; renovating a bought item
    costs its tiers on its own pieces.
13. **Budget display and the expected-points chip** (Ari's answer 7). Budget is the zone's
    reference cost (Standard tier; tier draws and jitter are phase 3): $9,000 for the test
    zone. The top bar shows spent and budget in dollars, the bar colour and a one-word state
    from `Scoring.barState` (Under, Near, Over; sage, amber, brick). Beside it, a chip shows
    the points the house would lose at results if voters gave 4 stars: the receipt total
    minus design points from `Scoring.buildReceipt(Budget.PREVIEW_STARS, spent, budget,
    unfixedFixIds)`, `PREVIEW_STARS = 4.0`. So it never reads as a final score, the chip is
    styled as a projection: a dashed, muted outline (never the solid style results will use),
    led by an outline star glyph holding "4", then the signed points (for example "4 -62"
    with the star drawn around the 4). Tapping or hovering it opens a draft receipt in the
    same muted style: star line 800, budget line, one line per unfixed fix with its icon,
    total. No words, no multipliers (hard rules 2 and 3). Ari judges this framing in task 23.
14. **Surprise is only a cost** (Ari's answer 5). Surprise data lives only on the server
    (`src/server/zones/TestZoneSurprises.luau`): `mold`, on wall `K_W`, cost $1,500, revealed
    when that wall's `Reno.replaced` is set. The snapshot lists revealed surprises only. The
    stain on `K_W` hints at it. Treating the stain (refinish) fixes the required fix without
    opening the wall; replacing the drywall also fixes it but reveals the mold. Undoing the
    replace un-reveals and refunds.
15. **Required fixes** (four, public, in `TestZone.fixes`): `door` (item `s3` part 2, broken
    sag), `top` (item `s5` part 4, damaged crack), `floor` (surface `floor_dining`, damaged
    rot), `stain` (surface `wall_K_W`, damaged water stain). A fix is done when its piece's
    effective condition is `good`, or (items only) the item was removed or replaced.
16. **Timer.** The server starts an 8-minute renovate timer per player when their plot is
    assigned (phase 3 moves this into round state). It sets Player attribute `RenovateEndsAt`
    (server time, `workspace:GetServerTimeNow()` base). At expiry the player's house locks:
    every mutating remote returns `time_up`, the snapshot carries `locked = true`, and the
    client ends any placement or preview. In Studio only, a Workspace attribute
    `RenovateSeconds` (30 to 900) overrides the length, for MCP checks. Rejoining restarts.
17. **Ids.** Starting items are `s1` to `s5`; bought items keep `p<n>`. Surface ids are
    `wall_<wallId>` and `floor_<roomId>`.
18. **One Renovate remote** for items and surfaces: `Renovate(targetId, tier, option)`. Item
    replace and remove keep their own remotes (`Replace`, `Remove`) because they change
    placements.
19. **Look is pure.** A pure `Look` module turns (item or surface, starting damage, Reno) into
    per-part colours, materials and flaw visuals, piece by piece. The assembler and the room
    builder only apply it. Placeholder flaw visuals are code-only, one per flaw kind: `grime`
    and `scuff` darken the piece toward a grime colour (0.18), `water` and `rot` darken more
    (0.30) with a darker band at the bottom, `crack` is a thin dark strip across the top,
    `sag` tilts a door 4 degrees on its hinge side and drops it 1 cm, `loose` tilts a handle
    20 degrees, `stain` is a dark blotch near the floor of a wall, and painted over is a
    slightly off-shade patch on that piece. Extra plain Parts for flaws stay at most 2 per item
    (the 6 MeshPart cap is unchanged).
20. **Two-finger rotate** (Ari's phone note): twist and a two-finger sideways slide both turn
    yaw; a vertical slide tilts. In the first 15 px of combined movement the gesture picks its
    leading axis (twist angle, pinch distance, sideways slide, vertical slide) and locks it,
    except that pinch and twist may run together, as in map apps.
21. **Phone HUD** (Ari's phone note and answer 6): the on-screen nudge arrows hide while
    `InputActions.preferred()` is Touch and show again, live, for keyboard and mouse; keyboard
    arrows always nudge. The Small layout shrinks to the 44-point minimum.
22. **Floor taps.** With nothing selected, a tap on the floor selects that room's floor. With
    something selected, a tap on empty floor deselects. Walls are selected by tapping a wall or
    a cut wall's stub. Cut walls' full-height parts are excluded from selection rays.
23. **Costs on every button.** Each ladder button shows its exact cost and a $ to $$$$ band
    (under $250, under $1,000, under $3,000, otherwise $$$$). Catalog cards show the item price.
    While a ghost or a preview is up, the budget bar shows where it would land.
24. **Preview.** Choosing a tier shows the result on the real object locally (the real model is
    hidden locally and a preview model shown, as `beginMove` does; surfaces get local property
    changes). A hold-to-compare button flips to the before state. Confirm sends `Renovate`;
    cancel restores. Nothing is sent before confirm.
25. **No fly-to from the report.** The inspector report lists fixes with icons and one-word
    labels and ticks them when done. It does not select or point at the target: looking is the
    skill.
26. **Haptics** on confirm (placement and renovation) and when the bar first crosses into
    Over. Use the `HapticEffect` API, wrapped in `pcall`; no-op where unsupported.
27. **Not in phase 2:** wall cabinets and other wall-mounted items, rugs centring under
    tables, bulk apply ("all matching cabinets", "paint the whole room"), tall-furniture
    see-through, damage highlighting and difficulty, per-tier sounds and motion, the brief,
    walkthrough, voting and receipt screens (phase 3), saving (phase 3), porting `Hud.luau` to
    React (phase 5), analytics (phase 5), new Blender art (phase 4: new pieces this phase are
    greybox boxes through the assembler fallback).

## Shared contracts (fixed by tasks 1 and 5, quoted by later tasks)

```luau
-- src/shared/Types.luau (additions and changes)
export type Condition = "good" | "worn" | "damaged" | "broken"
export type Flaw = "grime" | "scuff" | "water" | "crack" | "rot" | "sag" | "loose" | "stain"
export type PieceDamage = { part: number, cond: Condition, flaw: Flaw }
export type Tier = "keep" | "clean" | "repaint" | "refinish" | "reface" | "replace" | "remove"
export type Reno = {
	cleaned: boolean?,
	paint: string?,     -- Palette.paints id
	finish: string?,    -- Palette item or surface finish id
	front: string?,     -- Palette.fronts id (items with fronts only)
	replaced: string?,  -- surfaces only: Palette.surfaceReplace id
}
export type RoomRect = { id: string, name: string, min: Vec2, size: Vec2 }
export type Wall = { id: string, a: Vec2, b: Vec2, normal: Vec2, room: string, interior: boolean? }
export type ZoneDef = {
	id: string,
	size: Vec2,               -- bounding box of all rooms, zone-local
	rooms: { RoomRect },
	walls: { Wall },
	wallHeight: number,
	wallThickness: number,    -- exterior
	interiorThickness: number,
	stubHeight: number,
}
-- RoomDef is removed by task 5 (kept unchanged beside ZoneDef until then).
export type Placement = {
	id: string, itemId: string, swatch: number, cellX: number, cellZ: number, rot: number,
	wall: string?,            -- back flush to this wall (decision 6)
	start: boolean?,          -- true for the zone's starting items
	damage: { PieceDamage }?, -- starting damage by part index; unlisted parts are good
	reno: Reno?,
	replaces: string?,        -- id of the starting item this one replaced
}
export type Surface = {
	id: string, kind: "wall" | "floor", ref: string,  -- ref: wall id or room id
	cond: Condition, flaw: Flaw?, reno: Reno,
}
export type FixDef = { id: string, target: string, part: number?, icon: string }
	-- icon: "door" | "counter" | "floor" | "stain"; part set for item fixes
export type FixStatus = { id: string, done: boolean }
export type Revealed = { id: string, target: string, cost: number }
export type Reason = ... | "locked" | "time_up"   -- added to the phase 1 list
export type Snapshot = {
	placements: { Placement }, surfaces: { Surface },
	canUndo: boolean, canRedo: boolean,
	spent: number, budget: number,
	fixes: { FixStatus }, revealed: { Revealed }, locked: boolean,
}

-- src/shared/Remotes.luau (changes)
-- RemoteFunction Place(itemId, swatch, cellX, cellZ, rot, wall: string?) -> Result
-- RemoteFunction Move(id, cellX, cellZ, rot, wall: string?) -> Result
-- RemoteFunction Renovate(targetId: string, tier: Tier, option: string?) -> Result   (new)
-- RemoteFunction Replace(oldId: string, itemId, swatch, cellX, cellZ, rot, wall: string?) -> Result (new)
-- Remove, Undo, Redo, PlotAssigned, PlacementsChanged unchanged in shape.

-- Player attributes (server sets): RoomId -> now the zone id, PlotSlot, PlotOrigin (phase 1),
-- RenovateEndsAt: number (server time).
-- Workspace attribute (Studio only, read by the server): RenovateSeconds.
```

Instance conventions (phase 1's, plus):

- `Room` model holds `Floor_<roomId>` Parts (one per room) and `Wall_<id>` models. Wall models
  gain attributes `RoomId` (string) and `Interior` (boolean). Wall `Full` and `Stub`, and floor
  parts, get attribute `SurfaceId` (`wall_<id>` / `floor_<roomId>`) so selection rays can name
  them. The `Room` model stays `PersistentPerPlayer` for its owner (phase 1 decision 25), so
  everything inside it, including surface looks the server applies, never streams out.
- Furniture models keep phase 1's attributes and stay `Atomic`. The server rebuilds an item's
  model whenever its `reno` changes.
- Client rays from an `InputObject.Position` use `Camera:ScreenPointToRay` (not
  `ViewportPointToRay`, which expects inset-free coordinates).

Pure modules (Grid, PlaceMath, Recipe, HouseState, Ladder, Budget, Look, Palette, TestZone,
CameraMath, CutawayMath, Gestures, RenovateTimer, UI view models under `src/shared/ui/`) must
never require `Remotes`, `Assembler`, `World`, `Packages` or anything touching `game` at load,
even indirectly. `TestZoneSurprises` lives in `src/server/zones/` but has no requires at all,
so Lune can load it by relative path.

### Lessons applied from the phase 1 retro

- Require paths were chosen from the Rojo tree: pure modules in `src/shared`, `Packages` by
  instance path, the server-only surprise module free of requires (decision 3, contracts).
- Streaming: the contracts say which instances must stay persistent for whom (the `Room`
  model for its owner) and that the reveal effect is client-only.
- Rays: the contracts name `ScreenPointToRay` for `InputObject` positions.
- Modes: the HUD mode table below lists every transition, not only the modes.
- Validation: every brief fed by a remote says "reject wrong types, NaN and inf; test it".
- UI layout: every UI task has a Studio screenshot check at 667x375 and 1920x1080.
- Implementers sign commits with their own model's Co-Authored-By line.
- Build setup: fetch and merge `main` before task 1.

### HUD modes and transitions

One mode at a time, owned by the client entry (`Main.client.luau`) and mirrored into
`UiStore.mode` and `Hud:setMode`. Every brief that touches selection, placement or preview
must keep these transitions:

| From | Event | To |
|---|---|---|
| idle | catalog pick | placing |
| idle | tap item, wall or stub; tap floor (nothing selected) | selected |
| selected | tap another target | selected (new target) |
| selected | tap empty floor | idle |
| selected, tier armed | tap empty floor or ground | selected (selection and armed tier kept) |
| selected, tier armed | tap a target the tier fits | previewing (that target selected, same tier, first option) |
| selected, tier armed | tap a target the tier does not fit | selected (that target, tier disarmed) |
| selected | tap an unlocked tier | previewing |
| selected | tap a locked tier | selected (shake, working tiers light up) |
| selected | Move, or Replace (items) | placing (move or replace ghost) |
| selected | Remove ok | idle |
| selected | catalog pick | placing (selection cleared) |
| previewing | another option (the belt is hidden: cancel first to pick another tier) | previewing |
| previewing | confirm ok | selected (same target, tier stays armed) |
| previewing | confirm refused | previewing (button shakes) |
| previewing | cancel (X), Esc, Backspace, still right click | selected (preview restored, tier disarmed) |
| previewing | undo, redo | selected (preview restored, tier disarmed) |
| previewing | tap empty floor, ground, or a target the armed tier does not fit | previewing (nothing happens) |
| previewing | tap another target the armed tier fits | previewing (old preview restored, new target selected, same tier; option kept if it applies to the new target kind, else the first) |
| previewing | catalog pick | placing (preview restored, selection cleared, tier disarmed) |
| placing | confirm ok, cancel, Esc, Backspace, still right click | idle (replace ok: selected on the new item) |
| selected, tier armed | tap the armed tier again, tap another tier | selected, tier disarmed / previewing the other tier |
| any | snapshot with `locked = true` | locked (placement and preview cancelled, selection cleared, tier disarmed; camera, info card and report still work) |

## Tasks

Order: contracts and tooling, controls carried over from phase 1, zone geometry, wall snap,
renovation logic, server, UI, then the Studio and phone checks. Tasks 1 to 21 need no Ari.

Every brief whose code takes values from a remote states: **reject wrong types, NaN and inf;
test it.** Every implementer ends commits with its own model's Co-Authored-By line.

### Task 0 (main): Roadmap excerpt
- **Owner:** main. **Review:** none.
- **Do:** write `docs/design/roadmap-phase2.md` from the roadmap phase lines and the design doc
  sections in the header (decision 1). No code.

### Task 1: Contracts
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Add the phase 2 types and remotes exactly as quoted above, keeping every existing
  module compiling.
- **Files:** `src/shared/Types.luau`, `src/shared/Remotes.luau`,
  `src/shared/placement/PlacementState.luau` (snapshot fills the new fields with empty
  defaults: `surfaces = {}`, `spent = 0`, `budget = 0`, `fixes = {}`, `revealed = {}`,
  `locked = false`), `src/client/Main.client.luau` (initial snapshot gets the same defaults),
  `tests/shared/PlacementState.spec.luau` (snapshot defaults).
- **Interfaces:** "Shared contracts" block, verbatim names. Leave the phase 1 `RoomDef`
  untouched and add `ZoneDef` beside it; task 5 removes `RoomDef`.
- **Done when:** check passes; `Remotes.setupServer` creates `Renovate` and `Replace`;
  `PlacementService.start` sets `OnServerInvoke` handlers returning `{ ok = false, reason = "bad_args" }`
  for them until task 13, so a stray client call never hangs.
- **Tests must cover:** snapshot defaults present and of the right type.
- **Report:** `docs/plans/reports/phase2-1.md`.

### Task 2: Wally and React-lua
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Packages installed and vendored, Rojo maps them, checks stay green, and a tiny
  React tree mounts on the client.
- **Files:** `rokit.toml` (add `UpliftGames/wally` and, if needed for types,
  `JohnnyMorganz/wally-package-types`), `wally.toml`, `wally.lock`, `Packages/` (committed),
  `default.project.json` (`ReplicatedStorage.Packages`), `scripts/check.sh` (skip `Packages/`
  in stylua, selene and luau-lsp diagnostics; keep it resolvable for types), `selene.toml` if
  needed, `README.md` (one line: Packages are vendored, run `wally install` only to upgrade),
  `src/client/ui/react/Mount.luau` (mounts a React root into a new ScreenGui
  `ReactHud`: `ResetOnSpawn = false`, `ScreenInsets = CoreUISafeInsets`,
  `ZIndexBehavior = Sibling`), `src/client/Main.client.luau` (mount it, empty tree).
- **Rules:** pin exact versions of `jsdotlua/react` and `jsdotlua/react-roblox` (17.x).
  `luau-lsp analyze` must resolve `React` types in strict client files. If the registry is
  unreachable from the cloud session, report `blocked` with the exact error; the controller
  will run `wally install` on Ari's PC session or fetch the release archives. Do not hand-write
  package code.
- **Done when:** check passes on a clean clone (no network needed after vendoring); Studio
  check: Play shows no require errors and the `ReactHud` ScreenGui exists.
- **Report:** `docs/plans/reports/phase2-2.md`.

### Task 3: Two-finger rotate by twist or slide
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Ari's phone note: two fingers turn the view by twisting or by sliding sideways
  together; sliding up or down tilts; pinch zooms; axis locks early (decision 20).
- **Files:** `src/shared/input/Gestures.luau`, `tests/shared/Gestures.spec.luau`,
  `src/client/camera/DollhouseCamera.luau`.
- **Gestures:** add event `slide {dx}` (midpoint horizontal movement in px since the last slide
  event). From the moment a pair forms, accumulate |twist arc| (angle change in radians times
  half the finger distance, so it is in px), |pinch distance change|, |midpoint dx| and
  |midpoint dy|. Emit nothing until their sum passes `lockDistance` (config, default 15 px).
  Then lock to the largest: `twist` or `pinch` lock allows both twist and pinch; `slide` lock
  emits only slide; `tilt` lock emits only tilt. The lock lasts until the pair breaks. Keep
  the existing dead zones.
- **Camera:** `slide` turns yaw by the same degrees per pixel as mouse orbit, sign chosen so the
  room moves with the fingers (state the sign in the report, as task 19 did for twist).
- **Done when:** check passes.
- **Tests must cover:** nothing emitted before the lock distance; pure twist locks twist and
  allows pinch alongside; pure sideways slide locks slide and never emits twist or tilt; pure
  vertical slide locks tilt; a pinch that starts the gesture allows twist; lock resets when a
  finger lifts and a new pair forms; twist wrap past 180 still works.
- **Report:** `docs/plans/reports/phase2-3.md`.

### Task 4: Phone HUD trim
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Ari's phone notes: smaller HUD on phones and no nudge arrows on touch
  (decision 21).
- **Files:** `src/client/ui/Hud.luau`.
- **Do:** hide the four nudge buttons while `InputActions.preferred()` is Touch and show them
  while it is KeyboardAndMouse, swapping live like the key caps; keyboard arrows keep nudging.
  Layout must close the gap when they hide (no empty slot on the belt). Small variant:
  buttons 44, confirm 60, gap 6, key caps 10; drawer open width at most 30% of the viewport
  width on Small (thumbnail cards shrink with it, keeping task 17's offset-height fix).
  Medium: buttons 50, confirm 72. Large unchanged. Nothing below 44 points.
- **Done when:** check passes; Studio check: screenshots at 667x375 (touch emulation, no
  arrows) and 1920x1080 (mouse, arrows shown) in the device emulator; on 667x375 with the drawer closed the HUD covers less than 25% of the screen area.
- **Report:** `docs/plans/reports/phase2-4.md`.

### Task 5: Zone geometry (pure)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Replace the one-room `RoomDef` with `ZoneDef` in every pure module and define the
  two-room test zone geometry (decisions 4 and 5).
- **Files:** `src/shared/zones/TestZone.luau` (geometry only here; task 10 adds content),
  delete `src/shared/rooms/TestRoom.luau`, `src/shared/Types.luau` (remove `RoomDef`; make
  `Wall.room` required, task 1 left it optional for the phase 1 walls),
  `src/shared/placement/Grid.luau`, `src/shared/placement/PlacementState.luau`,
  `src/shared/camera/CameraMath.luau`, `src/shared/camera/CutawayMath.luau`, and their specs;
  rename `tests/shared/TestRoom.spec.luau` to `TestZone.spec.luau`. Client and server callers
  are switched in task 6; to keep check green, task 5 may point them at `TestZone` with the
  minimum edit (type names and the require path) and nothing else.
- **TestZone geometry:** id `"test2"`; rooms `kitchen` ("Kitchen", min (0, 0), size 5.4 x 4.2)
  and `dining` ("Dining", min (5.55, 0), size 4.2 x 4.2); size 9.75 x 4.2; wallHeight 2.4,
  wallThickness 0.12, interiorThickness 0.15, stubHeight 0.45. Walls (inner-face segments,
  outward normal away from the owning room):

  | id | a | b | normal | room | interior |
  |---|---|---|---|---|---|
  | K_S | (0, 0) | (5.4, 0) | (0, -1) | kitchen | |
  | K_N | (0, 4.2) | (5.4, 4.2) | (0, 1) | kitchen | |
  | K_W | (0, 0) | (0, 4.2) | (-1, 0) | kitchen | |
  | D_S | (5.55, 0) | (9.75, 0) | (0, -1) | dining | |
  | D_N | (5.55, 4.2) | (9.75, 4.2) | (0, 1) | dining | |
  | D_E | (9.75, 0) | (9.75, 4.2) | (1, 0) | dining | |
  | KD_1 | (5.4, 0) | (5.4, 1.65) | (1, 0) | kitchen | true |
  | KD_2 | (5.4, 2.55) | (5.4, 4.2) | (1, 0) | kitchen | true |

  The doorway is the gap z 1.65 to 2.55.
- **Grid:** `Grid.roomAt(zone, p: Vec2): RoomRect?`; `Grid.inBounds(corners, zone)` is true
  only when all corners lie inside one room (1e-4 tolerance). `Grid.check` takes `ZoneDef`.
- **CameraMath:** takes `ZoneDef` (clamps to `zone.size` as before); add
  `CameraMath.fitRoom(s, rect): State` (focus at the room centre, distance that fits the room,
  yaw and pitch kept) for room chips.
- **CutawayMath:** `WallInfo` gains `interior: boolean?`; `cutSet(walls, eyeX, eyeZ, focusX,
  focusZ)`. Exterior rule unchanged; interior walls cut when eye and focus lie on opposite
  sides of the wall's line. Non-finite focus cuts no interior wall.
- **Done when:** check passes.
- **Tests must cover:** an item straddling the two rooms is out of bounds; an item in the
  doorway gap (between x 5.4 and 5.55) is out of bounds; items flush to every room edge are in
  bounds; `roomAt` at both rooms, the gap and outside; zone walls have normals pointing away
  from their room's centre and match room edges; `fitRoom` for each room; interior cut with
  eye west and focus east (cut), both east (not cut), focus NaN (not cut); the four phase 1
  quarter-view cases still hold for exterior walls.
- **Report:** `docs/plans/reports/phase2-5.md`.

### Task 6: Zone in the world
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Build the two-room zone in each plot and switch the client and server to it.
- **Files:** `src/server/plots/RoomBuilder.luau`, `src/server/plots/PlotService.luau`,
  `src/server/placement/PlacementService.luau`, `src/client/Main.client.luau`,
  `src/client/camera/Cutaway.luau`, `src/client/camera/DollhouseCamera.luau`.
- **Rules:** one `Floor_<roomId>` Part per room; walls per the instance conventions, with
  `RoomId`, `Interior` and `SurfaceId` attributes; exterior wall parts extend so that every
  outer corner and the strip behind the interior wall's ends is closed (no light gaps);
  interior wall parts are `interiorThickness` thick and centred on x 5.475. `PlotOrigin` is the
  zone origin. Cutaway passes the camera focus (room-local) and each wall's `Interior` flag
  to `CutawayMath.cutSet`, and re-evaluates when the focus moves more than 0.25 m as well as
  on yaw changes. `DollhouseCamera` exposes `getFocus(): Vec2` and
  `focusRoom(roomId: string)` (eases to `CameraMath.fitRoom`). Streaming: unchanged, the
  `Room` model stays `PersistentPerPlayer` for its owner.
- **Done when:** check passes; Studio check: screenshot from yaw 45 and 225 in each room; the
  interior wall cuts when looking into the dining room from the kitchen side; no gaps at
  corners; place a cabinet in each room; one across the doorway is refused.
- **Report:** `docs/plans/reports/phase2-6.md`.

### Task 7: Back-to-wall snapping (pure)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Validate and compute wall-flush placements (decision 6).
- **Files:** `src/shared/placement/Grid.luau`, `src/shared/placement/PlaceMath.luau`,
  `src/shared/placement/PlacementState.luau`, `tests/shared/Grid.spec.luau`,
  `tests/shared/PlaceMath.spec.luau`, `tests/shared/PlacementState.spec.luau`.
- **API:**
  - `Grid.facingRot(normal: Vec2): number` the rot whose front (local -Z rotated per phase 1
    decision 4) equals `-normal`: normal +Z gives 0, -Z gives 12, +X gives 6, -X gives 18.
    Errors for a non-axis-aligned normal (none exist).
  - `Grid.wallFace(zone, wallId, roomId): (Vec2, Vec2, Vec2)?` the face segment and outward
    normal of that wall as seen from that room (decision 6: an interior wall's other face is
    offset by `interiorThickness` with the normal reversed); nil if the wall does not face
    that room.
  - `Grid.center(p: Placement, footprint: Vec2, zone): Vec2?` the cell centre when `p.wall` is
    nil; otherwise the along-wall coordinate from the cell and the perpendicular coordinate
    `faceLine - normal * footprint.z / 2`, using the face toward the room that holds the cell
    centre. nil if the wall id is unknown or faces no room there.
  - `Grid.check` uses `Grid.center`. With `wall` set it also returns `bad_args` when the wall
    id is not a string or unknown, `p.rot` is not the facing rot of the face used, or the
    item's along-wall span is not within that face's segment (1e-4 tolerance), and
    `out_of_bounds` when the wall faces no room at that spot.
  - `PlaceMath.wallSnap(center: Vec2, rot, footprint, zone): (string?, number)` returns the
    nearest qualifying wall id and its facing rot, or nil and the given rot (thresholds in
    decision 6).
  - `PlacementState.place` and `move` take a trailing `wall: any` (nil or a string; any other
    type is `bad_args`), store it (the `copy` helper and snapshot must carry `wall`), and
    normalize the perpendicular cell as decision 6 says.
- **Rules:** `wall` arrives from a remote: reject wrong types, NaN and inf; test it.
- **Done when:** check passes.
- **Tests must cover:** facing rot for all four normals; KD_1 snapped from the kitchen
  (rot 6, back at x 5.4) and from the dining room (rot 18, back at x 5.55); centre for a 0.6 and a 0.9 cabinet flush to K_N (z = 4.2 - 0.29 = 3.91) and to K_W
  (x = 0.29); two flush cabinets side by side touch and pass; wrong rot, unknown wall, wall
  number instead of string, NaN cell, a span crossing the doorway gap on KD_1/KD_2 all
  rejected; `wallSnap` at 0.24 m (snaps) and 0.26 m (does not), at rot off by 3 steps (snaps)
  and 4 steps (does not), nearest of two walls in a corner; normalized cell makes two
  placements at the same spot equal.
- **Report:** `docs/plans/reports/phase2-7.md`.

### Task 8: Wall snapping in play
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** The ghost snaps back-to-wall and the server accepts it.
- **Files:** `src/shared/placement/World.luau`, `src/server/placement/PlacementService.luau`,
  `src/client/placement/PlacementController.luau`, `src/client/selection/SelectionController.luau`
  (rotate of a selected wall-snapped item clears `wall`).
- **Interfaces:** `Grid.center`, `PlaceMath.wallSnap`, `Remotes.Place/Move` with `wall`.
- **Rules:** `World.placementCFrame(origin, p, footprint, zone): CFrame` replaces
  `itemCFrame` for placements (keep `itemCFrame` only if something else still needs it). The
  server checks `wall` is nil or a string of at most 32 characters before passing it on
  (reject wrong types, NaN and inf; test the state side in task 7). The ghost runs `wallSnap`
  every frame while dragged or moved by tap; a snapped ghost shows its back flush and its
  facing rotation. Keyboard nudge along a wall keeps the snap; a nudge away from the wall, or
  a rotate, unsnaps and suppresses re-snap until the next drag or tap move. `beginMove` of a
  snapped item starts snapped.
- **Done when:** check passes; Studio check: drag a cabinet toward each kitchen wall, it turns
  to face the room and sits flush (no gap in a top-down screenshot); place it; move it along
  the wall with arrow keys; rotate unsnaps.
- **Report:** `docs/plans/reports/phase2-8.md`.

### Task 9: Palette and ladder rules (pure)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** The data for every renovation option and the pure rules of decisions 7 to 10.
- **Files:** `src/shared/reno/Palette.luau`, `src/shared/reno/Ladder.luau`,
  `src/shared/furniture/Recipe.luau` (`Recipe.applyFront(item, frontId): CatalogItem?` and
  `Recipe.hasFronts(item): boolean`; add `Plaster`, `CeramicTiles` and `Carpet` to the
  allowed materials), `tests/shared/Ladder.spec.luau`, `tests/shared/Recipe.spec.luau`.
- **Palette** (deep-frozen, plain hex values, no brand names):
  - `paints`: Neutrals `chalk` #F2F0EA, `greige` #CFC6B8, `warm_white` #F5EBDD, `ink` #4A4A48;
    Warm modern `sage` #9CAF88, `clay` #C27C5A, `navy` #27384F, `mustard` #D4A93C.
  - `itemFinishes` (refinish, items): each sets `wood`, `paint` and `stone` slots:
    `natural_oak` (Wood #C9A06B; stone SmoothPlastic #E8DCC8), `walnut` (Wood #5C4033; stone
    Granite #3A3A3A), `matte_white` (SmoothPlastic #F2F2EE; stone Marble #F4F4F2),
    `graphite` (SmoothPlastic #3B3D40; stone Slate #8A8A86).
  - `wallFinishes` (refinish, walls): `plaster_warm` (Plaster #E9DFCF), `plaster_cool`
    (Plaster #DDE2E3), `linen` (Fabric #E6DCCB).
  - `floorFinishes` (refinish, floors): `light_stain` (Wood #C8A27A), `dark_stain`
    (Wood #5A4030), `clear_coat` (keeps the floor's colour, SmoothPlastic).
  - `surfaceReplace`: walls `drywall` (SmoothPlastic #F2EFE8, rate 30); floors `tile`
    (CeramicTiles #DADAD6, 60), `plank` (WoodPlanks #B48A60, 45), `carpet` (Carpet #8C8C88, 30).
  - `fronts`: `raised_oak` (door_raised_45/60, knob_brass), `shaker_bar` (door_shaker_45/60,
    pull_bar_black), `shaker_knob` (door_shaker_45/60, knob_brass). A front maps each door by
    width (45 or 60) and replaces every handle piece.
- **Ladder API** (per piece, decisions 8 and 9):
  - `Ladder.tiers(kind: "item" | "wall" | "floor", hasFronts: boolean): { Tier }` in belt order
    (decision 7; keep included).
  - `Ladder.covers(tier, pieceKind): boolean` (decision 9 coverage; surfaces pass `"surface"`).
  - `Ladder.pieceEffective(pieceKind, start: Condition, reno: Reno): (Condition, boolean)`
    condition and painted-over flag for one piece.
  - `Ladder.effective(itemId, damage: { PieceDamage }?, reno): { { part, cond, paintedOver,
    flaw } }` every part of the item after `applyFront` (a refaced door or handle is a new
    good piece with no flaw); `Ladder.surfaceEffective(cond, reno)` for surfaces.
  - `Ladder.check(target, tier, option): Reason` where target is an item (itemId, damage,
    reno) or a surface (kind, cond, reno): `"ok"`, `"locked"` (decision 9 locks, or a tier not
    offered for this kind), or `"bad_args"` (option missing, of the wrong type, or not in the
    right Palette list; `keep` and `clean` take no option). Also returns the locking
    condition as a second value for the belt glyph.
  - `Ladder.apply(reno, tier, option): Reno` returns a new table (decision 10). `remove` and
    item `replace` are not handled here (they change placements).
  - `Ladder.options(kind, tier): { string }` option ids for pickers.
- **Rules:** `tier` and `option` arrive from a remote: reject wrong types, NaN and inf; test it.
- **Done when:** check passes.
- **Tests must cover:** every cell of the decision 9 table for a covered piece, and that an
  uncovered piece is unchanged (repaint leaves a cracked top and a loose knob as they were);
  every lock, with its locking condition (a sagging door locks repaint and refinish; a
  loose knob locks neither; clean is locked on an item with no worn piece); after reface the
  sagging door is a new good piece and repaint unlocks; best-result-wins per piece
  (worn + paint + clean is good; damaged + paint is damaged and painted over, then + refinish
  is good and not painted over); refinish clears paint; repaint keeps finish; keep clears all;
  surface replace clears paint, finish and cleaned; tiers per kind (floor has no repaint,
  surfaces have no reface or remove, item without fronts has no reface); option rejected for
  wrong list, non-string, NaN, nil where required, and given for `keep`; `applyFront` on
  `cab_base90_oak` with `shaker_bar` gives two `door_shaker_45` and two `pull_bar_black` and
  validates clean; every Palette material passes `Recipe`'s allowed list.
- **Report:** `docs/plans/reports/phase2-9.md`.

### Task 10: Zone content and budget math (pure)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** The dated starting house, its fixes and budget, the server-only surprise, and the
  pure spend math (decisions 11 to 15).
- **Files:** `src/shared/zones/TestZone.luau` (add content), `src/server/zones/TestZoneSurprises.luau`
  (no requires), `src/shared/reno/Budget.luau`, `tests/shared/Budget.spec.luau`,
  `tests/shared/TestZone.spec.luau`.
- **TestZone content:**
  - `budget = 9000`.
  - `startItems` (all `start = true`, swatch 1 Honey oak, `wall = "K_N"`, rot 0; cellZ is the
    normalized perpendicular cell). Part indices follow the catalog recipe (60 cm: 1 frame,
    2 door, 3 handle, 4 top; 90 cm: 1 frame, 2 and 3 doors, 4 and 5 handles, 6 top):

    | id | item | cellX | damage (part: cond flaw) |
    |---|---|---|---|
    | s1 | cab_base90_oak | 7 | 1 worn grime; 2 worn grime; 3 worn grime |
    | s2 | cab_base60_oak | 12 | 2 worn scuff; 3 broken loose |
    | s3 | cab_base60_oak | 16 | 1 worn grime; 2 broken sag |
    | s4 | cab_base90_oak | 21 | none |
    | s5 | cab_base60_oak | 26 | 2 worn grime; 4 damaged crack |

  - `startSurfaces` (colour, material, cond, flaw): K_S and K_N #D9C9A3 SmoothPlastic worn
    grime; K_W #D9C9A3 SmoothPlastic damaged stain; KD_1 and KD_2 #D9C9A3 worn grime; D_S,
    D_N, D_E #CDBF9A good; `floor_kitchen` SmoothPlastic #C8B79A (vinyl) worn scuff;
    `floor_dining` Carpet #9A8B6E damaged rot.
  - `fixes`: `{ id = "door", target = "s3", part = 2, icon = "door" }`, `{ id = "top",
    target = "s5", part = 4, icon = "counter" }`, `{ id = "floor", target = "floor_dining",
    icon = "floor" }`, `{ id = "stain", target = "wall_K_W", icon = "stain" }`.
- **TestZoneSurprises:** `return { { id = "mold", target = "wall_K_W", cost = 1500 } }`.
- **Budget API:** `Budget.Tuning` (decision 12 shares and rates), `Budget.PREVIEW_STARS = 4.0`,
  `Budget.surfaceBasis(zone, surface): number`, `Budget.itemCost(itemId, reno): number` and
  `Budget.surfaceCost(zone, surface): number` (decision 12, per covered piece),
  `Budget.spent(zone, snapshotLike, surprises): number` (snapshotLike has placements and
  surfaces), `Budget.revealed(snapshotLike, surprises): { Revealed }`,
  `Budget.fixStatus(zone, snapshotLike): { FixStatus }`,
  `Budget.previewPoints(spent, budget, fixes: { FixStatus }): number` (decision 13; returns
  receipt final minus design points), `Budget.draftReceipt(spent, budget, fixes):
  Scoring.Receipt` (the same receipt at `PREVIEW_STARS`, unfixed fix ids in `TestZone.fixes`
  order, for the chip's draft view), `Budget.band(cost): number` (1 to 4, decision 23).
- **Done when:** check passes; every start item passes `Grid.check` against the others.
- **Tests must cover:** worked costs: reface s3 with `shaker_bar` = 460 (420 + 40), with
  `raised_oak` = 375; refinish s5 = 358 (25% of frame 900 + door 350 + top 180); repaint s1 =
  176 (10% of frame 1200 + two doors 560); repaint s3 after reface to shaker = 132; clean s1 =
  104; remove s2 = 73; refinish `floor_dining` = 198; repaint `wall_K_N` = 39; refinish
  `wall_K_W` = 76; replace `wall_K_W` = 302 plus mold 1,500 once revealed. Scenario A: reface
  s3 (shaker_bar), refinish s5, refinish the dining floor, refinish K_W, buy one
  `cab_base60_shaker` (1,880) = 2,972 with all four fixes done and nothing revealed.
  Scenario B: the same but replace K_W instead of refinishing = 4,698, mold revealed, stain
  fix done. Spend is a diff (decision 11): five repaints in different colours cost one
  repaint; repaint then refinish costs the refinish only (refinish clears paint); refinish
  then repaint costs both; any reno reverted by keep gives 0. Replaced start item pays no
  demolition fee; removed one does. `previewPoints(9900, 9000, no fixes undone) = -62`; with
  one fix undone `= -136`. Fix status: `door` done by reface, removal or replace of s3, not by
  clean; `top` done by refinish of s5, not by repaint (tops are not covered) or reface;
  `stain` not done by repaint of K_W (painted over), done by refinish or replace. Bands at
  249, 250, 999, 1000, 2999, 3000. `draftReceipt` lines sum to its final and list unfixed
  fixes in `TestZone.fixes` order.
- **Report:** `docs/plans/reports/phase2-10.md`.

### Task 11: House state
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** One pure per-player state for the whole house: starting items and surfaces,
  renovation, replace, lock, and undo across all of it.
- **Files:** rename `src/shared/placement/PlacementState.luau` to
  `src/shared/house/HouseState.luau` and its spec to `tests/shared/HouseState.spec.luau`;
  update the server require.
- **Interfaces:** `Ladder`, `Budget`, `Grid`, `Recipe`, `TestZone` shape (`ZoneDef` plus
  `startItems`, `startSurfaces`, `fixes`, `budget`).
- **API:** `HouseState.new(zone, content, surprises): State` seeds start items and surfaces.
  Methods: phase 1's `place`, `move`, `remove`, `undo`, `redo`, `get`, `snapshot`, plus
  `renovate(targetId, tier, option): Result`, `replace(oldId, itemId, swatch, cellX, cellZ,
  rot, wall): Result` (old item ignored for overlap; new placement gets `replaces` only when
  the old one is a start item, otherwise it inherits the old one's `replaces`), `lock()`,
  `isLocked(): boolean`. The placement `copy` helper must copy every phase 2 field (`wall`,
  `start`, `damage`, `reno`, `replaces`), deeply for `damage` and `reno`. History entries become a list of changes
  (`{ kind: "item" | "surface", id, before, after }`) applied together; replace is one entry.
  `keep` on an unchanged target and a renovate that changes nothing return ok with no entry.
  When locked, every mutating method and undo/redo return `time_up`. `snapshot()` fills
  `surfaces`, `spent`, `budget`, `fixes`, `revealed` (from the surprises passed in), `locked`.
  Returned tables are copies.
- **Rules:** every method argument may come from a remote: reject wrong types, NaN and inf;
  test it. `renovate` rejects item `replace` and `remove` with `bad_args` (they go through
  `replace` and `remove`; `Ladder.check` passes them). Folded from the task 9 review (extra
  files `src/shared/reno/Ladder.luau`, its spec and `tests/shared/Recipe.spec.luau`): `check`
  and `apply` header comments say item replace and remove are not handled there; reface
  `check` also requires `Recipe.applyFront(item, option) ~= nil`; type `check`'s `target` as
  `Target`; move the applyFront and allowed-material tests from `Ladder.spec` to `Recipe.spec`.
- **Done when:** check passes; all phase 1 PlacementState tests still pass under the new name.
- **Tests must cover:** renovate each tier on an item and a surface; locked tiers return
  `locked`; bad tier, bad option, unknown target, non-string id, NaN and inf in replace cells
  all `bad_args`/`not_found`; replace a start item (spend drops the old item's fee, adds the new
  price, fix `door` done), undo the replace (old item back, spend back); replace a bought item;
  remove then undo a start item keeps id `s3` and its damage list; a surprise appears in
  `revealed` after replacing `wall_K_W` and leaves on undo; `lock()` blocks place, renovate,
  undo; snapshot copies cannot mutate state; history cap 100 still holds with mixed entries.
- **Report:** `docs/plans/reports/phase2-11.md`.

### Task 12: Look and assembler
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Pure appearance for items and surfaces (decision 19), applied by the assembler and
  a small surface painter.
- **Files:** `src/shared/reno/Look.luau`, `tests/shared/Look.spec.luau`,
  `src/shared/furniture/Assembler.luau` (opts gain `damage` and `reno`),
  `src/shared/reno/SurfacePainter.luau` (Roblox edge: applies a surface look to its parts).
- **Note:** fronted items keep the base id after `Recipe.applyFront`, so resolve them with
  `Recipe.resolve(item)`, never the id-cached `Recipe.resolved(id)`.
- **API:** `Look.item(itemId, swatch, damage, reno): { parts: { { piece, color, material,
  flaw: Flaw?, paintedOver: boolean? } } }` (pieces after `applyFront`, effective condition
  from `Ladder.effective`); `Look.surface(surface): { color, material, flaw: Flaw?,
  paintedOver: boolean? }`. Each part's flaw shows only while that piece is still unfixed, with
  the decision 19 visual for its kind.
- **Done when:** check passes; Studio check: build s1 to s5 as they start, then after clean,
  repaint, refinish and reface, side by side, and screenshot each flaw kind.
- **Tests must cover:** each flaw only on its own part and only while that piece is unfixed;
  repaint colour lands on paint and wood slots and not on metal or stone; refinish sets all
  three of its slots; reface swaps doors and handles and clears sag and loose but leaves a
  crack on the top; painted over only on a damaged covered piece; stain cleared by replace and
  refinish, painted over by repaint, unchanged by clean.
- **Report:** `docs/plans/reports/phase2-12.md`.

### Task 13: House service and timer
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Server authority for all renovation: remotes, timer, lock, model and surface sync.
- **Files:** rename `src/server/placement/PlacementService.luau` to
  `src/server/house/HouseService.luau`; `src/shared/house/RenovateTimer.luau` (pure, clock
  injected), `tests/shared/RenovateTimer.spec.luau`, `src/server/Main.server.luau`.
- **Interfaces:** `HouseState`, `Look`, `SurfacePainter`, `Assembler`, `World.placementCFrame`,
  `TestZone`, `TestZoneSurprises`, `Remotes` (Place, Move, Remove, Replace, Renovate, Undo,
  Redo, PlacementsChanged), shared rate limiter.
- **Rules:** type-check every argument before use: strings at most 64 characters, `tier` one of
  the seven names, `option` nil or a string, cells and rot via `Grid.validArgs`, swatch an
  integer; **reject wrong types, NaN and inf; test it** (through `HouseState` specs, and a
  small `ArgCheck` pure helper with its own spec if the checks live in the service). Rate limit
  first. Sync rebuilds a model when its `reno`, `itemId` or `swatch` changes, pivots on moves,
  and repaints surfaces whose `reno` changed through `SurfacePainter`. Timer per decision 16:
  `RenovateTimer.new(duration, now)` with `remaining()`, `expired()`; one server Heartbeat
  check per second, not per frame; on expiry call `state:lock()` and push a snapshot.
  `RenovateSeconds` honoured only when `RunService:IsStudio()`, clamped 30 to 900.
- **Done when:** check passes; Studio check (with `RenovateSeconds = 30`): renovate, replace
  and undo through the command bar or a test client script; after 30 s every remote returns
  `time_up`; Output has no errors.
- **Tests must cover:** timer remaining, expiry exactly at the deadline, clamping of the
  override; argument checks for each remote.
- **Folded from the task 11 review** (extra files `src/shared/house/HouseState.luau` and its
  spec): the history-cap test mixes item renovates, place, move and replace with surface
  entries and checks 100 undos leave a consistent state; type `Change.before/after` as
  `Placement | Surface | nil` (or split variants); copy `zone.walls` like `rooms`; look up
  surfaces by id in the spec (not `surfaces[2]`); say which reason the case at
  HouseState.spec ~line 412 expects.
- **Report:** `docs/plans/reports/phase2-13.md`.

### Task 14: Icons and UI store
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** The icon set phase 2 needs and the client state store React panels read.
- **Files:** `src/client/ui/Icons.luau`, `src/client/ui/UiStore.luau`,
  `src/client/ui/react/useUi.luau`, `src/client/Main.client.luau` (feeds the store from
  snapshots, mode changes and `RenovateEndsAt`; keep the `Mount.mount()` handle instead of
  dropping it, from the task 2 review). React element types: `React.Element` is unavailable
  (no wally-package-types), so use inferred types or `any` for elements.
- **Icons** (same Frame and UIStroke style, one stroke weight, decision 16 of phase 1):
  sponge (clean), roller (repaint), sander (refinish), cabinet door (reface), crate (replace),
  sledgehammer (remove), revert arrow (keep), clipboard (report), clock, condition glyphs for
  worn, damaged, broken, good (check), door, counter, floor, room. Each is a function
  returning a Frame, sized by its parent.
- **UiStore:** `UiState = { snapshot: Snapshot, mode: "idle" | "placing" | "selected" |
  "previewing" | "locked", target: string?, preview: { tier: Tier, option: string?, delta:
  number }?, ghostCost: number?, endsAt: number?, reportOpen: boolean, info: string? }`;
  `get()`, `set(patch)`, `subscribe(fn): () -> ()`. `useUi(selector)` re-renders only when the
  selected value changes (shallow compare).
- **Done when:** check passes; Studio check: a debug-only story renders every icon in a grid
  (screenshot, then remove the story or keep it behind a Studio-only flag).
- **Report:** `docs/plans/reports/phase2-14.md`.

### Task 15: Top bar: budget, points and timer
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Budget bar, expected-points chip and timer, always visible top right, plus prices on catalog
  cards and the red-zone haptic (decisions 13, 23, 26).
- **Files:** `src/client/ui/react/TopBar.luau`, `src/client/ui/Haptics.luau`,
  `src/client/ui/Hud.luau` (price label on each catalog card, formatted `$1,880`),
  `src/shared/ui/Money.luau` (pure `format(n)`), `tests/shared/Money.spec.luau`.
- **Rules:** below the top bar inset, right side. Bar fill = spent / budget, capped at 1.25 of
  the bar width; colour and one-word state from `Scoring.barState`; dollar figures `$4,899 /
  $9,000`. Expected-points chip per decision 13: dashed muted outline, outline star glyph
  holding "4", then the signed points from `Budget.previewPoints` (`+12`, `-62`, `0`). Tap
  (touch) or hover (mouse) opens the draft receipt from `Budget.draftReceipt` in the same
  muted, dashed style: star glyph and design points, budget glyph and points, one row per
  unfixed fix with its fix icon, a rule, the total; tap again or tap away closes it. When
  `preview.delta` or `ghostCost` is set, a lighter segment shows where spend would land and the
  chip and draft show the would-be points. Timer `m:ss` from `endsAt - workspace:GetServerTimeNow()`,
  brick in the last 60 s; at `locked` it shows `0:00`. No other words. Haptic fires once per
  crossing into Over. Touch-first sizes per display size.
- **Done when:** check passes; Studio check: screenshots at 667x375 and 1920x1080 with spend
  under, near and over budget (drive spend with renovations), and with the draft receipt open;
  nothing overlaps Roblox's top bar buttons.
- **Tests must cover:** `Money.format` for 0, 999, 1000, 9000, 12345, negative, and rounding of
  non-integers.
- **Report:** `docs/plans/reports/phase2-15.md`.

### Task 16: Tool belt and option picker
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** The ladder on the belt for the selected target, with costs, locks and a picker.
- **Files:** `src/shared/ui/LadderModel.luau`, `tests/shared/LadderModel.spec.luau`,
  `src/client/ui/react/ToolBelt.luau`, `src/client/ui/react/OptionPicker.luau`,
  `src/client/ui/Hud.luau` (selected mode no longer shows its own belt; new `previewing` mode
  shows confirm, cancel and a hold-to-compare button; signal `onCompare(down: boolean)`).
- **LadderModel:** `LadderModel.build(target, snapshot, zone): { buttons: { { tier, cost:
  number?, band: number?, locked: boolean, lockIcon: Condition?, works: boolean,
  fixes: { number } } }, move:
  boolean, rotate: boolean }`. Cost is the cheapest option's delta for the tier (exact cost
  for tiers without options), from `Budget`; `keep` cost is the refund (negative) and the
  button is absent when the target is unchanged; `fixes` lists the part indices the tier
  would make good; `works` marks tiers that fix every unfixed piece it is meant to (for the
  light-up after a locked tap: on s3, reface lights; on s5, refinish lights). A `clean` lock
  with glyph `good` means nothing to clean: show the good (check) glyph.
- **ToolBelt:** bottom centre, Move and Rotate first (items only), then the ladder left to
  right in a light-to-dark Blueprint ramp, Remove apart in Brick. Each button: icon, cost and
  band chip. Locked: greyed with the condition glyph; tap shakes it and pulses the `works`
  buttons for 1 s. Tapping an unlocked tier with options opens the picker (swatch dots for
  paints, finish chips for finishes, front thumbnails for reface, floor material chips) and
  starts a preview with the first option; tiers without options preview at once. At 667x375
  with the drawer closed the belt must fit; if it cannot at 44-point buttons, it scrolls
  horizontally. Move, Rotate and Remove fire the existing `Hud` signals `onMove`, `onRotate`
  and `onRemove`, so `SelectionController` keeps handling them.
- **Done when:** check passes; Studio check: screenshots of the belt for s3 (broken door:
  repaint and refinish locked; clean stays open because its frame is worn, amended after task 16), s1 (worn), `floor_dining` and `wall_K_W`, at 667x375 and
  1920x1080.
- **Tests must cover:** button order per target kind; locks and lock glyphs match
  `Ladder.check`; costs match task 10's worked numbers; keep absent when unchanged and
  negative when changed; `fixes` and `works` for s2 (reface fixes the loose knob and scuffed
  door), s3, s5 and `wall_K_W`.
- **Report:** `docs/plans/reports/phase2-16.md`.

### Task 17: Surface selection
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Tap a wall, a stub or a floor to select it (decision 22).
- **Files:** `src/client/selection/SelectionController.luau`, `src/client/camera/Cutaway.luau`
  (expose `isCut(wallId): boolean`).
- **Rules:** one ray (`ScreenPointToRay`) against the plot's `Furniture` and `Room`; skip the
  `Full` part of cut walls; hits on parts with `SurfaceId` select that surface; furniture wins
  over a surface behind it. Selected surfaces get the same Blueprint `Highlight`. Floor taps
  follow decision 22. Selection state goes to `UiStore.target`. Keep every transition in the
  HUD mode table.
- **Done when:** check passes; Studio check: select each kitchen wall from yaw 45 (cut walls by
  their stubs), each floor, then an item; tap empty floor with a selection deselects.
- **Report:** `docs/plans/reports/phase2-17.md`.

### Task 18: Renovate controller
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Preview, compare, confirm and cancel for every tier, plus item replace and remove,
  wired through the HUD mode table.
- **Files:** `src/client/renovate/RenovateController.luau`,
  `src/client/placement/PlacementController.luau` (`beginReplace(oldId)`: ghost of the picked
  catalog item at the old item's spot and `wall`, old model hidden locally, old item ignored in
  the local overlap check, confirm sends `Replace`), `src/client/Main.client.luau` (mode owner;
  routes Esc, undo and redo per the table), `src/client/ui/Hud.luau` only if a signal is
  missing.
- **Interfaces:** `Remotes.Renovate`, `Remotes.Replace`, `Remotes.Remove`, `Ladder.apply`,
  `Look`, `Assembler.build({ damage, reno })`, `SurfacePainter`, `UiStore`, `Haptics`.
- **Rules:** preview per decision 24, with `UiStore.preview.delta` from `Budget`. Compare held
  shows the before look; release shows the preview. Confirm keeps the preview until the
  reply; ok ends preview and fires the confirm haptic; a refusal stays in previewing and
  shakes the confirm button (`locked` or `time_up` also refresh from the next snapshot). Replace
  from the belt opens the catalog drawer in a pick-to-replace state; picking starts
  `beginReplace`. A snapshot arriving during preview rebuilds the preview from the new state
  if the target still exists, otherwise ends preview and deselects. A `locked` snapshot ends
  everything (mode `locked`).
- **Folded from the task 16 review** (extra file `src/client/ui/react/ToolBelt.luau`): wire the
  Hud's previewing confirm, cancel and `onCompare(down)`; while previewing, the belt's Move,
  Rotate and Remove do nothing (or end the preview first, per the mode table); wire ToolBelt's
  `onReplace`; when a locked tap pulses `works` buttons, scroll the belt so the first one is in
  view; show an R key cap on the belt's Rotate when PreferredInput is KeyboardAndMouse and bind R
  to rotate the selected item; add a few px of canvas padding so pulse and shake do not clip;
  drop the unused `name` prop.
- **From the task 17 review:** any tap while previewing restores the preview first, then acts as
  in selected mode (another target selects it; empty floor deselects to idle).
- **Done when:** check passes; Studio check: reface s3, refinish s5, refinish the dining floor,
  replace K_W (mold effect and spend jump), replace s2 with a shaker cabinet, undo each; spend
  in the top bar matches `Budget` after every step; time-up during a preview ends it cleanly.
- **Report:** `docs/plans/reports/phase2-18.md`.

### Task 19: Inspector report and surprise reveal
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** The clipboard button and checklist, the mold reveal effect, and first-session
  pulses.
- **Files:** `src/client/ui/react/InspectorReport.luau`, `src/client/renovate/RevealEffect.luau`,
  `src/client/Main.client.luau` (teaching).
- **Rules:** clipboard button in the top bar left of the timer; the panel lists each fix: icon,
  one-word label (Door, Countertop, Floor, Stain), a tick when done (decision 25: no fly-to). Opening
  it never blocks the belt or the commit cluster. Reveal: when a new id appears in
  `snapshot.revealed`, the target wall shows dark green-grey blotch Parts (client-only) for
  1.5 s, then fades to the new drywall. Teaching: the clipboard pulses at session start until
  first opened; after that, the phase 1 catalog pulse.
- **Done when:** check passes; Studio check: screenshot of the open report on both sizes; ticks
  update after each fix; reveal plays once and not again on undo and redo.
- **Report:** `docs/plans/reports/phase2-19.md`.

### Task 20: Long-press and hover info
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Condition info without words beyond one label, by long-press on touch and hover on
  mouse; no information is hover-only.
- **Files:** `src/client/ui/react/InfoCard.luau`, `src/client/selection/SelectionController.luau`
  (handles `hold`), `src/client/Main.client.luau` (hover polling only while
  `InputActions.preferred()` is KeyboardAndMouse, at most 10 rays per second).
- **Rules:** the card sits in a fixed spot above the tool belt, never at the finger. It shows
  a small row per unfixed piece (piece-kind glyph, condition glyph and one word: Worn,
  Damaged, Broken; a painted-over mark if set; the clipboard glyph if that piece is a
  required fix), or a single Good row when nothing is left to fix. A long-press on a
  locked belt button shows the condition glyph that locks it. The card hides on finger up
  (touch) or after the cursor leaves the target for 0.3 s (mouse). Hold also selects the
  target, so the same info is reachable by tapping.
- **Done when:** check passes; Studio check: hover s3 and `wall_K_W`, screenshot the card.
- **Report:** `docs/plans/reports/phase2-20.md`.

### Task 21: Room chips and confirm haptics
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** One tap jumps the camera to each room; light haptic on every confirm.
- **Files:** `src/client/ui/react/RoomChips.luau`, `src/client/Main.client.luau`,
  `src/client/placement/PlacementController.luau` (confirm haptic).
- **Rules:** chips top centre, below the top bar inset, one per `zone.rooms` entry with the
  room glyph and its name; the chip of the room holding the camera focus is Blueprint; tap
  calls `DollhouseCamera.focusRoom`. Hidden during placing and previewing on Small to keep the
  view clear.
- **Done when:** check passes; Studio check: tap each chip, screenshot; cutaway updates for
  the interior wall after each jump.
- **Report:** `docs/plans/reports/phase2-21.md`.

### Task 22 (main, needs-studio): Studio functional pass
- **Owner:** main, in a session with the Studio MCP connected (Ari opens Studio and starts the
  session; Claude runs everything).
- **Goal:** Run every "Studio check" left over from tasks 2 to 21, plus an end-to-end pass:
  fresh Play, renovate every fix, trigger the surprise, go over budget, let a 30 s timer
  expire. Screenshots at 667x375 and 1920x1080 for every new panel.
- **Done when:** every check passes or becomes a fix task (numbered 24 and up, briefed like
  phase 1's tasks 17 to 20); results in `docs/plans/reports/phase2-22.md`.

### Task 23 (needs-ari): Phone check and Gate A
- **Owner:** Ari. **Review:** none.
- **Goal:** One phone session for phases 1 and 2, taste only (functional checks are done).
- **Steps** (written into `docs/plans/reports/phase2-23.md` by the controller at hand-off):
  publish the place as in phase 1's step 19, then in landscape on the phone:
  1. Phase 1 touch controls: one-finger pan, pinch zoom, two-finger twist turns the view,
     two fingers sliding sideways turn it too, sliding up or down tilts. Does each feel
     natural, and does a twist ever turn into a zoom or tilt you did not mean?
  2. Place, rotate and delete cabinets by touch; snap one back against a wall. No nudge
     arrows show on the phone.
  3. HUD size: does it leave enough room to see the house?
  4. Renovate the kitchen: use each ladder tier at least once, open the inspector report,
     long-press an object, jump rooms with the chips, watch the budget bar and timer.
  5. The points chip: does it read as "what I'd lose if voters like it", not as my score?
     Open the draft receipt from it.
- **Gate A:** does placing and rotating furniture feel good on a phone? Answer yes, or list
  what feels wrong; those items become the first tasks of phase 3.
- **Taste question (no gate):** does fixing versus replacing feel like a real choice?

## Fix tasks from the task 22 Studio pass

### Task 24: React HUD fails to mount (nested child tables)
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Cause (verified in Play):** the top bar throws `createTextInstance is unimplemented`, and
  the whole `ReactHud` stays empty. React-lua does not accept a plain keyed table as the value
  of a child key. `TopBar.luau` does this twice: `Content = props.children` in `DashedPanel`
  and `Items = children` in `row`. Rendering either shape alone gives no instances.
- **Files:** `src/client/ui/react/TopBar.luau` (and any other place in
  `src/client/ui/react/` with the same shape).
- **Change:** wrap each such table in `e(React.Fragment, nil, <table>)`. Layout order and
  names of the rendered instances must not change otherwise.
- **Done when:** check passes; no child key in `src/client/ui/react/` is given a plain table
  of elements; Studio recheck by the controller (the HUD mounts, no React errors).
- **Report:** `docs/plans/reports/phase2-24.md`.

### Task 25: Tool belt covers other controls on a phone
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Cause (seen at 667x375, touch emulation):** with an item selected the belt (about y 207 to
  279) overlaps undo and redo (about y 177 to 221). During an item preview the belt's Replace
  and Remove buttons (x 538 to 666) cover cancel and confirm, so a tap on confirm hits Remove
  and the placement cannot be confirmed by touch.
- **Files:** `src/client/ui/react/ToolBelt.luau`, and `Mount.luau`, `useUi.luau` or the legacy
  `Hud` layout only as needed.
- **Change:** the belt must not share screen space with undo, redo, rotate, cancel or confirm
  at 667x375. While an item preview (placing or replacing) is showing its commit controls, the
  belt is hidden. With a selection and no preview, the belt fits to the left of or below the
  history buttons; smaller spacing or a narrower belt is fine, buttons stay at least 44 px.
  Desktop layout at 1920x1080 keeps the belt bottom centre.
- **Done when:** check passes; Studio recheck at 667x375 (no overlap, confirm is tappable).
- **Report:** `docs/plans/reports/phase2-25.md`.

### Task 26: Belt press handlers use the wrong React event signature
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Cause (console in Play):** every press on a belt button throws `UserInputType is not a
  valid member of TextButton` (`ToolBelt.luau` `onLockMove` and `onInputEnded`). React event
  handlers receive `(rbx, input)`; the handlers take `(input)`. So the lock info card never
  opens on a touch long-press.
- **Files:** `src/client/ui/react/ToolBelt.luau`, and any other `React.Event.Input*` handler in
  `src/client/ui/react/` with the same shape.
- **Change:** handlers take `(_rbx, input)`. No behaviour change otherwise.
- **Done when:** check passes; Studio recheck (no errors on tap or hold; holding a locked
  button shows its card).
- **Report:** `docs/plans/reports/phase2-26.md`.

### Task 27: Draft receipt stretches across the whole screen
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Cause (seen at 667x375 and 1920x1080):** the receipt panel is as wide as the screen. At
  667x375 it also runs off the bottom. Likely the `UDim2.new(1, 0, ...)` rows and rule inside
  an `AutomaticSize` parent (unverified).
- **Files:** `src/client/ui/react/TopBar.luau`.
- **Change:** the receipt is a compact card under the points chip, right aligned with the top
  bar: fixed or content width no wider than about 220 px, rows and rule fill that width, and it
  fits inside 667x375. Its rows and figures do not change.
- **Done when:** check passes; Studio recheck at both sizes.
- **Report:** `docs/plans/reports/phase2-27.md`.

### Task 28: Wall flaw mark is drawn on the outside face
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Cause (measured in Play):** `SurfacePainter.addMark` expects `opts.normal` to point from
  the surface into the room. `HouseService.collectSurfaces` passes the wall model's `NormalX`
  and `NormalZ`, which point away from the room (`RevealEffect.luau` treats them that way). On
  `wall_K_W` the `Flaw` part sits at x = -0.434 while the wall is at x = -0.214, thickness 0.43,
  so the stain is invisible from inside.
- **Files:** `src/server/house/HouseService.luau` (negate the normal it passes), plus a spec if
  a pure function is involved.
- **Change:** the stain and painted-over marks sit on the room face. Mold blotches are already
  correct and must stay as they are.
- **Done when:** check passes; Studio recheck (the `Flaw` part is on the room side and visible).
- **Report:** `docs/plans/reports/phase2-28.md`.

### Task 29: Paint flaw marks float when their wall is cut away
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Cause (seen in Play):** after repainting `wall_K_W` the painted-over `Flaw` mark sits at
  y = 4.3 studs, a child of `Full`. `Cutaway` fades `Full` with `LocalTransparencyModifier`,
  which children ignore, so the mark hangs in the air above the 1.6 stud stub.
- **Files:** `src/client/camera/Cutaway.luau`; `RevealEffect.luau` shows how the mold blotches
  already follow the wall. `RenovateController.luau` only if its preview hiding (`flawHidden`)
  writes the same property and needs to be respected.
- **Change:** every `Flaw` child of a wall's `Full` follows that wall's cutaway alpha, including
  marks created or recreated later by a repaint or undo. A mark hidden by a preview stays hidden.
- **Done when:** check passes; Studio recheck (no mark visible above a cut wall, mark visible
  when the wall is up).
- **Report:** `docs/plans/reports/phase2-29.md`.

## Fix tasks from Ari's phone check (task 23 feedback, 2026-12-17)

Source: `docs/plans/reports/phase2-23.md` (Ari's notes) and the branding page
https://claude.ai/artifact/7TM7y1eH31McowhfwJRr8Z (Workshop light, Keystone dark). Branch
`claude/project-thread-26fcdk`, cut from `claude/nice-gates-szlgef` at 6d1567d. Left for later
(do not build): furniture categories, countertop colour, auto-joining counters.

### Decisions for tasks 30 to 38

F1. **Drag targets a room, never a wall.** A drag or tap point picks the room under it (or the
    nearest room rect when it lands in a wall, the gap or outside). The ghost centre is clamped
    so its rotated footprint stays inside that room, then snapped to the grid inward. A ghost
    therefore slides along a wall instead of entering it. The server check is unchanged.
F2. **Snap auto-rotates (amends decision 6).** When the drag point is within
    `footprint.z / 2 + 0.35 m` of a face of that room (perpendicular distance, measured to the
    inner face), the ghost snaps flush to the nearest such face and turns to its facing rot,
    whatever the current rot. Along the wall the centre follows the point, clamped so the width
    fits inside the face segment (a face shorter than the item cannot snap). A snapped ghost
    shows even when it overlaps another item (red, the other item pulses), so the player can
    slide it along to a gap. Rotate and nudge-away still suppress snap until the next drag or tap.
F3. **Theme.** One `Theme` module with two token sets of identical names: `light` (Workshop) and
    `dark` (Keystone). Same layout, sizes, corner radii, icons and fonts in both; only colours
    swap. Accent `#E8833A` in both. Default dark. Fonts: Montserrat Bold for timer, money,
    points and tool names; Builder Sans Medium for rows, prices and small labels. World colours
    (ghost blueprint, blocked brick, room outline) are not themed and live in `Theme.world`.
F4. **Theme setting.** Saved per player on the server (DataStore, pcall, default dark), mirrored
    to the player attribute `Theme` (`"dark"` or `"light"`). The HUD waits up to 3 s for the
    attribute `SettingsLoaded` before it mounts, so it never flashes the wrong theme. A gear
    button opens a small sheet with a sun and a moon button; no text.
F5. **HUD layout (landscape, both sizes).** Everything hugs the safe-area edges (8 px margin on
    Small, 12 px on Big). Top left: undo, redo, then gear. Top centre: timer pill with a fixed
    width digit slot (no reflow on tick). Top right: budget panel, and under it the to-do panel.
    Bottom left: the belt (catalog button first). Bottom right: the action cluster (round rotate
    button with a turning-arrow icon unlike any nudge arrow, X, and Confirm, the only large
    button, pulsing while a placement is pending). No on-screen nudge arrows on any device
    (arrow keys still nudge). Small viewport sizes shrink to about 80 percent of today's.
F6. **Points.** Nobody sees the 800 base or the design line. One to-do panel replaces the points
    chip, the draft receipt and the inspector report panel: header is a star and the total
    still to earn (`+180`); each row is a fix left with its icon and value (`+60`). A finished
    fix ticks, fades out and the header counts down. Budget points (over or under) show as a
    small tag on the budget bar (`-40` in the over colour, `+20` in the points colour), only
    when non-zero. The state word (Under, Near, Over) goes; the bar colour speaks.
    Row values come from `Budget.draftReceipt` lines (`UnfixedFix` lines as positive values to
    earn); no multipliers reach the UI (hard rule 2).
F7. **Belt.** No `$` band chips; prices stay. Pressing a belt button shows its name in a tag
    above it for about 1 s (Montserrat Bold, tag colours from the theme). Tool names: Move,
    Rotate, Keep, Clean, Repaint, Refinish, Reface, Replace, Remove, Catalog.
F8. **Sticky tools (amends the mode table).** A tier picked on the belt stays armed. In
    previewing: tapping empty floor or a wall that the tool does not fit does nothing (the
    preview stays); tapping another target the armed tier fits moves the preview to that target
    (the old one is restored, nothing is spent); confirm ok returns to selected on the same
    target with the tier still armed and highlighted, so a tap on the next target previews it
    straight away. Disarm only by X (cancel), Esc, tapping the armed tier again, picking another
    tier or the catalog, undo or redo. While armed, targets the tier fits get the accent outline.
F9. **Rooms in scope.** Room chips go. Each room in scope gets a thin accent outline on its
    floor and its name in Montserrat Bold painted on the floor near the room centre (a
    SurfaceGui on a thin non-colliding, non-query part). Out-of-scope rooms (none yet) would be
    grey. Panning across the doorway still works as before.
F10. **Reface.** Reface keeps fixing a broken door (design unchanged: a reface replaces every
    door and handle with new good pieces, so `door` on s3 counts as fixed). The reface chips
    draw each front in the item's current door colour and handle metal, so what you pick is
    what you get. New doors are clean, so they look brighter than grimy neighbours until those
    are cleaned; the report to Ari says so.

### Task 30: Drag clamps to rooms and snaps with auto-rotate
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Fix bugs 1 to 3 of task 23 with decisions F1 and F2.
- **Files:** `src/shared/placement/PlaceMath.luau`, `src/client/placement/PlacementController.luau`,
  `tests/shared/PlaceMath.spec.luau`.
- **API:** `PlaceMath.dragTarget(zone, p: Vec2, footprint: Vec2, rot: number, allowSnap: boolean):
  (cellX: number, cellZ: number, rot: number, wall: string?)`. Pure. `moveToPoint` uses it for
  drag, tap and hover (hover passes `allowSnap = not snapSuppressed`, drag and tap clear
  suppression first). `snapAt` and `PlaceMath.wallSnap` may be removed if nothing else uses
  them (check `SelectionController`, tests).
- **Rules:** keep `rotateOffWall`, nudge and keyboard behaviour. A wall result must pass
  `Grid.check` apart from overlap (so never `bad_args` or `out_of_bounds`).
- **Tests must cover:** point in the kitchen middle stays free and in bounds; point 0.1 m from
  K_W with rot 0 snaps to K_W with rot 18; point inside the K_N wall (z 4.3) snaps to K_N rot 0;
  point in the KD wall gap (x 5.47, z 1.0) picks a room and never returns out of bounds; a 0.9
  item near the K_W/K_S corner snaps to the nearer face and its span stays inside the face;
  KD_1 face from the kitchen (rot 6) and from the dining room (rot 18); a point beyond the
  reach stays free; free result clamped inside the room for rot 0, 6 and 3 (45 degrees);
  `allowSnap = false` never snaps; every result passes `Grid.check` with no other items.
- **Done when:** `bash scripts/check.sh` passes. Studio check: drag a cabinet to each wall
  by touch and mouse; it turns to face out and sits flush; it never enters a wall.
- **Report:** `docs/plans/reports/phase2-30.md`.

### Task 31: Theme tokens, light and dark
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Decision F3. Replace `src/client/ui/Theme.luau` with the token module and move every
  UI colour and font use in `src/client` onto it.
- **Files:** `src/client/ui/Theme.luau`, new `src/shared/ui/ThemeTokens.luau` (pure token data
  for both modes, Lune-tested), new `src/client/ui/react/useTheme.luau`, plus every file in
  `src/client` that reads a colour or font (grep `Theme.`, `Color3.from`, `Enum.Font`).
- **Tokens (light / dark):** panel `#F5EFE3` / `#1E2832` with panel transparency 0 / 0.14; ink
  `#22303F` / `#F2E8D8`; mutedInk ink at 60 percent (expose `mutedTransparency = 0.4`); stroke
  `#D9CFBD` / `#F2E8D8` at 0.86 transparency; secondaryIcon `#2F5A8C` / `#F2E8D8`; accent
  `#E8833A` both; accentInk `#FFFFFF` / `#1E2832`; points `#2F5A8C` / `#F0A467`; under
  `#8FAE7E` / `#7FC4A4`; over `#D0473E` / `#E5534B`; track `#E4DBCB` / `#F2E8D8` at 0.84
  transparency; tagBg `#2F5A8C` / `#F2E8D8`; tagInk `#FFFFFF` / `#1E2832`. Fonts:
  `Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)` and Builder Sans
  Medium (`rbxasset://fonts/families/BuilderSans.json`, `Enum.FontWeight.Medium`), used through
  `FontFace`. Keep `cornerRadius`, `iconStroke`, `minTouch`.
- **API:** `Theme.mode(): "dark" | "light"`, `Theme.set(mode)`, `Theme.tokens()` (current set),
  `Theme.changed(fn): () -> ()` (disconnect), `Theme.world = { blueprint, brick, outline }`.
  React: `useTheme()` returns the current tokens and re-renders on change. The plain-Instance
  `Hud` repaints its panels and buttons on `Theme.changed`.
- **Done when:** check passes; no `Color3.from*` left in `src/client/ui` outside Theme and
  world-colour uses; `tests/shared/ThemeTokens.spec.luau` checks both sets have the same keys
  and the accent is identical.
- **Report:** `docs/plans/reports/phase2-31.md`.

### Task 32: Theme setting saved per player
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Decision F4.
- **Files:** new `src/server/settings/SettingsService.luau`, `src/server/Main.server.luau`,
  `src/shared/Remotes.luau` (new RemoteEvent `SetTheme`), `src/client/Main.client.luau`, new
  `src/client/ui/react/SettingsSheet.luau`, `src/client/ui/Icons.luau` (gear, sun, moon).
- **Rules:** `SetTheme` takes one value: reject anything but the strings `"dark"` and
  `"light"` (test with numbers, NaN, tables); rate-limit with `RateLimit` (at most 4 per 10 s).
  DataStore `PlayerSettings_v1`, key `"u" .. userId`, value `{ theme = "dark" }`. Every
  DataStore call in pcall; a failed load keeps the default; save on change (debounced 5 s)
  and on leave; DataStore unavailable in Studio must not error. Set attribute `Theme` before
  `SettingsLoaded = true`. Pure validation goes in `src/shared/ui/SettingsArgs.luau` with a Lune
  spec.
- **Done when:** check passes; Studio check: toggle to light, rejoin, still light.
- **Report:** `docs/plans/reports/phase2-32.md`.

### Task 33: HUD hugs the edges
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Decision F5, and bug 4 (timer jitter).
- **Files:** `src/client/ui/Hud.luau`, `src/client/ui/react/TopBar.luau`,
  `src/client/ui/react/Metrics.luau`, `src/client/ui/Icons.luau` (rotate icon),
  `src/shared/ui/BeltLayout.luau` and its spec if belt maths move.
- **Rules:** keep every mode transition in the HUD modes table; keep keyboard nudge; the
  timer digit slot is a fixed width measured once for `"0:00"` at the current text size.
- **Done when:** check passes; Studio check at 667x375 and 1920x1080: nothing floats mid-screen,
  the timer tick moves nothing else, no nudge arrows anywhere.
- **Report:** `docs/plans/reports/phase2-33.md`.

### Task 34: One to-do panel for points
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Decision F6.
- **Files:** new `src/shared/ui/TodoModel.luau` (pure: rows and header from
  `Budget.fixStatus`/`Budget.draftReceipt`, plus the budget tag value) with
  `tests/shared/TodoModel.spec.luau`; new `src/client/ui/react/TodoPanel.luau`;
  `src/client/ui/react/TopBar.luau` (remove the points chip, draft receipt and state word, add
  the budget tag); `src/client/ui/react/InspectorReport.luau` (retire the clipboard and panel;
  keep any reveal hooks the surprise effect needs).
- **Tests must cover:** no Design line and no base anywhere; header equals the sum of rows;
  all fixes done gives an empty list and header `+0` (the panel then hides); budget tag nil
  under grace, negative over, positive under (values from `Scoring`).
- **Done when:** check passes.
- **Report:** `docs/plans/reports/phase2-34.md`.

### Task 35: Belt names and sticky tools
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Decisions F7 and F8.
- **Files:** `src/client/ui/react/ToolBelt.luau`, `src/shared/ui/LadderModel.luau` (drop
  `band`), its spec, `src/client/Main.client.luau`, `src/client/selection/SelectionController.luau`,
  `src/client/renovate/RenovateController.luau`, `src/client/ui/UiStore.luau` (`armed: Tier?`).
- **Folded from the task 31 review:** drop the belt's light-to-dark ladder ramp. Every belt
  button is `panel` with a `secondaryIcon` glyph; the armed tier is `accent` with `accentInk`;
  Remove keeps its glyph in `over`.
- **Rules:** update the HUD modes table rows for previewing in the plan text of your report;
  a drag still pans the camera; only a still tap applies.
- **Done when:** check passes; Studio check: arm Clean, tap s1 then s2 then the floor; preview
  follows, floor does nothing; X disarms.
- **Report:** `docs/plans/reports/phase2-35.md`.

### Task 36: Rooms in scope on the floor
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Decision F9.
- **Files:** `src/client/ui/react/RoomChips.luau` (delete) and its mount, `src/shared/ui/RoomChips.luau`
  and spec (delete or keep only what the camera still uses), new
  `src/client/camera/RoomMarks.luau`.
- **Rules:** marks are client-side, Anchored, CanCollide, CanTouch and CanQuery off, CastShadow
  off; they must follow the cutaway (never hide behind a cut wall) and never block a tap.
- **Done when:** check passes; Studio check: both rooms outlined and named.
- **Report:** `docs/plans/reports/phase2-36.md`.

### Task 37: Reface chips show the real colour
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Decision F10.
- **Files:** `src/client/ui/react/OptionPicker.luau`, `src/shared/reno/Look.luau` if a helper
  for "current door and handle colour of an item" is needed (Lune-test it in `Look.spec`).
- **Folded from the task 35 review:** the Hud's catalog button shows the Catalog name tag on
  press (same look as the belt tag, `LadderModel.toolName("catalog")`); `RenovateController.setSnapshot`
  ends the preview and deselects when the previewed target no longer exists (its comment says so;
  the code does not).
- **Done when:** check passes; Studio check: reface chips on s3 show honey oak doors.
- **Report:** `docs/plans/reports/phase2-37.md`.

### Task 38 (needs-studio): Studio check of tasks 30 to 37
- **Owner:** main, run through a Remote Control session on Ari's PC in the RoModel folder.
- **Goal:** run every Studio check listed above at 667x375 (touch) and 1920x1080 (mouse), in
  both themes; screenshots in `docs/plans/reports/phase2-38/`.
- **Report:** `docs/plans/reports/phase2-38.md`.

## Fix tasks from the task 38 Studio check (2026-12-17)

Results: `docs/plans/reports/phase2-38.md`.

### Task 39: Rotate steps off the wall; corners keep the current wall
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Check 5 and the corner note in check 1.
- **Files:** `src/client/placement/PlacementController.luau`, `src/shared/placement/PlaceMath.luau`,
  `tests/shared/PlaceMath.spec.luau`.
- **Rules:** (a) `rotateBy` on a wall-snapped ghost uses `PlaceMath.rotateOffWall` semantics: turn
  about the flush centre, then step away from the wall (opposite the face normal) until the box
  passes `Grid.check` ignoring overlaps, up to 3 cells; the result is unsnapped and suppresses
  snap until the next drag (as today). A rotated ghost must never face into a wall and pass. The
  fine rotate (15 degree steps) follows the same rule. (b) `dragTarget` takes an optional
  `currentWall: string?`: when that wall is still a candidate it wins unless another face is
  closer by more than 0.1 m (hysteresis), so a cabinet dragged into a corner does not flip onto
  the side wall. PlacementController passes its current `wall`.
- **Tests must cover:** rotate a K_N-flush cabinet by 6 and by 12: result unsnapped, inside the
  room, back not into K_N; corner point (0.2, 3.95) with currentWall K_N stays K_N, with nil picks
  the nearer face; hysteresis lets go when the other face is 0.15 m closer.
- **Report:** `docs/plans/reports/phase2-39.md`.

### Task 40: PC belt clears the catalog button; budget readable in dark
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Checks 12 and 6.
- **Files:** `src/client/ui/react/ToolBelt.luau`, `src/shared/ui/BeltLayout.luau` and spec,
  `src/client/ui/react/Metrics.luau`, `src/client/ui/react/TopBar.luau`, `src/shared/ui/HudLayout.luau`.
- **Rules:** the belt starts right of the catalog button plus the gap on every size (one shared
  number from HudLayout used by both Hud and ToolBelt, with a spec case for 1920x1080 and
  667x375). The budget block sits on a `panel` background (panelTransparency, stroke, corner),
  as the to-do panel does, so its figures read on any sky.
- **Report:** `docs/plans/reports/phase2-40.md`.

### Task 41: Disarm works after confirm; catalog disarms; PC cancel keys
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Checks 18 and 19.
- **Files:** `src/client/ui/react/ToolBelt.luau`, `src/client/Main.client.luau`, `src/client/ui/Hud.luau`,
  `src/client/placement/PlacementController.luau`, `src/client/renovate/RenovateController.luau`.
- **Rules:** a tap on the armed tier's button always disarms, even when that tier is locked for
  the selected target (the lock shake and lock card only show when the tier is not armed).
  Opening the catalog drawer disarms (not only picking). Roblox keeps Escape for its own menu, so
  cancel and disarm on PC also bind Backspace and a right click that is not a drag (keep Escape
  bound where it works); the X key cap shows Backspace. Keep the HUD modes table true.
- **Report:** `docs/plans/reports/phase2-41.md`.

### Task 42: Readable room names
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Check 21.
- **Files:** `src/client/camera/RoomMarks.luau`, `src/client/ui/Theme.luau` (world colours).
- **Rules:** draw the name on the room's own floor part (`Floor_<roomId>` in the Room model, a
  SurfaceGui with `Adornee` the floor part, Face Top, the label positioned at the room centre in
  the face's scale coordinates, accounting for the floor running under the walls), so there is no
  second surface to z-fight. `SizingMode` PixelsPerStud about 40, `LightInfluence` 0. Dark slate
  text (`#1E2832` at 0.35 transparency) with no stroke, size about one third of the room width.
  Check the face orientation so the text reads from the default camera (no mirror); write the
  reasoning in the report.
- **Report:** `docs/plans/reports/phase2-42.md`.

### Task 43 (needs-studio): Studio recheck of tasks 39 to 42 (and 44 if built)
- **Owner:** main, Remote Control on Ari's PC, Sonnet.
- **Report:** append "Recheck" to `docs/plans/reports/phase2-38.md`.

### Task 44: Flat cost per unfixed fix (pending Ari's pick, recommended option)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** check 14 of task 38: to-do rows must show exactly what fixing them gives. Today each
  unfixed fix multiplies by 0.9 in list order, so values depend on position and shift after a fix.
- **Decision F11 (amends the scoring rule "each one costs 10%"):** each unfixed required fix costs
  a flat 10 percent of the points after the budget multiplier: final = round(base * M * (1 - 0.1 *
  k)), floored at 0. Every UnfixedFix line has the same value, round(base * M * 0.1), with the
  last line absorbing rounding so lines still sum to final. **Amended by task 44:** every line is
  exactly -round(base * M * 0.1) (clamped at 0), so rows never change when another fix is done;
  final may differ from the exact formula by under k/2 points. Tuning gets `FixCost = 0.10` in place
  of `FixFactor`. Players still see points only (hard rule 2).
- **Files:** `src/shared/Scoring.luau`, `tests/Scoring.spec.luau`, `src/shared/reno/Budget.luau` and
  `tests/shared/Budget.spec.luau` if they read `FixFactor`, `src/shared/ui/TodoModel.luau` and spec.
- **Tests must cover:** k = 0..4 finals; lines sum to final; each row equal (rounding only on the
  last); fixing one fix changes the header by exactly that row and leaves the other rows unchanged
  (TodoModel spec); budget over and under combined with fixes; k large enough to floor at 0 is
  not reachable with 4 fixes but the floor is tested with a synthetic list of 12.
- **Report:** `docs/plans/reports/phase2-44.md`.

## Fix tasks from the task 43 recheck

### Task 45: Hover after rotate never faces a wall; room names follow the camera
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** the two task 43 failures in `docs/plans/reports/phase2-38.md` ("Recheck (task 43)").
- **(a) Placement:** with snap suppressed (after a rotate), a hover or drag result whose front
  edge is parallel to, facing and within 0.1 m of a face of its room must not stand: `dragTarget`
  then returns the snapped result for that point as if `allowSnap` were true (the item turns to
  face out). Reuse the front-facing test from `rotateFree` (one shared local helper). Spec: K_N
  cabinet rotated to rot 12 (front toward +Z), hover point 0.2 m from K_N with snap suppressed
  gives K_N rot 0; the same point with the front away from the wall stays free.
- **(b) Room names:** observed at default yaw 45 with Rotation 135: text reads bottom to top
  (its up points to screen left), and it is static, so it is upside down after an orbit. Set
  `FloorLabel.rotationForYaw(yaw) = (270 - yaw) % 360` and update every label's Rotation when the
  camera yaw changes (RenderStepped compare, write only on change of at least 1 degree), using
  the same yaw convention the label code already uses. Spec the formula at yaw 45 (225) and 135.
- **Files:** `src/shared/placement/PlaceMath.luau`, `tests/shared/PlaceMath.spec.luau`,
  `src/shared/camera/FloorLabel.luau` and spec, `src/client/camera/RoomMarks.luau`.
- **Report:** `docs/plans/reports/phase2-45.md`.

### Task 46: Room names stay in view
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** task 45 recheck: the doorway wall hides "Dining" (fully at phone size from the
  starting view) and "Kitchen" is very small on a phone.
- **Rules:** the label sits on the camera-near half of its room: its position is the room centre
  moved toward the camera by 25 percent of the room's extent along the camera's floor direction,
  clamped so the text stays inside the room, updated with the same yaw watch that rotates it
  (pure maths in `FloorLabel` with a spec). Text width about half the room width (was a third),
  TextScaled, with a minimum so it never drops below about 18 px on a 667x375 screen at the
  default zoom (estimate from the camera distance; state the estimate in the report).
- **Files:** `src/shared/camera/FloorLabel.luau` and spec, `src/client/camera/RoomMarks.luau`.
- **Report:** `docs/plans/reports/phase2-46.md`.

### Task 47: Interior walls always cut away
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** task 46 recheck: the full-height kitchen-dining wall hides the dining room (and its
  name) from the starting view. Decision F12: in the renovate view interior walls always show as
  stubs, like the cutaway in build games; exterior walls keep the facing rule.
- **Files:** `src/shared/camera/CutawayMath.luau` and its spec (interior walls always cut; drop the
  eye/focus rule and the focus parameter if nothing else needs it), callers in
  `src/client/camera/Cutaway.luau`.
- **Rules:** wall flaw marks and selection already follow the cutaway (tasks 28, 29); keep that.
- **Report:** `docs/plans/reports/phase2-47.md`.

## Fix round from Ari's phone check 2 (2026-12-17)

Branch `claude/phone-wall-edges-1797474978`, cut from main at 2149420.

- **F13 (replaces F12):** interior walls are cut by the focused room. The focused room holds the
  camera focus; it switches only once the focus is 0.75 m inside the next room, and the previous
  room is kept through the doorway gap. An interior wall is oriented away from the focused room's
  centre and then takes the same eye test as an exterior wall, so it stands when it is behind the
  focused room and drops to a stub when it is in front. With no focused room every interior wall is
  cut, as before. Ari chose this on 2026-12-17.
- **F14:** the gear becomes a More button (three dots). Its sheet holds the theme toggle now and
  will hold purchases, leaderboard and other menus later.

### Task 49: HUD hugs the real screen edges
Both HUD ScreenGuis drop CoreUISafeInsets (it reserved the symmetric notch inset and the whole top
bar strip). New pure SafeEdges (with spec) and client Edges/useEdges: corner groups sit 16 pt from a
notched phone's edges, groups reaching the island's middle band keep most of the side inset, the
top-left row sits in the Roblox top bar row beside its buttons. Report: reports/phase2-49.md.

### Task 50: interior walls cut by the focused room (F13)
CutawayMath.focusedRoom, focusOf, borders and a focus argument to cutSet, with specs. Cutaway
passes the camera focus; Main passes the zone. Studio checks: reports/phase2-50.md.

### Task 51: More button (F14)
Icons.more (three dots) replaces the gear on the settings button.
