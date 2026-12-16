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

## Open questions for Ari

Each one changes what gets built. The plan follows the recommended answer; if Ari picks
differently, the numbered decision is amended before the build starts.

1. **React-lua now?** Recommended: yes. Wally plus React-lua in task 2, packages vendored
   into the repo so cloud sessions need no registry access. All new phase 2 panels are React.
   The phase 1 HUD stays plain Instances and is ported in phase 5. (Decision 3.)
2. **Two-room test zone?** Recommended: yes, a kitchen and a dining room joined by a doorway.
   Room chips, interior-wall cutaway and per-room floors need more than one room, and phase 3
   zones have 2 to 3 rooms anyway. (Decision 4.)
3. **Condition per object, not per piece?** Recommended: per object, plus a `flawPart` index
   that says which piece shows the damage. Per-piece condition is in the design doc but adds
   state and UI for little gameplay in the alpha. (Decision 8.)
4. **Spend derived from the house, not a running tally?** Recommended: yes. Spend is
   recomputed from the current house against the starting house, so undo refunds exactly and
   repainting twice costs one repaint. (Decision 11.)
5. **The surprise.** Recommended: mold behind the kitchen's west wall, hinted by a water stain
   on that wall. Replacing the drywall reveals it and adds a fixed $1,500 to spend. It is not a
   required fix, so a player who leaves that wall alone never pays. (Decision 14.)
6. **Nudge arrows.** Recommended: remove the on-screen nudge arrows on every input type;
   keyboard arrows still nudge on PC. (Decision 21.)
7. **"Points if you stop now"** assumes a 4.0-star design (800 points) and counts unfixed
   required fixes as well as the budget line. Recommended: yes. (Decision 13.)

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
   room side. Wall-mounted items (wall cabinets, shelves) are not in phase 2.
7. **Ladder.** Tiers, in belt order: `keep`, `clean`, `repaint`, `refinish`, `reface`,
   `replace`, then `remove` set apart. `keep` reverts the target to its starting state (free;
   shown only when the target has changes). `reface` exists only for items with fronts
   (cabinets). `remove` exists only for items. Surfaces: walls offer keep, clean, repaint,
   refinish, replace; floors offer keep, clean, refinish, replace.
8. **Condition per object.** `good`, `worn`, `damaged`, `broken`, stored on each starting item
   and surface, plus `flawPart` (the part index that shows the flaw) for items and `flaw`
   (`"stain"` or nil) for surfaces. Items you buy are `good`. Effective condition is derived
   from the starting condition and what has been done (decision 9), never stored.
9. **What each tier fixes** (effective condition, best result wins when several apply):

   | Applied | good | worn | damaged | broken |
   |---|---|---|---|---|
   | clean | good | good | damaged | broken |
   | repaint | good | good | damaged, painted over | broken |
   | refinish | good | good | good | broken |
   | reface | good | good | good | good |
   | replace | good | good | good | good |

   Locks (server rejects with `locked`, the belt greys the button): `clean` unless effective
   condition is `worn`; `repaint` and `refinish` when effective condition is `broken`. A
   painted-over flaw is visible and does not count as fixed.
10. **Reno state.** What has been done to a target is `Reno = { cleaned, paint, finish, front,
    replaced }` (all optional). Repaint sets `paint` and keeps `finish`. Refinish sets `finish`
    and clears `paint`. Reface sets `front`. Replace on a surface sets `replaced` (a material
    id) and clears `paint`, `finish` and `cleaned`. Replace on an item is a new placement with
    `replaces = <old id>` and the old item removed, in one history entry. Keep clears `Reno`.
11. **Spend is derived.** `spent` = sum over starting items and surfaces of the cost of their
    current `Reno` (each field set costs its tier once), plus demolition fees for starting
    items that are gone and not replaced, plus the price of every bought item, plus the cost of
    each revealed surprise. Each cost is computed as `math.floor(basis * percent / 100 + 0.5)`
    in whole dollars, then summed. Undo therefore refunds exactly.
12. **Prices** (placeholders, one table in `Budget.Tuning`). Item tiers are a share of the
    item's catalog price (`Recipe.resolve(item).price`): clean 5%, repaint 10%, refinish 25%,
    reface 45%, remove 5%. Surfaces use a basis of area times a rate: walls (length x wall
    height) at $30 per m², floors at $45 per m², with the same shares. Surface replace costs the
    area times the option's rate (drywall $30, tile $60, plank $45, carpet $30). Moving an item
    is free. Bought items cost their catalog price; renovating a bought item costs its tiers on
    its own price.
13. **Budget display.** Budget is the zone's reference cost (Standard tier; tier draws and
    jitter are phase 3): $9,000 for the test zone. The top bar shows spent and budget in
    dollars, the bar colour and a one-word state from `Scoring.barState` (Under, Near, Over;
    sage, amber, brick), and a points chip: the receipt total minus design points from
    `Scoring.buildReceipt(Budget.PREVIEW_STARS, spent, budget, unfixedFixIds)` with
    `PREVIEW_STARS = 4.0`. No multiplier is shown (hard rule 2).
14. **Surprise.** Surprise data lives only on the server
    (`src/server/zones/TestZoneSurprises.luau`): `mold`, on wall `K_W`, cost $1,500, revealed
    when that wall's `Reno.replaced` is set. The snapshot lists revealed surprises only. The
    hint is the wall's starting `flaw = "stain"`. Undoing the replace un-reveals and refunds.
15. **Required fixes.** Public, in `TestZone.fixes`: `door` (item `s3`, broken), `top` (item
    `s5`, damaged), `floor` (surface `floor_dining`, damaged). A fix is done when its target's
    effective condition is `good`, or (items only) the target was removed or replaced.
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
19. **Look is pure.** A pure `Look` module turns (item or surface, starting state, Reno,
    condition) into per-part colours, materials and flaw extras. The assembler and the room
    builder only apply it. Placeholder flaw visuals are code-only: worn and damaged darken
    toward a grime colour, a broken door sags 4 degrees on its hinge side, a cracked top gets a
    thin dark strip, a painted-over flaw is a slightly off-shade patch on its part, a wall
    stain is a dark blotch near the floor. At most one extra plain Part per item (the 6
    MeshPart cap is unchanged).
20. **Two-finger rotate** (Ari's phone note): twist and a two-finger sideways slide both turn
    yaw; a vertical slide tilts. In the first 15 px of combined movement the gesture picks its
    leading axis (twist angle, pinch distance, sideways slide, vertical slide) and locks it,
    except that pinch and twist may run together, as in map apps.
21. **Phone HUD** (Ari's phone note): the on-screen nudge arrows go away on every input type;
    keyboard arrows still nudge. The Small layout shrinks to the 44-point minimum.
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
-- RoomDef is removed by task 5 (kept as an alias of ZoneDef until then).
export type Placement = {
	id: string, itemId: string, swatch: number, cellX: number, cellZ: number, rot: number,
	wall: string?,            -- back flush to this wall (decision 6)
	start: boolean?,          -- true for the zone's starting items
	cond: Condition?,         -- starting condition; nil means good
	flawPart: number?,
	reno: Reno?,
	replaces: string?,        -- id of the starting item this one replaced
}
export type Surface = {
	id: string, kind: "wall" | "floor", ref: string,  -- ref: wall id or room id
	cond: Condition, flaw: string?, reno: Reno,
}
export type FixDef = { id: string, target: string, icon: string }   -- icon: "door" | "counter" | "floor"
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
| selected | tap an unlocked tier | previewing |
| selected | tap a locked tier | selected (shake, working tiers light up) |
| selected | Move, or Replace (items) | placing (move or replace ghost) |
| selected | Remove ok | idle |
| selected | catalog pick | placing (selection cleared) |
| previewing | another tier or option | previewing |
| previewing | confirm ok | selected (same target) |
| previewing | confirm refused | previewing (button shakes) |
| previewing | cancel, Esc, undo, redo, tap another target | selected (preview restored first; a tap selects the new target) |
| previewing | catalog pick | placing (preview restored, selection cleared) |
| placing | confirm ok, cancel, Esc | idle (replace ok: selected on the new item) |
| any | snapshot with `locked = true` | locked (placement and preview cancelled, selection cleared; camera, info card and report still work) |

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
- **Goal:** Ari's phone notes: smaller HUD on phones and no nudge arrows (decision 21).
- **Files:** `src/client/ui/Hud.luau`, `src/client/ui/Icons.luau` (drop unused arrow glyphs
  only if nothing else uses them), `src/client/placement/PlacementController.luau` (remove the
  `onNudge` hookup; keyboard arrows keep nudging).
- **Do:** remove the four nudge buttons, `onNudge`, and the `nudge*` pulse names. Small variant:
  buttons 44, confirm 60, gap 6, key caps 10; drawer open width at most 30% of the viewport
  width on Small (thumbnail cards shrink with it, keeping task 17's offset-height fix).
  Medium: buttons 50, confirm 72. Large unchanged. Nothing below 44 points.
- **Done when:** check passes; Studio check: screenshots at 667x375 and 1920x1080 in the device
  emulator; on 667x375 with the drawer closed the HUD covers less than 25% of the screen area.
- **Report:** `docs/plans/reports/phase2-4.md`.

### Task 5: Zone geometry (pure)
- **Owner:** luau-implementer. **Review:** reviewer.
- **Goal:** Replace the one-room `RoomDef` with `ZoneDef` in every pure module and define the
  two-room test zone geometry (decisions 4 and 5).
- **Files:** `src/shared/zones/TestZone.luau` (geometry only here; task 10 adds content),
  delete `src/shared/rooms/TestRoom.luau`, `src/shared/Types.luau` (remove `RoomDef`),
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
    type is `bad_args`), store it, and normalize the perpendicular cell as decision 6 says.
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
- **Ladder API:**
  - `Ladder.tiers(kind: "item" | "wall" | "floor", hasFronts: boolean): { Tier }` in belt order
    (decision 7; keep included).
  - `Ladder.effective(start: Condition, reno: Reno): (Condition, boolean)` condition and
    painted-over flag (decision 9).
  - `Ladder.check(kind, hasFronts, start, reno, tier, option): Reason` `"ok"`, `"locked"`
    (decision 9 locks, or a tier not offered for this kind), or `"bad_args"` (option missing,
    of the wrong type, or not in the right Palette list; `keep` and `clean` take no option).
  - `Ladder.apply(reno, tier, option): Reno` returns a new table (decision 10). `remove` and
    item `replace` are not handled here (they change placements).
  - `Ladder.options(kind, tier): { string }` option ids for pickers.
- **Rules:** `tier` and `option` arrive from a remote: reject wrong types, NaN and inf; test it.
- **Done when:** check passes.
- **Tests must cover:** every cell of the decision 9 table; every lock; best-result-wins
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
    normalized perpendicular cell): `s1` cab_base90_oak cellX 7 worn; `s2` cab_base60_oak
    cellX 12 worn; `s3` cab_base60_oak cellX 16 broken, flawPart 2 (door); `s4`
    cab_base90_oak cellX 21 good; `s5` cab_base60_oak cellX 26 damaged, flawPart 4 (top).
  - `startSurfaces`: kitchen walls K_S, K_N worn, K_W worn with `flaw = "stain"`, colour
    #D9C9A3 SmoothPlastic; KD_1, KD_2 worn #D9C9A3; dining walls good #CDBF9A; `floor_kitchen`
    worn SmoothPlastic #C8B79A (vinyl); `floor_dining` damaged Carpet #9A8B6E.
  - `fixes`: `{ id = "door", target = "s3", icon = "door" }`, `{ id = "top", target = "s5",
    icon = "counter" }`, `{ id = "floor", target = "floor_dining", icon = "floor" }`.
- **TestZoneSurprises:** `return { { id = "mold", target = "wall_K_W", cost = 1500 } }`.
- **Budget API:** `Budget.Tuning` (decision 12 shares and rates), `Budget.PREVIEW_STARS = 4.0`,
  `Budget.surfaceBasis(zone, surface): number`, `Budget.targetCost(basis, reno, kind): number`,
  `Budget.spent(zone, snapshotLike, surprises): number` (snapshotLike has placements and
  surfaces), `Budget.revealed(snapshotLike, surprises): { Revealed }`,
  `Budget.fixStatus(zone, snapshotLike): { FixStatus }`,
  `Budget.previewPoints(spent, budget, fixes: { FixStatus }): number` (decision 13; returns
  receipt final minus design points), `Budget.band(cost): number` (1 to 4, decision 23).
- **Done when:** check passes; every start item passes `Grid.check` against the others.
- **Tests must cover:** worked costs: reface s3 = 655; refinish s5 = 364; clean s1 = 104;
  remove s2 = 73; refinish `floor_dining` = 198; repaint `wall_K_N` = 39; replace `wall_K_W`
  = 302 plus mold 1,500 once revealed. Scenario total: reface s3, refinish s5, refinish
  dining floor, replace K_W, buy one `cab_base60_shaker` (1,880) = 4,899, all three fixes
  done. Replaced start item pays no demolition fee; removed one does. Undo-style revert
  (reno back to empty) gives the starting spend of 0. Repainting twice costs one repaint;
  repaint then refinish costs the refinish only (refinish clears paint); refinish then
  repaint costs both. `previewPoints(9900, 9000, no fixes undone) = -62`; with one fix
  undone `= -136`. Fix done by removal of s3, by replace of s3, and not done by repaint of
  s5 (painted over). Bands at 249, 250, 999, 1000, 2999, 3000.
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
  `isLocked(): boolean`. History entries become a list of changes
  (`{ kind: "item" | "surface", id, before, after }`) applied together; replace is one entry.
  `keep` on an unchanged target and a renovate that changes nothing return ok with no entry.
  When locked, every mutating method and undo/redo return `time_up`. `snapshot()` fills
  `surfaces`, `spent`, `budget`, `fixes`, `revealed` (from the surprises passed in), `locked`.
  Returned tables are copies.
- **Rules:** every method argument may come from a remote: reject wrong types, NaN and inf;
  test it.
- **Done when:** check passes; all phase 1 PlacementState tests still pass under the new name.
- **Tests must cover:** renovate each tier on an item and a surface; locked tiers return
  `locked`; bad tier, bad option, unknown target, non-string id, NaN and inf in replace cells
  all `bad_args`/`not_found`; replace a start item (spend drops the old item's fee, adds the new
  price, fix `door` done), undo the replace (old item back, spend back); replace a bought item;
  remove then undo a start item keeps id `s3` and its condition; a surprise appears in
  `revealed` after replacing `wall_K_W` and leaves on undo; `lock()` blocks place, renovate,
  undo; snapshot copies cannot mutate state; history cap 100 still holds with mixed entries.
- **Report:** `docs/plans/reports/phase2-11.md`.

### Task 12: Look and assembler
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** Pure appearance for items and surfaces (decision 19), applied by the assembler and
  a small surface painter.
- **Files:** `src/shared/reno/Look.luau`, `tests/shared/Look.spec.luau`,
  `src/shared/furniture/Assembler.luau` (opts gain `reno`, `cond`, `flawPart`),
  `src/shared/reno/SurfacePainter.luau` (Roblox edge: applies a surface look to its parts).
- **API:** `Look.item(itemId, swatch, reno, cond, flawPart): { parts: { { piece, color,
  material, sag: boolean?, patch: boolean? } }, extra: { kind: "crack", part: number }? }`
  (pieces after `applyFront`); `Look.surface(surface): { color, material, stain: boolean }`.
  Grime: colour lerped toward #5A4E3C by 0.18 (worn) or 0.30 (damaged), only while the
  effective condition is still worn or damaged. Painted-over: `patch` on `flawPart`. Broken
  door sag on `flawPart` until fixed. Stain shows on a wall until it is replaced or refinished.
- **Done when:** check passes; Studio check: build each start item in each condition side by
  side and screenshot it.
- **Tests must cover:** grime only while unfixed; repaint colour lands on paint and wood slots
  and not on metal or stone; refinish sets all three of its slots; reface swaps pieces and
  clears sag; patch only for painted-over; stain cleared by replace and refinish but not by
  repaint or clean.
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
- **Report:** `docs/plans/reports/phase2-13.md`.

### Task 14: Icons and UI store
- **Owner:** luau-implementer. **Review:** sonnet-review.
- **Goal:** The icon set phase 2 needs and the client state store React panels read.
- **Files:** `src/client/ui/Icons.luau`, `src/client/ui/UiStore.luau`,
  `src/client/ui/react/useUi.luau`, `src/client/Main.client.luau` (feeds the store from
  snapshots, mode changes and `RenovateEndsAt`).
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
- **Goal:** Budget bar, points chip and timer, always visible top right, plus prices on catalog
  cards and the red-zone haptic (decisions 13, 23, 26).
- **Files:** `src/client/ui/react/TopBar.luau`, `src/client/ui/Haptics.luau`,
  `src/client/ui/Hud.luau` (price label on each catalog card, formatted `$1,880`),
  `src/shared/ui/Money.luau` (pure `format(n)`), `tests/shared/Money.spec.luau`.
- **Rules:** below the top bar inset, right side. Bar fill = spent / budget, capped at 1.25 of
  the bar width; colour and one-word state from `Scoring.barState`; dollar figures `$4,899 /
  $9,000`; points chip `+12` or `-62` from `Budget.previewPoints` (zero shows `0`); when
  `preview.delta` or `ghostCost` is set, a lighter segment shows where spend would land and the
  chip shows the would-be points. Timer `m:ss` from `endsAt - workspace:GetServerTimeNow()`,
  brick in the last 60 s; at `locked` it shows `0:00`. No other words. Haptic fires once per
  crossing into Over. Touch-first sizes per display size.
- **Done when:** check passes; Studio check: screenshots at 667x375 and 1920x1080 with spend
  under, near and over budget (drive spend with renovations); nothing overlaps Roblox's top
  bar buttons.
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
  number?, band: number?, locked: boolean, lockIcon: Condition?, works: boolean } }, move:
  boolean, rotate: boolean }`. Cost is the cheapest option's delta for the tier (exact cost
  for tiers without options), from `Budget`; `keep` cost is the refund (negative) and the
  button is absent when the target is unchanged; `works` marks tiers that would make the
  effective condition good (for the light-up after a locked tap).
- **ToolBelt:** bottom centre, Move and Rotate first (items only), then the ladder left to
  right in a light-to-dark Blueprint ramp, Remove apart in Brick. Each button: icon, cost and
  band chip. Locked: greyed with the condition glyph; tap shakes it and pulses the `works`
  buttons for 1 s. Tapping an unlocked tier with options opens the picker (swatch dots for
  paints, finish chips for finishes, front thumbnails for reface, floor material chips) and
  starts a preview with the first option; tiers without options preview at once. At 667x375
  with the drawer closed the belt must fit; if it cannot at 44-point buttons, it scrolls
  horizontally. Move, Rotate and Remove fire the existing `Hud` signals `onMove`, `onRotate`
  and `onRemove`, so `SelectionController` keeps handling them.
- **Done when:** check passes; Studio check: screenshots of the belt for s3 (broken: clean,
  repaint, refinish locked), s1 (worn), `floor_dining` and `wall_K_W`, at 667x375 and
  1920x1080.
- **Tests must cover:** button order per target kind; locks match `Ladder.check`; costs match
  task 10's worked numbers; keep absent when unchanged and negative when changed; `works`
  for broken (reface, replace only) and damaged (refinish, reface, replace).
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
  `Look`, `Assembler.build({ reno, cond, flawPart })`, `SurfacePainter`, `UiStore`, `Haptics`.
- **Rules:** preview per decision 24, with `UiStore.preview.delta` from `Budget`. Compare held
  shows the before look; release shows the preview. Confirm keeps the preview until the
  reply; ok ends preview and fires the confirm haptic; a refusal stays in previewing and
  shakes the confirm button (`locked` or `time_up` also refresh from the next snapshot). Replace
  from the belt opens the catalog drawer in a pick-to-replace state; picking starts
  `beginReplace`. A snapshot arriving during preview rebuilds the preview from the new state
  if the target still exists, otherwise ends preview and deselects. A `locked` snapshot ends
  everything (mode `locked`).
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
  one-word label (Door, Countertop, Floor), a tick when done (decision 25: no fly-to). Opening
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
  the effective condition glyph and one word (Good, Worn, Damaged, Broken), a painted-over
  mark if set, and the clipboard glyph if the target is a required fix. A long-press on a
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
  2. Place, rotate and delete cabinets by touch; snap one back against a wall.
  3. HUD size: does it leave enough room to see the house?
  4. Renovate the kitchen: use each ladder tier at least once, open the inspector report,
     long-press an object, jump rooms with the chips, watch the budget bar and timer.
- **Gate A:** does placing and rotating furniture feel good on a phone? Answer yes, or list
  what feels wrong; those items become the first tasks of phase 3.
- **Taste question (no gate):** does fixing versus replacing feel like a real choice?
