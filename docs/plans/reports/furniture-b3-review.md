# furniture-b3 review: task 5 (registration)

Reviewed: `/tmp/b3.diff` (`git diff f3d2b66..HEAD -- src tests`), `art/out/{sofa2,beds2,cabinets2,smalls}/items.json`,
reports b3-1 to b3-5, `art/smalls/pieces.py` (tank geometry), `art/out/pieces.json`, and the consumers of the new
data (Recipe.validate and mountInfo, Look.item and slotFinish, Ladder covers and upholstered, Hud swatch dots,
OptionPicker reupholster swatch, Assembler.styleParts, CatalogTabs). Re-ran `lune run tests/run`: 856 passed.
`SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh`: all checks pass.

A script compared every registered piece and recipe with items.json: all 45 sizes match to 1e-4, every `at`
matches, and the only slot differences are the three deliberate remaps (ub_frame velvet to fabric, sm_tank_water
water to glass, sm_tank_gravel rock to stone). The union of part boxes equals the footprint on every item (exact,
centred). `pieces.json` lost nothing (228 to 273 pieces); the one changed old entry is `lg_barrel_shell` kind
body to frame, the b2 round-2 fix that had not been dumped.

## Spec verdict: met, except the fish tank reads as a solid box

| Brief item | Verdict |
|---|---|
| New `PiecesB3.luau` and `CatalogB3.luau`, one append each | met (local + `table.move` after b2, before `byId`; no double `require`) |
| Sizes, slots and offsets from items.json | met (remaps above are the controller's call; see findings 2 and 3) |
| Footprints cover the mesh and are centred; bed heads flush | met (all 15 exact) |
| b2 lessons: walls 2.4 m | met: hooks 1.6 + 0.158 = 1.758, plates 1.3 + 0.435 = 1.735 |
| Swatch counts 2 to 4, names two words at most | met (spec asserts) |
| Matte blacks SmoothPlastic on wood slots, black metal Metal | met |
| Smooth curves and subtle detail | art stage, not in this diff; art reports say smooth 40 to 50 on round pieces |
| sofa2: L sectional 2.6 x 1.9, chaise left, body and cushions separate, wood legs; Y-back chair, fabric seat, wood frame | met (generic Y splat, not a copy of a known chair) |
| beds2: upholstered, canopy, kids twin; reuse bedding and pillows at the existing offsets | met (existing offsets plus the centring shift: -0.0525, -0.0125, -0.0275) |
| cabinets2: hutch 1.0 x 0.45 x 2.0 paint, glass, metal | met |
| Pedestal sink, porcelain basin, metal tap | met (`materialId = "porcelain"`) |
| Media wall: console 1.8 wide, depth 0.45, top at most 2.2, floor | met (top 2.10, spec asserts) |
| Office chair, fabric plus metal | met |
| smalls: shoe bench 0.9 x 0.35 x 0.45, hooks wall 0.8 (0.82), vases surface, plates wall one paint piece, hamper with lid floor | met |
| Fish tank: surface, glass box with water tint, gravel and plants, cosmetic | **not met in game**: glass and water are opaque, so gravel, plants and fish are hidden (finding 1) |
| Price tiers | met: all 15 land in the brief's tier (spec asserts per item) |
| Not in this batch (throw, curtains, etc.) | met (none added) |

## Quality and safety

1. Server authority: data only. Placement still runs through `HouseService` / `Grid` with `Recipe.footprintOf` and
   `mountInfo`; prices come from shared piece data. Nothing a client can fake.
2. Replication: no remotes or replicated state touched.
3. Hard rules: no multipliers, no UI text beyond item and swatch names, parts at most 6 (tank exactly 6), item
   triangles under 3,000 (max canopy bed 2,632), budget dollars only (rule 7), no recognisable designs (rule 8).
   Load speed: the tank spends 3 of its 6 MeshParts (600 tris) on pieces nobody can see (finding 1).
4. Luau: `--!strict` in all three new files, luau-lsp clean, no connections. Second spec test indexes
   `Catalog.byId[id]` without a nil guard (finding 9).
5. Readability: clear helpers. The phantom `paint` finish for the drawer dot is documented in the header.

### Findings

1. **must-fix** `src/shared/furniture/CatalogB3.luau:367-385`, `PiecesB3.luau:66-71`. `Finish` has no
   transparency and `Assembler.styleParts` never sets it, so `sm_tank_glass` (four panes, top open) and
   `sm_tank_water` (a closed box from y 0.044 to 0.25) render opaque. Plants (top 0.22) and fish (y 0.13 to 0.21)
   sit inside the water box and gravel inside the panes, so the item reads as a teal brick in a frame. The art
   report flagged this ("glass and water slots meant for transparency in code"); the task 5 report only notes it.
   Fix (controller picks one): add optional `transparency: number?` to `Types.Finish`, carry it through
   `Look.PartLook` and set `p.Transparency = finish.transparency or 0` in `Assembler.styleParts` when not ghost
   (Recipe.validate checks 0 to 1; this also fixes shower, hutch and mirror glass), then give the tank glass about
   0.7 and water about 0.4; or hold `fish_tank` out of CatalogB3 until that lands.
2. **should-fix** `PiecesB3.luau:29`, `CatalogB3.luau:161-163` (controller concern a). With `ub_frame` on
   `fabric`, the bedding takes the headboard colour, and reupholstering (reface covers cushion kinds only, and
   the OptionPicker shows `finishes.fabric`) recolours the bedding while the headboard stays, so the picker colour
   and the result disagree. Cleanest slot: keep the art's own key, `velvet`. Slot keys are free strings:
   Recipe.validate only needs a finish per used slot, Look and Ladder ignore unknown keys, Hud never reads it.
   Do not use `paint` with a Fabric material: a repaint recolours every `paint` part with a wall colour and a
   refinish swaps `paint` to `Palette.itemFinishes[*].paint` (SmoothPlastic), turning velvet into painted
   plastic. Fix: slot `"velvet"`, swatches `velvet = fabric(cloth)`, `fabric` = a bedding colour (as the other
   beds do), keep `paint = fabric(cloth)` for the dot. No mesh re-export (slot is registry data); re-run the dump.
3. **should-fix** `PiecesB3.luau:66-71`, `CatalogB3.luau:97-112` (controller concern b, and the tank's dot).
   Water shares `glass`, so it cannot be tinted apart. Fix with finding 1: slot `"water"` for `sm_tank_water`
   (free key, untouched by Look, Ladder and Hud). Same pass: the dot shows `paint` = fish (orange vs yellow) on
   swatches named "Black frame" and "White frame", and repaint/refinish recolour the fish (paint) and gravel
   (stone). Move the fish to `"accent"`, the frame to `"metal"` (keep the flat finish), and the gravel to
   `"rock"`; the dot then falls to `metal` = frame colour, matching the names.
4. **should-fix** `PiecesB3.luau:55`, `CatalogB3.luau:295-297` (controller concern c). The dot is
   `fin.paint or fin.wood ...` (`src/client/ui/Hud.luau:755`), so the shoe bench dot shows the 22 mm shelf
   under the slats: "Pine white" shows white, "Black oak" shows oak tan on a mostly black bench. A phantom `paint`
   cannot help because the shelf really uses `paint`. Fix: shelf slot `"trim"` (existing key, outside the dot
   chain), swatches `trim = flat(...)` instead of `paint`; the dot then shows the wood (pine, walnut, black), which
   matches each name's first word. A repaint then leaves the shelf as the accent, which is fine.
5. **should-fix** `CatalogB3.luau:245-246`. "White brass" and "White chrome" both give `paint = #F4F2EC`, so two
   identical dots; dropping `paint` would leave both chromes equal instead. Fix: give the three swatches three
   bodies, for example White brass, Sage chrome (#A9B8A0), Black chrome.
6. **should-fix** `CatalogB3.luau:263-265`. Media wall dots show console paint #E8DEC8 and #EFEBE3, nearly the same,
   while the names describe the panel wood. Fix: pick console colours that differ clearly and fit the name (for
   example a walnut-toned or sage console on "Walnut"), or rename the swatches after the console.
7. **nit** `CatalogB3.luau:284-288`. `hostsDecor` on the shoe bench is beyond the brief (art note said optional).
   Reasonable (top at 0.45 via the footprint fallback); record it so the Studio check places decor on the slats.
8. **nit** `CatalogB3.luau:6`. Header says fabric-led items add `paint`; the sink also adds `paint` equal to the
   porcelain. Fix: "(or the porcelain colour on the sink)".
9. **nit** `tests/shared/FurnitureB3.spec.luau:101-110`. The slot-coverage loop repeats what `Recipe.validate`
   already asserts (missing slot) in test 1, and indexes `item.swatches` with no nil guard. Fix: drop the loop,
   or guard `if item == nil then continue end`.

### Notes for the controller (outside this diff)

- `CatalogTabs.ORDER` still has no `bedroom` tab: the three new beds and the office chair join the six b1/b2
  bedroom items that never show in the drawer. Ten sold items are unreachable; a follow-up task should add the
  tab before the render sheet goes to Ari.
- After findings 2 to 4, re-run `lune run art/tools/dump_pieces` so `pieces.json` slots match. Slots are registry
  data, so the pending upload needs no re-export.
- The Studio check for b3 should cover decor on the shoe bench and, if finding 1 adds transparency, the tank,
  hutch, shower and mirror glass on a phone-level quality setting.

## Verdict

CHANGES. Must-fix: 1 (fish tank glass and water render opaque and hide gravel, plants and fish; add Finish
transparency or hold the item). Findings 2 to 6 are data-only slot and colour fixes that answer the controller's
concerns a to c and are worth doing in the same pass.
