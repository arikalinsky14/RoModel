# Phase 4 plan: Alpha content

Source: the alpha roadmap (phase "Alpha content", weeks 9 to 10) and the design doc sections
"Houses, eras, required fixes and surprises", "Renovation actions", "Art direction" and
"Furniture system". Excerpts: `docs/design/roadmap-phase4.md`.

Branch: the build session cuts `claude/phase4-build-<suffix>` from this plan's branch (or from
main once the plan PR is merged) and opens one PR per round of tasks. Ledger:
`docs/plans/phase4.ledger.md`. Reports: `docs/plans/reports/phase4-<n>.md`.
Checks after every task: `bash scripts/check.sh` (cloud: see "Cloud toolchain" below).

Goal: the game becomes playable with friends. A 1990s builder-grade starter house with three
renovation zones (kitchen and dining, living room, bathroom), each dated, damaged and with its
own required fixes and surprise; about 40 catalog items built from Blender pieces, grouped by
category; wall, floor and finish materials; and the backlog items Ari asked for (furniture
categories, countertop colour, counters that join). Ends with Ari's taste review and the Gate B
playtest deferred from phase 3.

Roadmap lines:

- 1990s starter house with three zones: kitchen, living room, bathroom.
- About 40 catalog items from the Blender kit, each in a few colors.
- Wall, floor and finish materials from CC0 textures.

## Ari's answers

1. 2026-12-17: phase 3's Gate B playtest waits until this content exists ("not nearly playable,
   not enough furniture/setup"). Asked at the end of this phase (task 22).
2. Backlog to fold in: furniture categories, countertop colour pickable, counters that extend
   over small gaps and join neighbours (like Bloxburg).

## Decisions made while planning

Phase 1 to 3 decisions hold unless named here. Each is easy to change; amend by number.

1. **Cloud Blender.** Blender runs in cloud sessions as the `bpy` Python module (Blender 5.0.1,
   Python 3.11 through `uv`), proven on 2026-12-17: import, mesh build and FBX export work
   headless. `scripts/blender.sh <script.py> -- <args>` runs a script under that module on any
   machine (uses `blender` when installed, else the uv venv). Check renders use Cycles on CPU
   at low samples (EEVEE may need a GPU); renders stay light (memory note) but readable.
2. **Upload path.** Pieces upload as Roblox Model assets (FBX, one piece per file) through the
   Open Cloud Assets API, owned by the group Load Bearing Games. `scripts/upload_pieces.py`
   uploads changed FBX files, polls the operation, and writes `assetId` per piece into
   `src/shared/furniture/PieceAssets.luau` (committed). The game loads them at server start
   with `InsertService:LoadAsset` into `ReplicatedStorage.Assets.Pieces` (which the assembler
   already reads), so no hand import is needed. Needs the group API key with assets read and
   write (Ari, task 7). If the cloud environment cannot reach `apis.roblox.com`, the upload
   runs from a Remote Control session on Ari's PC with the key in a local environment
   variable. Until a piece has an asset id the assembler's greybox fallback draws it.
3. **The house.** One 1990s builder-grade starter house (honey oak, polished brass, beige
   carpet, almond appliances, popcorn ceiling hinted by an off-white ceiling colour), three
   zones, one per round, drawn at brief start and named on the brief card by an icon:
   - `kitchen`: the phase 2 test zone grown into kitchen plus dining (keeps its four fixes
     and the mold surprise, gains an L of cabinets with a sink base and appliances).
   - `living`: living room plus entry. Fixes: stained carpet, torn sofa (broken), cracked
     window pane, loose stair rail or skirting. Surprise: hardwood under the carpet (a saving:
     refinishing it is cheap). Reference cost set by task 4.
   - `bath`: bathroom plus hall closet. Fixes: leaking tap (vanity, broken), cracked tile,
     mildew on the tub surround, loose towel bar. Surprise: rotten subfloor under the toilet.
   Zones are data (`ZoneDef` with content) in `src/shared/zones/`, registered in `Zones`.
4. **Zone everywhere.** Every place that reads `TestZone` directly reads the round's zone
   instead: `RoundPublic.brief.zone` (zone id), `HouseService.beginRound(slot, budget, zoneId)`,
   the client's camera, cutaway, before view, bots and to-do panel. Plots rebuild their room
   shell when the zone changes between rounds.
5. **Catalog size and categories.** About 40 items in six categories: `kitchen` (base, sink
   base, wall cabinets, tall pantry, fridge, stove, dishwasher), `dining` (tables, chairs),
   `living` (sofas, armchair, coffee and side tables, TV stand, bookshelf), `bath` (vanities,
   toilet, tub, mirror, towel bar), `light` (floor and table lamps, pendant), `decor` (plants,
   rugs, wall art, cushions). Each item has 2 to 4 colour options. Category tabs (icon only)
   sit at the top of the catalog drawer; the drawer opens on the category of the room in view.
6. **Pieces, not finished models** (CLAUDE.md rule 5). New piece families: `table`, `seat`
   (frame, cushion, leg), `shelf`, `appliance` (body, door, handle), `fixture` (vanity, toilet,
   tub, sink), `light`, `decor`, `wallmount` (wall cabinets, mirror, towel bar, art). Each
   catalog item stays at most 6 MeshParts and under 3,000 triangles (CLAUDE.md load speed).
   `PieceKind` grows accordingly; the ladder's coverage rules map new kinds (cushions count
   as doors for reface, i.e. reupholster; appliance bodies as frames).
7. **Wall-mounted items** (deferred from phase 2 decision 27): an item with `mount = "wall"`
   places only with `wall` set, at a fixed height from its recipe, and checks overlap against
   other wall items on that wall span, and against floor items and surface decor by full 3D box (height ranges), so a wall cabinet can hang over a base cabinet but never cuts into a fridge or pantry (amended after the task 5 review: Ari does not want items overlapping). Small decor (`mount = "surface"`)
   snaps onto counter tops, tables and shelves (CLAUDE.md load speed 3) and checks overlap
   only with decor on that surface.
8. **Materials.** No CC0 texture host is reachable from cloud sessions, so materials are our
   own: tileable textures baked procedurally in Blender (tile, plank, carpet, wallpaper,
   laminate, quartz, wood grain), uploaded as Images, and used through `MaterialVariant`s
   created at server start (`src/shared/reno/Materials.luau` lists them). If Ari prefers real
   CC0 scans, a PC session can download them from ambientCG or Poly Haven later; the material
   list stays the same.
9. **Countertop colour** (backlog): counter tops get their own swatch on purchase (a second
   colour row in the catalog card for items with a `top`), and refinish on a top picks from
   the stone finishes.
10. **Counters that join** (backlog): a base cabinet placed within 0.15 m of another base
    cabinet along the same wall gets one continuous top over both (the top pieces stretch to
    meet; the gap is covered). Purely visual and computed on the client and server from
    placements, never stored.
11. **Bots** read zones and the catalog, so they need no rewrite, but the planner learns
    categories (bots furnish the zone's rooms with fitting categories) and wall mounts.
12. **Not in phase 4:** more houses or eras, lobby saved builds, analytics, sounds and tier
    animations (phase 5 polish), gamepad, damage highlighting, Pro briefs.
13. **Contract additions from the task 2 review:** dated start items, a `rug` mount, wall
    mount height in catalog data, a category per room, and an `arm` piece kind (see the
    contracts block). Folded into task 2 round 2 so later tasks do not reopen Types.
14. **Random surprises** (Ari 2026-12-17: "randomized per game, never constant per room or
    house"). Each zone has a pool of 3 to 5 possible surprises, good and bad, each with a
    target surface or item that exists in that zone and a cost range. Every round draws 1 or 2
    from the pool with the round rng (bad ones more likely; a good one in about a third of
    rounds), costs drawn inside the range and rounded to $50. The draw is the same for every
    house in a round, so voters compare like with like (easy to change to per house). Draws
    stay on the server until revealed.
15. **Surprise notice** (Ari 2026-12-17). When a surprise is revealed the player gets a notice
    card at the top centre: a short headline ("Good news: hardwood under the carpet!" or "Bad
    news: leak in the wall!") and the cost change in points style (+$600 / -$900 shown as
    money, never a multiplier). It has an X and closes by itself after 5 seconds; a thin bar
    shows the time left. Green-tinted for good, red-tinted for bad, theme tokens. Ari asked for
    this text, so it is a named exception to CLAUDE.md rule 3; keep it to one line.
16. **Bot votes read content** (amends phase 3 decision 10, task 19). The bot star formula
    gains a `content` term in [-0.35, 0.5]: room fit (items match their room's category;
    light and decor fit anywhere; replacements of start items are ignored) plus paint
    harmony (wall colours from one Palette family). Zero for an untouched house; noise and
    the equal-stars re-roll are unchanged. Known bias: bots paint from one colour family, so
    harmony slightly favours bot houses; watch it at Gate B.

## Cloud toolchain (for the build session)

- Roblox tools: download the release zips listed in `rokit.toml` from
  `https://github.com/<repo>/releases/download/<tag>/<file>` into `~/.local/bin` (no rokit).
- Selene: the Roblox std host is blocked; use a std that is `luau` plus the Roblox globals as
  `any` (see `docs/plans/phase3.ledger.md` header) and pass `SELENE_CONFIG`.
- Blender: `uv venv -p 3.11` then `uv pip install bpy==5.0.1` (task 1 scripts this).

## Shared contracts (task 2)

```luau
-- Types additions
export type ZoneId = "kitchen" | "living" | "bath"
export type Category = "kitchen" | "dining" | "living" | "bath" | "light" | "decor"
export type Mount = "floor" | "wall" | "surface"
-- PieceKind adds: "seat" | "cushion" | "leg" | "shelf" | "body" | "fixture" | "lamp" | "decor"
-- CatalogItem adds: category: Category, mount: Mount?, name: string (one or two words, for
--   the name tag on press only), topSwatches: { Swatch }? (decision 9)
-- ZoneDef adds: zoneId: ZoneId, reference: number (reference cost), icon: string
-- Brief adds: zone: ZoneId
-- Placement adds: surface: string? (id of the item a decor piece sits on), topSwatch: number?
-- Amended after the task 2 review (decision 13):
-- Mount adds "rug" (floor level, overlaps only other rugs; sits under tables and sofas)
-- PieceKind adds "arm"
-- CatalogItem adds dated: boolean? (start items only: never in the drawer, server refuses to
--   buy them), mountHeight: number? (metres from floor to the item's bottom, wall mounts)
-- RoomRect adds category: Category? (what the drawer opens on and what bots furnish there)
```

## Tasks

Owner `luau-implementer` unless named; `asset-builder` for Blender; review tier in brackets.

0. **Excerpt** (main, done while planning): `docs/design/roadmap-phase4.md`.
1. **Cloud Blender and art checks** [sonnet-review]: `scripts/blender.sh`, `scripts/setup_blender.sh`
   (uv + bpy), `art/tools/tricount.py` and `check.sh` use them so triangle counts run in the
   cloud; a 6-MeshPart-per-item check from catalog data (CLAUDE.md load speed 2, now enforced).
   Done when the existing cabinet kit re-exports and counts in a cloud session.
2. **Contracts** [reviewer]: the types above, `Zones` registry with `kitchen` from TestZone,
   catalog fields with categories on the existing four items. Specs for the registry.
3. **Zone everywhere** [reviewer]: decision 4 across server and client; plot shell rebuild on
   zone change; RoundBrief draws the zone; brief card shows the zone icon. Studio check: three
   fast rounds on three zones (only `kitchen` has content until task 4).
4. **Living and bath zones** [reviewer]: zone data (rooms, walls, windows and doors as wall
   openings, start items as greybox until art lands, start surfaces with era colours, fixes,
   surprises on the server, reference costs), specs as for TestZone. The kitchen grows an L.
5. **Wall-mounted and surface items** [reviewer]: decision 7 in HouseState, Grid, PlaceMath,
   PlacementController (ghost on wall faces; decor snaps to tops). Specs for every rule.
6. **Materials module** [sonnet-review]: `Materials.luau` list, MaterialVariant setup at
   server start from image asset ids (greybox Roblox materials until ids exist), Palette
   surface options point at them.
7. **Upload pipeline** (needs-ari for the key) [reviewer]: `scripts/upload_pieces.py`,
   `PieceAssets.luau`, server loader with greybox fallback. Ari: create the group API key
   (assets read and write for the group, experience access), then either add
   `apis.roblox.com` plus the key as a secret to the cloud environment, or keep it on the PC.
8. to 13. **Art families** (asset-builder, one task each, renders checked by the agent,
   triangle and part caps enforced): 8 kitchen (sink base, wall cabinets, pantry, fridge,
   stove, dishwasher, new door and handle styles), 9 dining (tables, chairs), 10 living (sofa,
   armchair, tables, TV stand, bookshelf), 11 bath (vanity, toilet, tub, mirror, towel bar),
   12 lights and decor (lamps, pendant, plants, rugs, art, cushions), 13 shell details
   (window and door frames, skirting, era fixtures) and the baked material textures.
   Each task also adds its catalog items with 2 to 4 swatches and prices.
14. **Taste checkpoint** (needs-ari): one contact sheet per family posted to Ari; fixes go
    back to the family task before upload.
15. **Upload and wire** (PC Remote Control or cloud, per task 7): upload all pieces and
    textures, commit asset ids, Studio check that every catalog item builds from real meshes.
16. **Catalog categories UI** [sonnet-review]: icon tabs, opens on the room in view.
17. **Countertop colour** [sonnet-review]: decision 9.
18. **Counters that join** [reviewer]: decision 10, pure join math with a spec.
19. **Bots for the new content** [reviewer]: decision 11; 50-seed specs per zone.
20. **Studio functional pass** (Sonnet, Remote Control on Ari's PC): every zone in fast mode,
    every catalog item placed, wall and surface items, materials, screenshots at 667x375 and
    1920x1080.
21. **Fixes from task 20.**
23. **Random surprise pools** [reviewer]: decision 14. Server registry of pools per zone,
    draw per round in RoundService, Budget and HouseService use the drawn list; bots unaware.
    Specs: determinism per seed, every pool target exists in its zone, distribution over 500
    seeds (good share about a third), costs in range and rounded.
24. **Surprise notice** [sonnet-review]: decision 15. Server sends the revealed surprise (id,
    good or bad, cost) to that player only at reveal; client notice card with X and 5 second
    auto close; RevealEffect also plays on floors (good: warm shimmer, bad: dark stain pulse).
22. **Gate B playtest** (needs-ari): a normal-length round on phone and PC, ideally with
    friends. Gate question: do friends ask for a second round without being prompted?

Order note: tasks 1 to 7 unblock everything; art tasks 8 to 13 can run while Ari makes the
key; 16 to 19 do not depend on art. The build session stops at each needs-ari task, finishes
the independent tasks, and leaves Ari one message with what to do.
