# Furniture b4 review

Scope: `git diff 3942eb9..HEAD -- src tests` (commits e65aa4c, 789158b, 1f338e4, c25846e) against
docs/plans/furniture-b4.md. `bash scripts/check.sh` (cloud selene config): ALL CHECKS PASSED, 874 specs.
Extra probes (Lune, not committed): every House1994 exterior window, decor over every grid cell around
each host at rot 0/6/12/18 and wall-backed, curtains against wall-backed floor items.

## Spec verdict: partly met

| Brief item | Verdict |
| --- | --- |
| 1. `decorTop` on CatalogItem, used by `Recipe.mountInfo` before the top-piece rule, implies hostsDecor | Met (Recipe.luau:392-396, Types.luau:73) |
| 1. Set on every sofa, sectional, curved sofa, daybed, all beds | Data met (12 items, nothing missed). Behaviour **not met**: the throw cannot be placed on sofa_track or loveseat_track at all, or on sofa_curved when it is backed to a wall (see M1) |
| 1. Throws and pillows are ordinary `surface` items, no Grid change | Met. Pillow pair fits no sofa; implementer flagged this (S3) |
| 2. `window = true` wall item, exterior wall only, centred within 0.08 m, width >= window + 0.2 | Met (Grid.luau:479-501, 677-684). All 11 House1994 windows take a curtain through the client snap plus Grid.check, on S, N, E and W walls, half-cell windows included |
| 2. Exempt from its own window only; other openings still block | Met (Grid.luau:527-531). Doors, a second window and plain wall items are still blocked |
| 2. One branch in `blockingOpenings`, one check in `Grid.check`, client snap in the wall helper | Met (PlaceMath.wallTarget plus snapToWindow; both controller call sites and blockingWalls pass the flag) |
| 2. Specs: off-window, too narrow, centred, other openings | Met (tests/shared/Curtains.spec.luau). No spec yet for the 0.08 tolerance (S2) |
| 2. Floor-length: mountHeight 0.02, height about 2.3 | Met (0.02 + 2.272 <= 2.4) |
| 3. Bookcase 2.35 m and fireplace as ordinary floor items, no code change | Met |
| 4. Patio pieces built and uploaded, not in the catalog | Met (6 pieces in PiecesB4 and PieceAssets; the spec asserts that no patio item exists) |
| Art: tris < 3,000 per item, <= 6 parts | Met (max curtains_240 2,836; max 4 parts; triangle check passes) |

## Quality and safety

### 1. Server authority: OK
- Server paths (HouseState.luau:858, 914, 1153; HouseCheck; WallEdit) call `Grid.check` with
  `Recipe.mountInfo`. So `window` and `decorTop` come from the server catalog, never from the client.
  The client snap only moves the ghost. A forged cell off the window, a curtain on an interior or virtual run face
  (no openings, so `windowAt` returns nil), a `face` on an exterior wall, or a swap to a narrower curtain is refused (`bad_args`).
- The exemption needs `info.window` from the catalog, so a non-curtain wall item cannot claim it.
- With `window` nil, `blockingOpenings` and `Grid.check` work exactly as before (`own` is nil, so
  `o == own` is never true). The ceiling, floor and doorway branches are untouched.

### 2. Replication: no change (no new remotes or state).

### 3. CLAUDE.md hard rules: OK. No UI text, no input changes, triangles within limits. Fireplace
flame uses SmoothPlastic on its own `glow` slot, not Neon.

### Findings

| # | Where | Severity | Finding | Fix |
| --- | --- | --- | --- | --- |
| M1 | src/shared/furniture/Catalog.luau:606, 622; CatalogB1.luau:151; CatalogB4.luau:88 | must-fix | The 0.35 m throw on a 0.45 m seat leaves +-0.05 m of slack. That is under half a grid step (0.075), and the seat centre (cz -0.235) sits 0.065 m off the grid phase. So **0 cells** take the throw on sofa_track and loveseat_track at rot 0/6/12/18, free or wall-backed. sofa_curved (sz 0.47) gives 0 cells when wall-backed. Only a 45 degree host happens to work | Make every host's `sz` (and `sx`) at least the decor's size + 0.15. Either deepen the seat rects as far as the art allows, or shrink the throw footprint z to <= 0.30 |
| M1b | tests/shared/DecorTop.spec.luau:46, 52-63 | must-fix (with M1) | "holds a throw" compares sizes only, so it passed on unplaceable hosts. It also claims the daybed holds the pillow pair, but the pair fits only turned 90 degrees (slack 0.002 m) | Test real placement: for each host at rot 0/6/12/18 and wall-backed, at least one integer cell must pass `Grid.check` for each decor the host claims |
| S1 | src/shared/placement/Grid.luau:750-758 (behaviour) | should-fix (controller decision) | A floor-length curtain is a wall item, 0.02 to 2.32 m tall and 0.08 m deep. So it overlaps every wall-backed floor item under the window, by height: sofa_track, daybed, bench_bed_end, console_media and cab_base90_shaker all return `overlap`. Curtains and a sofa under a window cannot coexist | Decide in the brief: shallower curtain depth, a curtain-only allowance against floor items, or accept and document |
| S2 | tests/shared/Curtains.spec.luau | should-fix | The tolerance went from 0.01 to 0.08 (1f338e4) with no spec. There is also no vertical-wall case and no interior-wall case | Add three specs: a window at a half cell (0.075 off) is accepted, a curtain on an x=const wall is accepted, and a curtain on an `interior = true` wall with a window is refused. Or loop over every House1994 exterior window through wallTarget and Grid.check |
| S3 | src/shared/furniture/CatalogB4.luau:97 | should-fix (decision) | throw_pillow_pair (0.552 x 0.686) fits no sofa, curved sofa or loveseat. The brief's "decor on sofas" mostly means pillows | Ari decides: a single pillow item, a narrower pair, or pillows on beds only |
| S4 | docs/plans/reports/furniture-b4-4.md:14, 27 | should-fix | Still says WINDOW_TOL is 0.01 and that half-cell windows cannot take curtains. Both are stale after 1f338e4 | Update to 0.08 and drop the concern |
| N1 | src/shared/placement/PlaceMath.luau:329-370 | nit | Repeats Grid's along math. The wall lookup loop has no `break`. Uses 1e-6 where Grid uses EPS | Export `Grid.alongOf` (or reuse `windowAt`'s maths), `break` on match, share the epsilon |
| N2 | src/shared/placement/Grid.luau:526 | nit (Phase 5/6 scope) | The `alongOf` refactor rewrites the existing along lines in `blockingOpenings`. Behaviour is identical, but it is beyond the one branch the brief allowed | Tell the Phase 5/6 thread, or keep the inline maths |
| N3 | tests/shared/Curtains.spec.luau:148 | nit | `Recipe.validate(...) ~= nil` is always true | Drop it or use `t.eq(..., {})` |
| N4 | tests/shared/DecorTop.spec.luau:65 | nit | The test named "decorTop overrides the top piece rule" never sets both `hostsDecor` and `decorTop` | Give coffee_oak a `decorTop` and assert `info.top` equals it rather than the top piece |
| N5 | src/shared/Types.luau:73 | nit | `decorTop` reuses `TopRect`, whose comment says y includes mountHeight. For decorTop, y is above the base | Add a `DecorRect` alias, or note the difference on the field |
| N6 | src/shared/furniture/PiecesB4.luau:41 | nit | `pt_pit_flame` uses the slot `linen`, but the fireplace flame uses `glow` | Align when the patio is registered |
| N7 | src/shared/furniture/CatalogB4.luau:348 | nit (follow-up) | The fireplace mantel shelf is not a decor host. The fireplace `light` is inert until a light renderer exists | Consider a `decorTop` on the mantel next batch |

### Readability: good. Comments explain the rules, the specs are named for behaviour, and the batch files follow the B3 pattern.

## Verdict

CHANGES. Must-fix: M1 (throws unplaceable on sofa_track, loveseat_track and wall-backed sofa_curved)
and M1b (a placement-level decorTop spec that would have caught it, including the daybed pillow claim).
