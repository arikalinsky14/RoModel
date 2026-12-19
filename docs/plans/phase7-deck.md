# Deck as a placeable room (patio items in the shop)

Asked by Ari 2026-12-19 02:25 UTC (approved plan via the coordinator). Branch claude/project-thread-88zi52 (PR 13).
The deck already exists as an exterior footprint (`House1994Shell.lot.deck`: x = 30 cells, z = H, 8.4 x 3.0 m,
behind the dining room, reached by the 1.8 m sliding glass door in `ex_n_dining`). The patio pieces are built and
uploaded (`PiecesB4.luau`, family "patio": chair frame + cushions, fire pit body + ring + flame, side table) but no
catalog item uses them yet.

## Decisions

1. **The deck is a room.** Room id and seed `deck`, category `deck` (new Category value), `outdoor = true` on the seed.
   Its cells come from the deck rect, so placement, floors, cutaway and save data use the same cell maths as indoors.
   Task 1 picks how: grow the house grid north by the deck depth (20 cells) and bound the deck with runs that are
   never drawn as walls (kind "rail"), or give outdoor rooms their own cell rect. Choose the smaller change and say
   why in the report; nothing else may change for existing rooms (same cell keys, same room ids, same start data).
   Round 2 decision: the deck rect keeps the lot footprint (25.2 m2); task 2 insets its house-side edge by
   wallThickness for placement.
2. **No walls, no ceiling.** The deck edge is a low railing (0.9 m, drawn from a shared piece or plain parts at the
   same cost as a stub), never cut, never paintable, no wall mounts, not removable. The house wall on the deck side
   stays an exterior wall (fixed). No ceiling piece over the deck. No wall edit tools can target deck edges.
3. **Floor.** The deck floor is one floor piece `floor_deck`, material `deck_boards`, start condition worn
   (weathered grey colour). Ladder: keep, clean, restain (deck stain colours from the palette), replace boards. Replace
   offers deck materials only (deck_boards in two or three tones); hidden hardwood never applies.
4. **Scope.** The deck joins the kitchen scope: seeds `kitchen`, `dining`, `deck`. Add fix `{ id = "deck",
   target = "floor_deck", icon = "floor" }` and raise the kitchen reference by the deck's share (about +1,000; state
   the number and why). Other scopes see the deck as off-limits context, like any out-of-scope room.
5. **Outdoor items.** `CatalogItem.outdoor: ("only" | "also")?`. Patio items are `"only"`: placeable on outdoor rooms
   only. Existing potted plants (floor plants) get `"also"`. An outdoor room accepts only items with `outdoor` set.
   The server enforces both (hard rule 1), with specs.
6. **Catalog.** Three items from the patio pieces: patio chair (frame + cushions), fire pit (body + ring + flame),
   side table. Prices from piece prices, same tier rule as CatalogB4. A "Patio" tab appears only when the round's
   scope has an outdoor room. Swatches like the other batch items.
7. **Fire pit light.** The flame counts as a light item (warm orange point light, short range) under the existing
   LightController cap of 8.
8. **Bots.** In kitchen rounds a bot places 0 to 2 patio items on the deck (seeded like the rest of BotPlanner),
   never more than fits; voter terms unchanged.
9. **Eye mode and tour.** Eye mode works on the deck (sky above, no ceiling). TourPath may route through the sliding
   door onto the deck when the deck was changed; it treats the deck like any other in-scope room.
10. **Start state.** No start items on the deck. Surprises are unchanged.

## Tasks

| # | Title | Owner | Review |
|---|---|---|---|
| 1 | Contracts + house data: Category `deck`, seed `outdoor`, deck cells and room, rail runs, `floor_deck` surface, kitchen scope + fix, `CatalogItem.outdoor`, specs (room build gives `deck` with the expected cells; no existing room or cell key changes; HouseCheck passes) | luau-implementer | reviewer |
| 2 | Server rules + catalog: outdoor placement rules in Grid/placement checks (reject indoor items on deck, deck-only items indoors, NaN/inf as usual), three patio catalog items, deck floor ladder, bots, specs | luau-implementer | reviewer |
| 3 | Client: build railing and deck floor piece in HouseBuilder, placement ghost on the deck, Patio tab, no ceiling/wall tools on deck edges, fire pit light, eye mode and tour on the deck | luau-implementer | reviewer |
| 4 | Engine tests updated (python3 scripts/engine_test.py) | main | none |
| 5 | Studio pass on Ari's PC (Sonnet Remote Control): place each patio item, rejections, floor ladder, eye mode and tour on the deck, frame time | Sonnet RC | Opus reads report |

Reports: docs/plans/reports/phase7-deck-<n>.md. Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.

## Ledger

| Task | Status | Base | Commit |
|---|---|---|---|
| 1 | done (round 1 b744d4c, round 2 see report) | 082f757 | b744d4c |
| 2 | done (see report phase7-deck-2) | 2fca1ae | see git log |
| 3 | done (see reports phase7-deck-3, phase7-deck-3r) | 4e23454 | see git log |
| 4 | todo | | |
| 5 | todo | | |

Notes:
- Tasks 2 and 3 must land before any kitchen playtest: until then the deck floor ladder and the `floor_deck` build do not exist, so the kitchen scope lists a fix and a surface nobody can finish or see built.
- Decision 1 addendum (Opus, round 2): the deck rect stays as is (30 to 85 by 57 to 76, matching the lot, 25.2 m2). Task 2 insets the house-side edge by wallThickness for placement.
- Task 2 done: outdoor rooms take only items with `CatalogItem.outdoor`; bots place 0 to 2 patio items. The tour focus and wall adds still ignore the deck (task 3 for the tour).
- Task 3 round 2 (review fixes): WallEdits and DeckRenovated Room attributes set at attach, tour walks the deck after a floor-only renovation, the sliding door slab is taken out locally during the walk, engine spec scoped for outdoor rooms (140 passed), rail has 3 columns, fire pit pieces do not shadow their light, results show "Missed: Hardwood".
- Task 3 done: deck floor and rail built, tour routes through the sliding door when an item stands on the deck, Patio tab, deck ladder on the client, fire pit light with shadows. Deck placement is inset by the rail on three sides (Units.DECK_RAIL). Patio buys count toward the bots' bought limit (accepted).
