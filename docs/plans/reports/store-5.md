# Store task 5: Studio functional pass (PR 14, store layouts)

Branch `claude/project-thread-khqeb7` at c901824 (bedroom tab commit). Run in Studio Play on Ari's PC through the
Roblox_Studio MCP. Layout B on the real desktop viewport (1622 x 772, KeyboardAndMouse). Layout C on the Studio
Device Simulator: iPhone 16 (852 x 393) and iPhone 7 (667 x 375), landscape, `PreferredInput` = Touch.
Screenshots are in `docs/plans/reports/store-5/`.

Caveat: the MCP only sends mouse input. On the Touch device the dock built in layout C and every control worked by
mouse click, but a real finger (and the Touch-specific scroll-versus-tap logic of decision 12) was not exercised; the
swipe was a mouse drag.

## Results

| # | Check | Result | Screenshot |
|---|-------|--------|-----------|
| B1 | Catalog opens: rail, two-row grid, detail pane | pass | 01-b-open |
| B2 | Tap on a tile selects, detail pane updates (name, price, dots) | pass | 03-b-colour-changed |
| B3 | Tap on the selected tile places it, dock closes | pass | 04-b-second-click-places |
| B4 | Buy places the selected item | pass | 05-b-buy-places |
| B5 | Dot click changes colour and the tile thumbnail | pass | 03-b-colour-changed |
| B6 | Counter items show a second (top) dot group in the detail pane | pass | 06-b-kitchen-counter-dots |
| B7 | Structure tab: Wall tile selected on open, picking it arms wall drawing (drag draws a red wall ghost) | pass | 07-b-structure-wall-selected, 08b-b-wall-armed-drawing |
| B8 | Selection belt hides while the dock is open (also via Replace) | pass | 09-b-selection-belt-before-dock, 10-b-replace-dock-open-belt-hidden |
| B9 | Replace flow: select item, Replace, pick, replacement is previewed in place | pass | 11-b-replace-preview-placed |
| B10 | Dock closes on pick and on the catalog button (toggle) | pass | none (Dock.Visible read) |
| B11 | Dock closes on "X" | n/a | B has no X control and Esc or Backspace do not close it (see issue 6) |
| C1 | Opens on the room-in-view category (Bath), header with back chevron and name, no dots yet | pass | 20-c-open-room-in-view |
| C2 | Tap selects: card widens, accent border, header dots appear only now | pass | 21-c-card-selected-dots |
| C3 | Second tap places, dock closes | pass | 22-c-second-tap-places |
| C4 | Back shows the category picker (no chevron) | pass | 23-c-picker |
| C5 | Picking a category shows its items | pass | 24-c-living-items |
| C6 | Swiping the card row scrolls and does not pick (mouse drag only, see caveat) | pass | 25-c-swipe-scrolls-no-pick |
| C7 | Header with a counter selected: main dots, 12 px gap, top dots | pass | 21-c-card-selected-dots |
| C8 | Dock does not overlap the top row or the undo row (iPhone 16 and iPhone 7) | pass | 20-c-open-room-in-view, 31-switch-b-to-c-iphone7 |
| C9 | Selected card scrolls fully into view at the right edge | fail | 26-c-selected-card-clipped-at-edge |
| S1 | Touch to mouse while open: rebuilds in B on the same tab, keeps chosen colours | pass | 30-switch-c-to-b-keeps-tab-and-colour |
| S2 | Mouse to touch while open: rebuilds in C on the same tab | pass | 31-switch-b-to-c-iphone7 |
| O1 | Output errors or warnings from catalog/ or Hud | none | |

Selection is not kept across a layout switch (the first item of the tab is selected in B, nothing in C). That
matches decision 1, which only promises the tab and the colours.

## Issues

1. **B rail: most tabs are hidden and nothing says so** (should fix). The rail is about 158 px tall and shows 3.5
   tabs of 7; the rest need a mouse wheel. Opening on Living shows a half-cut Bath icon at the bottom, and picking
   Structure through the rail left its icon half clipped (07-b-structure-wall-selected). No scroll bar
   (`ScrollBarThickness = 0`, `GridView.luau:61`) and the active tab is not scrolled into view. Screenshots 01, 07.
2. **Name tag floats over the dock** (should fix). The "Catalog" or "Replace" name tag from the catalog button
   (`Hud.luau:464` to `475`) stays on screen for about a second after opening and lands on the rail and tiles
   (01-b-open: "Catalog" under the rail; 10-b-replace-dock-open-belt-hidden: "Replace" over the $610 tile). Guess: hide
   it when the dock opens.
3. **C: selected card is cut off at the right edge** (should fix, already in the ledger). Selecting the last visible
   card widens it past the row; its price is cropped and the row does not scroll (26). Guess: no scroll-into-view
   after the width change (`CardsView.luau:384`, only `CanvasPosition = Vector2.zero` at `:431`).
4. **C: names truncate** (taste). "Shaker...", "Floating...", "Lounge...", "Coffee..." in the one-line footer
   (name and price share the line). The ledger already notes the footer is one line; names read better on two lines.
5. **B: Wall tile detail pane is empty** (taste). The pane shows "Wall" and a Buy button with a blank body, no price
  .
6. **B dock cannot be closed by keyboard** (note). The task listed "X"; there is no X button in B and Esc and
   Backspace do nothing while the dock is open. Closing works through the catalog button or a pick. Say if a close key
   is wanted.
7. **Bedroom tab not visible** (expected). The tab list in both layouts has no Bedroom entry although `CatalogTabs`
   in Studio has `bedroom`, because no bedroom items exist yet (PR 15 adds them). Recheck after PR 15.
8. **Dock reopens on the room in view, not the last tab** (note). After picking from the Structure tab, the next open
   landed on Living (room in view) in B. Matches decision 6's default-tab rule, mentioned in case the last tab was
   meant to win on B.
9. **Output warning, not from catalog/ or Hud**: `ContentId: rbxassetid://203785492 failed due to: Asset type does not
   match requested type` (three times at start). Nothing in `src/` references that id; probably the default
   character, left alone.

## Studio state

Device Simulator reset to no device, Play stopped, Studio left in Edit mode.
