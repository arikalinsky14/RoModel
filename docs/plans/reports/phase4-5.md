# Phase 4 task 5: Wall-mounted and surface items

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (452+ specs). Not run in Studio (none here): the client ghost on walls and tops is untested visually.

## Rules (all server side, in Grid.check, which HouseState calls for place, move and replace)
Grid.check gains an optional sixth argument `mountOf` (Recipe.mountInfo). Without it every item is a floor item, so old callers and specs behave as before.
- floor: overlaps only floor items (ignores wall, surface, rug).
- rug: floor level, overlaps only rugs; floor items may stand on rugs and rugs may lie under them.
- wall: needs `wall` (else bad_args), same flush, facing and in-face-span rules as before, so it cannot cross a wall end or a doorway gap (those are wall ends). Rejected out_of_bounds if mountHeight + height exceeds the zone wall height. Overlap only against other wall items whose height range also overlaps (decision added by me: a towel bar at 1.10 to 1.15 and a print at 1.25 up may share a span; touching ranges allowed). Never checked against floor items.
- surface: needs `surface` (id string; nil, number, NaN, inf, table, unknown id all bad_args), no `wall`. Host must be a placed floor or wall item with a top (not decor, not a rug). Every corner of the decor must lie inside the host top rect (turned with the host; touching the edge passes, one cell out is out_of_bounds). Overlap only against decor on the same surface. A floor or wall item with `surface` set is bad_args.
- Epsilon is 1e-4 m, so a 1 cm overlap is rejected and exact edge contact is allowed (Grid spec uses 0.61 vs 0.60 wide items).

## Which items host decor (decision)
New catalog flag `CatalogItem.hostsDecor` (Types). `Recipe.mountInfo(itemId)` returns `{ mount, mountHeight, height, top }`. The top is the item's highest `top` piece rect (offset and size from the recipe), or the root footprint at full height for items without a top piece (console, bookshelf). Flagged: base and sink cabinets (3 colourways), slab base, vanity 90 (2) and floating vanity, armoire, coffee tables (3), side table, console, bookshelf, three dining tables. Not hosts: chairs (their `top` piece is a seat), appliances, lamps, linen, wall cabinets. Data flag chosen over a derived rule because chairs and the sink base (tap above the top) break any height rule.

## Moving, removing, replacing the host (decision: decor is carried)
- Move: each decor piece keeps its offset from the host centre, turned by the host rot change, snapped to the nearest cell (3x3 search, nearest first) that passes Grid.check against the new world. If a piece cannot fit the whole move is refused (reason overlap, id of the piece) and nothing changes. In practice rounding always found a cell in a sweep over small hosts and all 24 rots, so the refusal path is defensive and covered only by the invariant spec.
- Remove: decor goes with the host in the same history entry; one undo restores both.
- Replace: decor re-homes onto the new item where it fits (same carry), else is removed, all in the same entry.
- Undo and redo restore whole entries, so the state stays consistent. Decor can be moved to another host with Move(surface); moving it to nil is bad_args.
- Placement keeps compact: only `surface` added (copy also now copies topSwatch, which it dropped before).

## Contracts
- Remotes Place, Move, Replace take a trailing `surface: string?`. ArgCheck.surface added (id shape), threaded through ArgCheck.place, move, replace, HouseService handlers. HouseState methods take `surface`; omitting it still type-checks, so old specs are unchanged.
- Types: `TopRect`, `MountInfo`, `CatalogItem.hostsDecor` (I touched Types.luau, outside the brief's list).
- `Grid.elevation(p, mountOf, placements)`: mountHeight for wall items, host top height for decor, else 0. `World.placementCFrame` takes an optional elevation; HouseService, BeforeView and the ghost pass it. HouseService re-poses a model when `surface` changes.
- `Grid.topOf` is public (used by PlaceMath and the bots).

## Client
PlacementController: ghost follows wall faces for wall items (`PlaceMath.wallTarget`, nearest face from any distance) and tops for decor (`PlaceMath.surfaceTarget`: host within 0.3 m, piece clamped inside the top, nearest free cell). The pointer reads the plane through the wall item's middle or the host top, not the floor (screenPoint), so touch drag, tap and mouse hover all use the same path. Wall items do not rotate or leave their wall; decor rotates in place and nudges by cells (server refuses a step off the top). Begin puts a wall item on the nearest face and decor on the first top. SelectionController rotate follows the same rules. It is a ray-to-plane approximation, not a raycast on the wall parts; judge it in Studio.

## Bots
BotPlanner places wall items against walls (the old wall candidate, now valid) and decor on random tops via `PlaceMath.surfaceTarget`; replace passes the surface. Action args unpack with a fixed count so a nil wall no longer cuts off the surface argument. Spec: over 50 seeds some bot hangs a wall item and some puts decor on a surface, every decor host exists, nothing free-standing.
Arc floor lamp arm (ledger task 12): NOT done. The footprint is the root piece rect only (`Resolved.footprint`), and the arm overhang is not in any data the overlap code reads. Fix needs a bounding-box field on Resolved (centred rect or offset rect); left for a follow-up.

## Task 4 follow-ups
- Kitchen: s15 and s16 oak wall cabinets on K_N at 1.5 m and 3.9 m (either side of the window). Living: s7 brass print over the sofa on L_N. Bath: s5 mirror_plate and s6 light_bar on B_S over the vanity, s7 brass towel bar (broken, loose) on BH_2 (the bath has no B_E; BH_2 is the bath side of the interior wall).
- Bath third required fix is the towel bar again (`towel`, target s7 part 1); the cracked floor stays as damage and surprise hint, not required. Report label `towel` added.
- ZoneCheck, TestZone and ZoneContent specs pass mountInfo; start item count is now 16 in the kitchen.

## Specs
- `tests/shared/HouseStateMounts.spec.luau` (new, 20): every rule above on the real kitchen, carry on move, turn, remove, replace and undo.
- Grid.spec: synthetic items for exact edges (touching, 1 cm, top footprint edges, turned top, vertical ranges, wall height, host validation including NaN, inf, table).
- PlaceMath.spec: wallTarget and surfaceTarget. ArgCheck.spec: surface. BotPlanner, ZoneContent, TestZone, HouseState (counts) updated.

## Concerns
- Over the 600 line guide (about 760 lines in src, 1300 total with specs); one coherent change, so not split.
- Not tried in Studio: ghost behaviour, pose heights of wall items and decor (pivot assumed at the item base centre), light bar and print placement on the real plot.
- Wall items and the vertical overlap rule go beyond "overlap only against other wall items on that span".
- Cell grid is 0.15 m, so wall items and decor sit on 15 cm steps.

## Round 2
Decision 7 amended (wall items must not overlap floor items or decor).
- Grid.check: a wall item is now checked against floor items (0 to height) and surface decor (host top to top + decor height) by footprint overlap and height-range overlap, symmetric (a floor item or decor placed under or on a host below an existing wall item is rejected when heights overlap). Wall vs wall unchanged. Rugs stay exempt. Decor and its own host never conflict by height (host top.y can sit below the host's full height, e.g. the floating vanity, so without this decor on a wall host was rejected). The unused `mountKind` helper was removed.
- The `mountOf` nil type guard was already `if mountOf then ... else nil`; kept.
- Comments in PlaceMath.wallTarget and PlacementController now say "within 3 m". PlaceMath.pickRoom is now exported.
- PlacementController.screenPoint: for wall items the plane point is clamped into the room the ghost is in; if pickRoom finds none, the floor point is used.
- Specs: Grid.spec "wall items against floor items and decor by height, both orders" (1.45 m over a 0.9 m base ok, 0.9 touching ok, 0.89 rejected, fridge rejected, vanity at 0.45 over toilet rejected, decor touching 1.10 ok and 1.09 rejected, rugs exempt, both orders). HouseStateMounts spec updated: a base cabinet under the floating vanity is now an overlap (placed at x 30 instead).
- Bots and start items: all zone, TestZone and bot specs pass unchanged, no start item moved.
- Check: SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh passes.
