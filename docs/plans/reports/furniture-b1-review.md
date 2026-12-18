# furniture-b1 review: task 6 (registration) and the hood fix (71b40ff)

Reviewed: `git diff 188cc82..HEAD -- src tests`, `art/out/<family>/items.json`, `art/common/kit.py`,
`art/out/pieces.json`, reports 1 to 6, the price bands in `ui-research/model-inspiration.md`.
Re-ran `lune run tests/run`: 852 passed.

## Spec verdict: met, with one partial

| Brief item | Verdict |
|---|---|
| D3 pieces in `PiecesB1.luau`, items in `CatalogB1.luau`, one line each in `Pieces.luau` / `Catalog.luau` | met (append sits after every post-processing loop, before `byId`) |
| D4 categories inside the union, per the mapping | met (all 14) |
| D5 modern swatch names, 2 to 4 per item | met (spec asserts the count) |
| D6 caps: <3,000 tris, <=6 parts, one slot per surface | met. Max 5 parts (bed). Bed 200+416+1192+2x108 = 2024 tris, credenza 2400, rest lower |
| Pieces sizes and recipe offsets from items.json | met: all 28 sizes and every `at` match items.json (mirror deliberately shifted, see below) |
| Bed reuses `bed_bedding_queen` and two `bed_pillow` at the existing bed's offsets | met |
| `light` on the lantern | met (same values as `flush_brass`; no consumer reads `light` yet) |
| `mount`/`mountHeight` on the hood and gallery | met: hood wall at 1.65 (with 71b40ff, 1.65 + 0.75 = 2.4 wall), gallery wall at 1.25 |
| `hostsDecor` on island, desk, nightstand, credenza | met. Island top is kind `top` (decor rect 1.3 x 1.05 at 0.90); family `island` is not in CounterJoin's TOP_FAMILIES, so it never joins a counter run (correct) |
| Prices inside the inspiration-list tiers | met: all 14 match the $/$$/$$$ column of the list |
| Specs: every item resolves, part cap, pieces exist in `art/out/pieces.json` | partial: the spec checks `Pieces.byId`, not `pieces.json`. I checked by hand that all 30 pieces are in the regenerated file (195 pieces, 92 items) |
| `lune run art/tools/dump_pieces` | met |
| Hood fix (controller) | met: brief asked ~1.0 m tall, which cannot hang at 1.65 under a 2.4 m wall; 0.75 m keeps the 1.65 bottom. Reasonable deviation, recorded in the commit |

## Quality and safety

1. Server authority: no server or client code changed. New items go through the existing
   server path (`HouseService` reads `Recipe.footprintOf`, `Grid` checks overlap and wall height).
   Prices come from shared pieces data. Nothing to fake.
2. Replication: no remotes touched.
3. Hard rules: no multipliers, no UI text added, part and triangle caps hold, prices are budget
   dollars (nothing sold for Robux, rule 7 fine). But footprints are the server's overlap box
   (load speed 3), and two of them do not cover the mesh (findings 1, 2).
4. Luau: strict everywhere, types correct, no connections.
5. Readability: fine overall; nits below.

### Findings

1. **must-fix** `src/shared/furniture/CatalogB1.luau:222-225` (spa_tub). Mesh bounds are x -0.85
   to 1.024 (filler at the +x end). The centred 1.874 footprint is -0.937 to 0.937, so the filler
   pokes 0.087 m past the server's box and can sit inside a vanity, toilet or wall beside it.
   Fix: shift both parts by -0.0868 in x (body x -0.0868, filler x 0.7824), as you did for the mirror.
   The task 6 report only mentions the slack on -x, not the overhang on +x.
2. **should-fix** `CatalogB1.luau:109-116` (bed_platform_queen). Bounds z -1.04 to 1.13, footprint
   +-1.085, so the headboard sits 0.045 m outside the box at the back (into the wall when snapped).
   The old queen bed lines its head up with the footprint exactly. Fix: subtract 0.045 from every
   part's z (frame -0.035, headboard 1.0395, bedding -0.0475, pillows 0.785).
3. **should-fix** `CatalogB1.luau:248-262` (lamp_lantern_floor). Footprint comes from the 0.34 stand;
   the 0.467 x 0.46 shade overhangs it by about 0.06 m on each side. Fix: add `footprint = { x = 0.467, z = 0.46 }`.
   (`floor_lamp_brass` has the same pattern at 0.05 m, so not must-fix.)
4. **should-fix** `CatalogB1.luau:228-230, 305-307`. The tub and credenza swatch names have 3 or 4
   words ("White oak and black"). They are the only ones in the catalog over two words, and they
   render in the 18 px `SwatchName` label (`src/client/ui/Hud.luau:694-705`). Fix: two words,
   for example "Brass trim", "Black trim", "Oak black".
5. **should-fix** `tests/shared/FurnitureB1.spec.luau:43-56`. The brief asks the spec to check that
   the pieces exist in `art/out/pieces.json`; it checks `Pieces.byId`. Fix: read pieces.json with
   `@lune/fs` and `@lune/serde` and assert every new piece id is listed (catches a forgotten dump).
6. **should-fix** `docs/plans/reports/furniture-b1-6.md` "Hood mountHeight is 1.4" is stale after
   71b40ff (now 1.65, hood 0.75). Fix: update the note so task 8 is not misled.
7. **nit** `CatalogB1.luau:22-24` `woodFin` turns only the exact `BLACK` hex into SmoothPlastic, so
   the stool "Matte black" (#26262A) and the gallery "Matte black" (#1F1F20) get Wood. Fix: pass the
   material explicitly, or use `BLACK` for those swatches.
8. **nit** `CatalogB1.luau:48` `islandSwatch` picks Granite by comparing the stone hex. Fix: take the
   material as a parameter like `paintMat`.
9. **nit** `CatalogB1.luau:178-183` island pulls reach z -0.547 against a footprint edge of -0.536
   (0.011 m out); nightstand pull 0.018 m out at :128-131; hood cap 0.0025 m at the back. Fix: ignore
   or shift by the half difference; not visible.
10. **nit** `Catalog.luau:1419`, `Pieces.luau:505` call `require` twice in one line. Fix:
    `local b1 = require("./CatalogB1")` then `table.move(b1, 1, #b1, #items + 1, items)`.
11. **nit** `FurnitureB1.spec.luau:46` `t.ok(item ~= nil)` then indexes `item`, so a missing id crashes
    the spec with an index error. Fix: `continue` when nil. Also assert hostsDecor on desk, nightstand,
    credenza and gallery `mountHeight`.
12. **nit** palette drift from the inspiration list: pouf uses rust and olive where the list says
    terracotta and sage; the gallery has no white. Ari's taste check in task 8 can settle it.
13. **note** prices follow the list's placeholder bands, but several decor pieces land far above the
    items they sit next to (lantern 850 vs arc lamp 220, arch mirror 1,000 vs round mirror 200). This is
    a tuning point for later, not a defect in this task.

Checked and fine: the mirror -0.2613 z shift (frame +-0.281, glass just behind the frame face);
shower frame and glass inside the 1.2 x 0.9 tray, top 2.18; sofa seat inside the body, seat top 0.47;
stool seat top 0.654; credenza legs overlap the case by 0.01; gallery prints sit inside the frame
depth; every swatch covers every slot its pieces use and only uses allowed materials;
`materialId = "porcelain"` exists in Materials; new piece kinds do not trigger fronts
(`hasFronts`) or counter joins.

## Verdict

CHANGES. Must-fix: 1 (tub footprint vs filler). Findings 2 and 3 are the same class of bug,
and fixing them with 1 is cheap.
