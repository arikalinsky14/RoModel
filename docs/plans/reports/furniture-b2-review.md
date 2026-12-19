# furniture-b2 review: task 5 (registration)

Reviewed: `/tmp/b2.diff` (`git diff 981d137..HEAD -- src tests`), `art/out/{lounge,lamps2,benches,storage}/items.json`,
reports b2-1 to b2-5, `art/out/pieces.json`, and the consumers of the new data (Recipe.mountInfo, CounterJoin,
Ladder, Look, CatalogTabs, RoomFit, Hud swatch dots). Re-ran `lune run tests/run`: 854 passed.
`scripts/check.sh`: everything passes except selene, which cannot download the Roblox API dump in this
container (environment, not this diff). Resolved every item with Recipe and compared the union of part boxes
with its footprint: all 12 cover the mesh exactly and are centred (worst case plant stand, z -0.3098 to 0.3100
in a +-0.31 box).

## Spec verdict: met except one decision

| Brief item | Verdict |
|---|---|
| New `PiecesB2.luau` and `CatalogB2.luau`, one append each in `Pieces.luau` / `Catalog.luau` | met (local + `table.move`, after b1, before `byId`) |
| Pieces sizes and slots from items.json | met: all 33 match size and slot; all in regenerated `pieces.json` (228 pieces, 104 items, nothing lost) |
| Recipe offsets from items.json, shifted to centre | met: tripod -0.0325 z, bar cart -0.024 z, others as exported |
| Footprints cover the whole mesh and are centred; backs flush | met (wardrobe back at +0.30, shelf and scroll backs at the footprint edge) |
| Walls 2.4 m: mountHeight + height <= 2.4 | met: scroll 1.09 + 1.30 = 2.39, shelf 1.40 + 0.58 = 1.98 |
| Swatch names two words at most | met (spec asserts) |
| Matte blacks on wood slots use SmoothPlastic | met (`flat(BLACK)` everywhere a black lands on wood) |
| No art/common edits; local slots | met (`leaf` already existed in the shared plants; soil reuses `knob`) |
| b1 D4: categories inside the union | met (see finding 2 on the dining bench choice) |
| b1 D5: two to four swatches per item | **not met**: wardrobe, wall shelf and plant stand have 5, and the spec was widened to `<= 5` to pass |
| b1 D6: < 3,000 tris, <= 6 parts | met: max 4 parts (bar cart, plant stand), max 1,432 tris (plant stand) |
| Barrel chair, daybed: materials, sizes, linen bolsters | met |
| Tripod lamp ~1.6 tall, linen shade, `light` | met (1.6; light same as b1 lantern) |
| Mushroom lamp surface mount like the table lamp | met (the existing table lamp has no `light` either) |
| Scroll wall mount, print in paint slot | met |
| Benches sizes; console `hostsDecor` | met (console top 1.1 x 0.35 at 0.80 via root fallback) |
| Bar cart two tiers, wheels, metal frame, glass/wood trays | met; `hostsDecor` on the cart was not asked for (finding 8) |
| Wardrobe, wall shelf, plant stand sizes and parts | met |
| Price tiers | met: all 12 land in the brief's tier (spec asserts per item) |
| Spec checks pieces.json, not just Pieces.byId (b1 finding 5) | met |

## Quality and safety

1. Server authority: no server, client or remote code changed. Placement goes through the existing
   `HouseService` / `Grid` path reading `Recipe.footprintOf` and `mountInfo`; prices are shared data. Nothing a
   client can fake.
2. Replication: nothing touched.
3. Hard rules: no multipliers, no UI strings beyond item and swatch names (all <= 2 words), triangle and part
   caps hold, nothing sold for Robux. Load speed 3 footprints are correct for all 12 items.
4. Luau: `--!strict` in all three new files, luau-lsp clean, no connections. Spec guards the nil item with `continue`.
5. Readability: clear helpers and comments; nits below.

### Findings

1. **must-fix** `src/shared/furniture/CatalogB2.luau:249-255, 267-273, 286-292` and
   `tests/shared/FurnitureB2.spec.luau:57`. b1 Decision 5 (which the b2 brief says still holds) caps swatches
   at four; wardrobe, wall shelf and plant stand ship five, and the spec was loosened to `<= 5` so it passes.
   No other sold item in the catalog has five. Fix: drop one swatch from each of the three (for example the
   wardrobe "Walnut", shelf "White", stand "White") and restore `<= 4` in the spec.
2. **should-fix** `CatalogB2.luau:177` `bench_dining` is `category = "living"`. A `dining` category and drawer
   tab exist and hold the dining tables and chairs; RoomFit and the bot planner also match by category, so
   the bench never lands in the dining room. Fix: `category = "dining"`.
3. **should-fix** `CatalogB2.luau:286-292` (and :103-108, :120-125). The drawer dot colour is
   `fin.paint or fin.wood or fin.metal ...` (`src/client/ui/Hud.luau:755`). Plant stand dots show the pot
   paint, so "Walnut" and "Sage" are the same #EFEBE3 dot and no dot matches its wood name. Barrel chair and
   daybed have no paint, so their dots show the leg wood: Cream and Olive are both walnut, Rust and Charcoal
   both oak. Fix: give every stand swatch a distinct pot colour (data only); for the lounge items either add
   `fin.fabric` after `fin.paint` in Hud.luau:755 (one shared line, controller call) or accept that the
   thumbnail is the only cue.
4. **nit** `src/shared/furniture/PiecesB2.luau:20` `lg_barrel_shell` is kind `body`, the appliance kind: no
   Ladder tier covers it (not clean, refinish or reface), so a reupholstered barrel chair would recolour the
   cushion and keep the old shell. Fix: kind `frame`, like b1 `curved_sofa_body`. (Latent while the chair is
   not in a start house.)
5. **nit** `CatalogB2.luau:114` the daybed footprint equals its root frame (2.14 x 1.06), so it is redundant,
   and the task 5 report says every explicit footprint exists because the root is smaller. Fix: drop it, or
   keep it and correct the report line.
6. **nit** `tests/shared/FurnitureB2.spec.luau:72` the footprint check allows 0.02 m slack per side; every
   item is exact, and 0.02 would hide a b1-style overhang. Fix: `+ 1e-3`.
7. **nit** `CatalogB2.luau:235` the cart "Black oak" frame uses `flat(BLACK)` (SmoothPlastic) on the metal
   slot, while every other black metal in b1 and b2 (`woodMetal`, `wardrobeSwatch`) is `Metal`. Fix: pick one
   convention; `fin(BLACK, "Metal")` matches the rest.
8. **nit** `CatalogB2.luau:225` `hostsDecor` on the bar cart is beyond the brief (only the console was
   listed). It is sensible (glass tier is kind `top`, rect 0.68 x 0.36 at y 0.72, family `benches` is not in
   CounterJoin's TOP_FAMILIES, no topSwatches so Look ignores it). Fix: none needed; record it in the plan so
   the Studio check covers decor on the cart.

### Notes for the controller (outside this diff)

- `CatalogTabs.ORDER` (`src/shared/ui/CatalogTabs.luau:15`) has no `bedroom` tab, so the daybed, bed bench
  and wardrobe (and b1's platform bed, nightstand and desk) never appear in the drawer. That follows b1
  Decision 4 and predates this task, but six sold items are now unreachable; worth a follow-up task (or a
  bedroom-themed house) before the render sheet goes to Ari.
- The `pieces.json` churn (+3,570 / -1,609) also carries b1 round-2 fixes that were never dumped
  (platform-bed shift, matte black material). Old ids are all still present.
- selene needs network for the API dump; rerun `scripts/check.sh` where it can fetch it.

## Verdict

CHANGES. Must-fix: 1 (five swatches on wardrobe, wall shelf, plant stand vs the four-swatch decision, plus the
loosened spec). Findings 2 and 3 are one-line data fixes and worth doing in the same pass.
