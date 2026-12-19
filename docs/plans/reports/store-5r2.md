# Store recheck 2 (PR 14: newest icons and the store ceiling row)

Branch `claude/project-thread-khqeb7` at 5830193. Studio Play on Ari's PC through the Roblox_Studio MCP, on a place built
with `rojo build` (see "Studio sync without clicking" in `docs/engine-tests.md`). Layout B only (desktop viewport 1622 x 772,
KeyboardAndMouse). Layout C (touch, Device Simulator) was not run. Screenshots are in `docs/plans/reports/store-5r2/`.

## Results

| # | Check | Result | Screenshot |
|---|-------|--------|-----------|
| 1 | Belt and HUD glyphs fill their buttons, crisp, dark and light | pass by eye in B, dark and light. The fill was not measured as a percentage | 02, 02b, 04 |
| 2a | Clean tile shows the spray bottle | pass (grey when locked, blue when available) | 01, 02b, 04 |
| 2b | Repaint has no extra line at the bottom left | pass (roller only) | 02b |
| 2c | Remove hammer burst sits at the head | pass, with a note. The burst sits just past the head's face with a small gap, not at the handle base | 02c |
| 3 | Worn mark shows a short partial crack | pass (armchair, dark and light) | 03, 03b, 04 |
| 4 | Replace: tile glyph, store opens on the item category, no Replace tag over the dock | partial. Tile shows the sofa glyph on brick. The dock opened and no tag showed over it. It opened on the sofa category for an armchair; I could not confirm which category the armchair belongs to | 02, 05 |
| 5 | B Lighting tab: lamps, ceiling divider, ceiling fixtures; divider not selectable; select then place works | pass in B. Divider is `Items.CeilingRow`. Clicking it left the Drum light selected. Buy entered placing mode (ghost, rotate, cancel, dimmed confirm) and Backspace cancelled. C not run | 06, 07, 08 |
| 6 | Bedroom tab exists | pass in B (8 tabs, `Tab_bedroom`). C not run | 05 |
| 7 | No Output errors from catalog/, Icons, Hud, ToolBelt | pass. Only ContentId warnings (asset 138271273707466, 132494525401268, 203785492 type mismatch), none from those modules | none |

## Notes

1. Studio mouse input is offset from screenshot pixels by about 80 to 100 px vertically. Clicks by `instance_path` are reliable; coordinate clicks hit the wrong item twice.
2. Not checked: layout C, the 72% fill as a number, and which category Replace should open for an armchair.
