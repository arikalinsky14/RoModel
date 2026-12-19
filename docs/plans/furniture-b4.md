# Furniture batch 4: items that need new placement rules

Same branch and PR 15. Items: throw blanket, throw pillows, curtains and rod (two widths),
built-in bookcase wall, fireplace surround with mantel, patio chair, fire pit table, small patio
side table. Pendant cluster stays with the Phase 6 ceiling-lights work.

## Rules (shared placement code is owned by the Phase 5/6 thread; agreed with it before editing)

1. **Decor on sofas and beds** (throws, pillows): optional `decorTop: { cx, cz, sx, sz, y }` on
   `CatalogItem` (item-local metres, y above the item base). `Recipe.mountInfo` uses it when set,
   before the "top" piece rule, and it implies hostsDecor. Set it on every sofa, the sectional,
   curved sofa, daybed and all beds (seat or mattress top, kept clear of the back cushion).
   Throws and pillows are ordinary `surface` items. No Grid change.
2. **Curtains** (`window = true` on a `wall` item): may be placed only on an exterior wall face
   with a window, centred on the window (along within 0.08 m, half a grid step, snapped by the client), item width at
   least the window width plus 0.2 m, and the item is exempt from the opening-block rule for that
   window only. Floor-length panels: mountHeight 0.02, height about 2.3 (rod at the top). Grid
   gains one branch in `blockingOpenings` and one check in `Grid.check`; the client snap goes in
   the wall placement helper. Specs for: off-window refused, too narrow refused, centred allowed,
   other openings still block.
3. **Built-in bookcase and fireplace**: ordinary floor items backed to a wall, full height
   (bookcase 2.35 m, under the 2.4 m ceiling). Existing rules (floor items keep out of window
   strips and door swings) are enough. No code change.
4. **Patio**: the deck is lot geometry today, not a grid room, so outdoor items cannot be placed.
   Making the deck a scope room is Phase 5 work; until then the patio pieces are built and
   uploaded but not registered in the catalog.

## Art families (parallel asset-builders)

- **textiles**: throw blanket (draped over a seat edge, surface), pair of throw pillows
  (surface), curtain panels on a rod in two widths (1.6 and 2.4 m), fabric plus metal rod.
- **builtins**: built-in bookcase wall (1.8 wide, 0.4 deep, 2.35 tall, base cabinet with doors,
  open shelves above, crown trim), fireplace surround (1.5 wide, 0.4 deep, 1.25 tall, mantel
  shelf, firebox opening with a dark back and a simple glowing log insert), stone or paint slot.
- **patio**: woven patio armchair, round fire pit table (flame ring, glowing), small patio side
  table.

## Later ideas
- Ari 2026-12-19: ambient animations for fire (fireplace and fire pit flames) and other moving items such as the fish tank. Note only, not scheduled.
