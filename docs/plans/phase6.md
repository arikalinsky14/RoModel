# Phase 6 plan: Ceilings, ceiling lights and the eye-level walk-through

Asked by Ari 2026-12-18 15:20 UTC: "I also want certain camera orientations to be able to see/paint
ceilings. Eventually showcases will be an eye level walk through (automated camera movement) of the
rooms redone so ceiling will be visible... and ceiling lights come into play then."
Ari 2026-12-18 21:19 UTC: keep building near 24/7 with wise model use; Sonnet runs Studio passes,
Opus plans and reviews; Ari only for taste calls and big reviews.

Builds on Phase 5 (branch claude/project-thread-88zi52, PR 13). Starts once the Phase 5 retest fixes
land; the plan is written on Claude's defaults below (amend by number if Ari differs).

## Decisions

1. **Ceilings exist as surfaces.** Every room gets a ceiling at `wallHeight` (2.4 m). Ceiling pieces
   follow the floor patches exactly (decisions 4, 5a, 7a of phase 5): id `ceiling_<patchId>` or
   `ceiling_<patchId>@<roomId>` when a patch spans rooms. A strip left by a removed wall gets a
   ceiling strip piece, smooth drywall, condition good (the patch is part of the demolition price),
   so it shows against a popcorn neighbour and invites a refinish.
2. **Ceiling ladder:** keep, clean, repaint, refinish, replace. Refinish options are textures:
   `smooth` (scrape popcorn), `knockdown`, `popcorn`. Replace is new drywall (smooth, painted white).
   Prices per m2 in phase 4 bands (repaint 8, refinish smooth 18, knockdown 14, popcorn 10, replace
   30; placeholders, tuned at Gate B). Multi-select and RenovateMany (16e) work on ceilings.
   Scope: a ceiling piece is in scope when its room is in scope (decision 5a origins).
3. **Start house ceilings:** popcorn in living, entry, hall, bedrooms; smooth in kitchen, bath,
   laundry, garage; colour builder white aged to ivory (worn). One water stain flaw (`stain`) on a
   ceiling in the bath scope as an optional fix target. New random bad surprise "Water stain on the
   ceiling" in the surprise pools (random per round, same for all players).
4. **Seeing ceilings: eye mode.** The dollhouse stays as it is and hides every ceiling (like the
   roof). Zooming in past a threshold (distance under 4 m) inside a scope room drops the camera into
   eye mode: camera at 1.6 m inside the focused room, free look with pitch from -60 (down) to +70
   (up), ceilings of the house shown, walls never cut. Zooming back out returns to the dollhouse at
   the last yaw. Touch: pinch in to enter, one finger drags look, pinch out to leave. Mouse: wheel in,
   right drag looks, wheel out. No new button (hard rule 3); the first time eye mode is available the
   zoom control pulses.
5. **Ceiling lights are ceiling items.** New mount `ceiling`: the item hangs from the ceiling plane,
   footprint checked against other ceiling items (no overlap) and kept 0.3 m from walls; fans need
   0.45 m clearance from walls. Placed and moved like other items (server checks, hard rule 1),
   placement ghost only in eye mode or from the dollhouse by tapping the floor under the spot (the
   ghost shows at ceiling height, cut away with the walls). Category `light` gains a Ceiling tab row.
6. **Real light, phone budget.** A light item carries `light = { kind: "point" | "spot", range,
   brightness, color }` in Catalog. Light instances are created client side only for the house being
   viewed (own plot in renovate, toured plot in showcase), at most 8 per house, shadows off, others
   stay unlit meshes. Lamps from phase 4 (floor and table lamps) get lights too. Lighting stays
   daytime; interior exposure tuned so lights read at eye level.
7. **Walk-through showcase.** Each house's tour becomes: 2 s overhead establishing shot (as today),
   then an eye-level walk at 1.6 m through the scope rooms in a path that enters through a doorway,
   visits every scope room and ends facing the biggest change. Ceilings and lights on. The "before"
   view uses the same path start on the before clone. Timings stay `showcasePerHouse` (15 s) and
   friends; the path is time scaled to fit. Avatars stay hidden. Camera only: no collision.
8. **Tour path is pure and deterministic:** `TourPath.build(geo, scopeRooms, seed)` from the plot's
   HouseGeo (edited) returns waypoints kept at least 0.35 m from walls and items' footprints where
   possible, passing door cells through their centre, smoothed with centripetal Catmull-Rom; the
   same seed (round id plus slot) gives the same path for every viewer.
9. **Bots** sometimes repaint ceilings, scrape popcorn (more often in living rounds) and add a ceiling
   light; bot voters give a small plus for updated ceilings and lit rooms (inside the content term).
10. **Saving and snapshot:** ceilings are surfaces in the existing snapshot (compact, same shape);
    ceiling items are placements with mount `ceiling`. No new DataStore keys.
11. **Mode table** (client, extends phase 5 decision 16; every client brief keeps it):

    | From | Event | To |
    |---|---|---|
    | dollhouse (any mode) | zoom in under 4 m with the focus inside a scope room | eye mode, same mode (selection, placing, tool armed carry over) |
    | eye mode | zoom out past EYE_LEAVE (7 m) | dollhouse, same mode (placing and tools carry over; a selected ceiling is cleared: outline gone, belt hidden, HUD idle) |
    | eye mode | tap a ceiling piece | selected (surface ladder for ceiling) |
    | eye mode | tap catalog card with mount ceiling | placing (ghost on the ceiling plane under the pointer) |
    | dollhouse | tap floor while placing a ceiling item | ghost at ceiling height above that cell |
    | any | phase leaves renovate | idle, dollhouse |
    | dollhouse (lobby, results to lobby) | phase becomes lobby or brief | lobby walk: eye level walk through the own house, ceilings and lights on, doors open, no input |
    | lobby walk | lobby to brief | same walk keeps going (no cut) |
    | lobby walk | zone changes (new brief zone) | stop, dollhouse restarts, a fresh walk starts |
    | lobby walk | phase becomes renovate, showcase or results | stop at once: dollhouse orbit, cutaway, roof, ceilings hidden, doors restored, lights back to dollhouse |

12. **Bath hall extension dropped (task 15d).** The idea was to extend bath tours into the hall so
    the three bath walks differ more. The bath scope already includes the hall room, and the route
    drops the hall whenever it does not fit the slot at 0.7 m/s, so an extra step would be dropped
    by the same rule. Variety comes from seeded start facings (by tour index) and a mid route glance
    instead.

## Shared contracts (task 1)

- `Types.Mount` adds `"ceiling"`. `Types.Surface.kind` and `SurfaceInfo` kinds add `"ceiling"`.
- `Types.LightDef = { kind: "point" | "spot", range: number, brightness: number, color: string }`;
  `CatalogItem.light: LightDef?`.
- Surface ids: `ceiling_<patchId>` and `ceiling_<patchId>@<roomId>`. Fix icon `"ceiling"`.
- `Ladder.tiers("ceiling")` and `Palette.ceilingFinishes`, `Palette.surfaceReplace.ceiling`.
- `CameraMath.EYE_ENTER = 4`, `EYE_HEIGHT = 1.6`, `EYE_MIN_PITCH = -60`, `EYE_MAX_PITCH = 70`.
- `TourPath` module in `src/shared/round/TourPath.luau` (pure, Lune tested).
- No new remotes: Renovate, RenovateMany, Place, Move cover ceilings and ceiling items.
- Pure modules in `src/shared` with relative string requires; server and client reach them by
  instance path (as phase 5).

## Tasks

Owner `luau-implementer` unless named; review tier in brackets. Every brief taking remote values:
reject wrong types, NaN and inf; test it. Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1
bash scripts/check.sh` (cloud). Reports at `docs/plans/reports/phase6-<n>.md`.

1. **Contracts** [reviewer]: the types and constants above; Ladder and Palette ceiling rows; specs for
   ids and tiers.
2. **Ceiling geometry and rules** [reviewer]: HouseGeo ceiling pieces from patches (decision 1),
   surfaceInfo areas, Budget pricing (decision 2), scope refusals, ceiling strip pieces on wall
   removal, start data (decision 3) in House1994 and HouseCheck, the stain flaw and the new surprise
   in ZoneSurprises. Specs: ids mirror floor pieces after merges and splits; strip piece appears on
   removal; costs per tier; out-of-scope refusal; surprise same for every player in a round.
3. **Ceiling items** [reviewer]: mount `ceiling` in Recipe.mountInfo, Grid (footprint on the ceiling
   plane, overlap, wall and fan clearance, scope), PlaceMath; WallEdit: a new wall under a ceiling item
   refuses `occupied` only when the item's footprint crosses the wall line. Specs for every
   threshold (0.3 m, 0.45 m fan), overlap, scope, NaN/inf.
4. **HouseBuilder ceilings** [reviewer]: ceiling parts per piece (one thin slab per rectangle, tagged
   `Ceiling`, CanQuery on, hidden by default via LocalTransparencyModifier on the client), finishes
   and textures through SurfacePainter, incremental update on edits; engine spec: ceilings cover every
   floor cell once, update equals a fresh build after a removal.
5. **Lights runtime** [sonnet-review]: client `LightController` adds Light instances to light items of
   the viewed house (decision 6, cap 8 nearest to the camera's room, shadows off), removes them
   elsewhere; Catalog `light` rows for existing lamps. Streaming: light items live in persistent
   plots already; no new persistence.
6. **Eye mode camera** [sonnet-review]: CameraMath eye state (pure, specs for enter/leave thresholds,
   pitch clamps, focus kept inside the room), Cutaway off in eye mode, RoofGuard/ceiling visibility
   (ceilings shown only in eye mode and walk-through), input mapping per decision 4, touch first,
   `Camera:ScreenPointToRay` for InputObject positions, mode table rows 1 and 2.
7. **Ceiling UI** [sonnet-review]: tapping ceilings in eye mode selects them (SelectionController),
   ladder and OptionPicker swatches for textures, multi-select; catalog row for ceiling lights;
   placement ghost on the ceiling (eye mode) and from the dollhouse (decision 11 rows 4 and 5).
8. **TourPath** [reviewer]: pure path builder per decision 8 with specs (inside floor cells, clearance,
   passes through doorways, visits every scope room, deterministic per seed, fits the time).
9. **Walk-through showcase** [sonnet-review]: TourCamera plays establishing shot then the path;
   BeforeView at eye level on the clone; ceilings and lights on; compare hold still works.
10. **Bots** [reviewer]: decision 9; 50 seeds per scope stay valid; voter term spec.
11. **Art: ceiling fixtures** (asset-builder): dated brass flush mount, oak and brass ceiling fan with
    light kit, modern drum flush mount, glass pendant, recessed can trim, dated brass chandelier;
    triangle caps; render sheet to `/mnt/project-files/phase6-renders/`; upload under the group in a
    session with the key. Catalog entries go with task 3.
12. **Art: ceiling textures** (asset-builder): popcorn and knockdown materials (baked like phase 4),
    water stain decal; upload.
13. **Engine tests** (cloud): `python3 scripts/engine_test.py` with the task 4 and 3 specs.
14. **Studio pass** (Sonnet, Remote Control on Ari's PC): eye mode on phone and PC, ceiling paint and
    textures, ceiling lights place/move/undo, light cap, walk-through on edited houses, before view,
    frame time with lights on the iPhone emulator; screenshots; report.
15. **Fixes from 14.**
16. **Taste check** (needs-ari): Ari watches a walk-through and uses eye mode on phone and PC; then
    Gate B playtest as planned (do friends ask for a second round without being prompted?).

Order: 1, then 2 to 4 (each needs the last), 5 to 7 after 4, 8 after 1, 9 after 6 and 8, 10 after 3,
11 and 12 any time, 13 after 4, then 14 to 16.
