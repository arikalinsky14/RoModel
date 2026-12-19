# Store task 5 recheck (PR 14: store dock fixes and GUI icons)

Branch `claude/project-thread-khqeb7` at 1af8021, run in Studio Play on Ari's PC through the Roblox_Studio MCP.
Layout B on the real desktop viewport (1622 x 772, KeyboardAndMouse), layout C on the Device Simulator iPhone 16
landscape (Touch). Both themes were checked (sun and moon toggle in the More sheet). Screenshots are in
`docs/plans/reports/store-5r/`.

Caveat: the MCP only sends mouse input, so C was driven by mouse clicks and scroll wheel, not a finger. The Bedroom
tab does not exist yet (PR 15), so the B rail has 7 tabs, not 8; all 7 are visible.

## Results

| # | Check | Result | Screenshot |
|---|-------|--------|-----------|
| 1 | B rail: all tabs visible in two columns, active tab in view | pass (7 tabs, 4 rows x 2; Structure, the last, visible when selected, dark and light) | 01, 02, 12 |
| 2 | Catalog and Replace name tags never cover the open dock | partial: Catalog tag pass (hidden when the dock opens, `Visible = false`). The belt's Replace tag stays on screen, drawn behind the dock, until the pointer moves | 03, 07 |
| 3 | C: last visible card scrolls fully into view when selected | pass (Range card, canvas 300 to 350, right edge 650 of 652) | 22 |
| 4 | C card names on two lines above the price, no truncation | pass (light and dark) | 20, 21, 23 |
| 5 | B Wall detail pane shows the wall icon | pass (dark and light) | 02, 12 |
| 6 | B close button closes the dock | pass (`Dock.Visible` false after click) | none |
| 7 | Select then place works in both layouts | pass in B (placed, $2,700 charged, Good toast); C: second tap enters placing (rotate, cancel, confirm), cancelled | 04, 05, 13 |
| 8 | HUD icons are images, crisp, correctly coloured, orange part visible, confirm readable | pass. Undo, redo, more, catalog, rotate, cancel, confirm, compare, star (budget panel and vote bar) all draw as ImageLabels. Confirm is a dark check on the orange button (dark) and a white check (light). Worn, damaged and broken marks were not reached in this scene (see notes) | 00, 04, 05, 08, 11, 13, 25 |
| 9 | Belt tiers: blue Keep and Clean, slate Repaint, Refinish and Reface, brick Replace and Remove, cream glyphs | pass (face colours read 2F5A8C, 3C4D5E, B0443A, glyphs F2E8D8, 1.5 px inner stroke) | 06, 09 |
| 9a | Armed tier shows a ring | pass (Clean armed after confirm: ring on the tile) | 10 |
| 9b | Locked tiers are grey with a faded glyph, glyph stays across lock and unlock | pass (locked Clean is 4A5560, glyph at 38% opacity, still drawn after it locked on confirm, Keep tile appeared in blue) | 06, 10 |
| 10 | Image load failures, Output errors from catalog/, Icons or Hud | none. `ContentProvider:PreloadAsync` on all 35 IconAssets images and the 18 on screen: 0 failures. No Output lines from catalog/, Icons or Hud | |

## Notes

1. **Replace tag over the dock** (check 2). Tapping Replace opens the dock and hides the belt tiles, but
   `ReactHud.ToolBelt.Tag` ("Replace") stays visible at the old button position because the pointer never leaves it.
   It renders behind the dock and shows through faintly over the $1,530 tile (07). It is destroyed as soon as the
   pointer moves. On touch there is no hover, so it likely does not appear. A fix would hide the belt Tag whenever
   the dock opens.
2. A faint ghost of the Catalog tag was visible once, just after the pointer left the catalog button with the dock
   open (`NameTag.Visible` was false when read). Not reproduced in screenshots 03 or 01.
3. Worn, damaged and broken marks only draw on locked tier tiles and the info card for items in those conditions; every
   item I selected was good, so only the good mark (`hud/confirm`, red) was seen. All three images (and every other
   IconAssets entry) load without error.
4. Output warnings, not from this PR: `ContentId rbxassetid://203785492 ... Asset type does not match requested type`
   (also in the first report) and, new when the showcase phase started, `rbxassetid://92289642363863 ... No asset
   content representation found` (9 times). Neither id is referenced in `src/` or the icon manifest.
5. With the Device Simulator on, the Hud and ReactHud ScreenGuis have different offsets, so MCP mouse coordinates are
   viewport pixels (screenshot scaled by 1.2), not `AbsolutePosition`. Clicking by `instance_path` missed in C.

## Studio state

Play stopped, Device Simulator set to no device, Studio left in Edit mode and not saved, `rojo serve` stopped (it was
not running when I started).
