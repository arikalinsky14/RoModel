# Phase 7 deck task 5: Studio pass

Run together with phase 6 task 14d (same session and setup, see `phase6-14d.md`). Commit `fa4bb91`, phone emulator, kitchen rounds. No game code changed.

## Summary

| # | Check | Result |
|---|---|---|
| 9 | Patio tab | Shows in a kitchen round; living and bath not checked |
| 10 | Placement and refusals | Server rules pass; ghost colour and rail clipping not seen |
| 11 | Deck floor ladder | Deck options only; prices not read |
| 12 | Fire pit light | On and warm by data; leak through the wall not seen |
| 13 | Eye mode on the deck | Not done |
| 14 | Tour walks onto the deck | **Fail** |
| 15 | Bots place patio items | None seen (inconclusive) |
| 16 | Frame time with the deck | Fine except one 43 ms cut |

## 9. Patio tab

The category list is one horizontal row on the phone layout; Patio is reached by scrolling and sits before Structure (`01`). I did not see a 3 column layout there. Items: Patio chair $650, Fire pit $1,000, Side table $300 (`02`).

## 10. Placement

- Patio chair placed through the UI (tab, card, card again, check button, `03`); it landed mid deck.
- Through the `Place` remote: fire pit, side table and a fiddle leaf plant accepted on the deck.

| Attempt | Result |
|---|---|
| Patio chair, fire pit, side table in the kitchen | `out_of_bounds` |
| Curved sofa on the deck | `out_of_bounds` |
| Pendant on the deck | `out_of_bounds` |
| Floral sofa, kitchen cabinet id on the deck | `unknown_item` (refused, but not a test of the deck rule) |
| Chair on top of the chair | `overlap` |
| Fire pit past the rail (east, north), side table at x 84 | `out_of_bounds` |

Side table at x 83 is accepted. Ghost colour and whether items clip the rail were not checked by eye (`04` is too far out to judge).

## 11. Floor ladder

Restain: `deck_natural`, `deck_walnut`, `deck_grey`. Replace: `deck_cedar`, `deck_redwood`, `deck_composite`. Restain to walnut accepted. Indoor stain or boards on the deck, and a deck stain on the dining floor, refused (`bad_args`). Prices in the picker were not read.

## 12. Fire pit light

One PointLight, enabled, brightness 0.5, range 6, colour (255, 154, 60), shadows on. Whether it shows through the dining wall was not checked by eye.

## 13. Eye mode

Not done: the tools could not zoom the camera (see `phase6-14d.md` item 5).

## 14. Tour onto the deck: fail

The camera never entered the deck in the own house's walk, in both runs with usable camera data:

- Chair, fire pit and side table on the deck: walk stayed at x 39 to 45, z 17 to 24 (deck starts at z 31).
- Deck floor restained only (`DeckRenovated` attribute true): x 39 to 46, z 17 to 25.

My guess, not verified: the deck joins the room list, but the walk is capped at 0.7 m/s for its slot and drops the farthest rooms. After a tour the dining sliding door slab was back in place; I did not see whether it was hidden during a walk.

## 15. Bots

In one kitchen round the three other houses had no patio items when the showcase began. Bots may place 0 to 2, and I had lengthened that renovate with debug `addTime`, so this proves nothing either way.

## 16. Frame time

Kitchen showcase with deck items and the own house first: no frame over 33 ms (p99 18.6, max 28.6). A second run with deck items: 43 ms at the cut to the own house and 48 ms when a clone started building.

## Screenshots (`phase7-deck-5/`)

`01` Patio tab in the category row, `02` patio items, `03` chair pending with the check button, `04` dollhouse after placing.
