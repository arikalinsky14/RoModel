# Task 49: HUD hugs the real screen edges

## What changed
- New pure `src/shared/ui/SafeEdges.luau` (spec: `tests/shared/SafeEdges.spec.luau`): anchors for
  top-left row, top centre, top right, bottom left, bottom right, plus `sideFor` (island band
  0.3h to 0.7h uses max(cornerPad, sideSafe - 8), otherwise cornerPad; cornerPad 16 on notched
  devices, HudLayout.margin otherwise) and derived gearLeft, beltLeft, beltBottom, topRowBottom.
- `HudLayout.clusterWidth`, `BeltLayout.belt` and `BeltLayout.pickerMaxWidth` take optional edge
  offsets (defaults unchanged, old specs untouched).
- New `src/client/ui/Edges.luau` (probe ScreenGui with DeviceSafeInsets, GuiService.TopbarInset,
  camera ViewportSize, one change callback) and hook `react/useEdges.luau`.
- Both ScreenGuis (Hud, ReactHud Mount) use ScreenInsets None and IgnoreGuiInset true.
- Hud, TopBar (timer, budget bar and to-do panel share one right inset from their combined span),
  SettingsSheet, ToolBelt, OptionPicker and InfoCard read the edges. Catalog button, belt,
  picker and card share one bottom and left.
- Input mapping: `GuiHit.over` now adds `GuiService:GetGuiInset()` to the point before
  `GetGuiObjectsAtPosition`, because our guis no longer sit inside the inset (their objects are in
  raw screen coordinates). Callers (Main.client hover, PlacementController, Hud.isOver) are
  unchanged: they keep the inset-adjusted point that `ScreenPointToRay` and `idAt` expect.
- TopBar header comment updated.

## iPhone 15 landscape (874x402, safe 59/59/0/21, topbar 172,9 to 874,53), Small
| Anchor | Before | After |
| --- | --- | --- |
| Undo row | x about 67, y below Roblox pill | x 178, y 9 (in the top bar row) |
| Timer | y about 65 | y 9 |
| Budget bar and to-do | right about 67, top about 65 | right 51 (island band), top 9 |
| Catalog button, belt | left about 67, bottom 8 | left 16, bottom 21 |
| Action cluster | right about 67, bottom 8 | right 16, bottom 21 |

## Studio checks
- Device emulator iPhone landscape: corner buttons clear of the rounded corners, nothing under
  the island on either side, bottom row clear of the home bar.
- PC (no notch): corner pad stays 12 Big / 8 Small. The top row now sits right of the Roblox
  buttons in the top bar row (x = TopbarInset.Min.X + gap), not at margin 12 below the bar; check
  that TopbarInset reports the free rect as assumed and that the row does not overlap the menu.
- Mouse hover over HUD buttons suppresses the item card; placement ghost does not move under HUD
  buttons (verifies the GuiHit inset change).
- Rotate the emulated device: the HUD relayouts.

## Uncertain
- GetGuiObjectsAtPosition coordinate space with IgnoreGuiInset true was reasoned from the docs,
  not run in Studio; the hit-test check above verifies it.
- TopbarInset semantics (free rect vs occupied rect) follow the brief.
- The to-do panel height used for the right inset span is an estimate in TopBar.

## Results (Studio pass on Ari's PC, 6f0af7a)

Code synced into the open RoModel.rbxlx by script (scripts match `src` by count and bytes).
Phone = device simulator iPhone 16 landscape (851x391, side insets 59, no bottom inset reported).
PC = Studio viewport 1622x772. Screenshots in `phase2-49/`.

| Check | Result | Notes |
| --- | --- | --- |
| Phone: corner buttons clear of corners, nothing under the island | Pass | Confirm 16 px from right and bottom; budget panel 51 px from right (island band); catalog and belt 16 px from left. |
| Phone: bottom row clear of home bar | Not testable | The simulator reports a bottom safe inset of 0, so the real 21 pt home bar is not exercised. |
| PC: top row right of Roblox buttons | Pass | Row starts x 218, past TopbarInset.Min.X 208. It sits 1 px below the top edge. |
| Hover over HUD keeps the ghost still, suppresses card | Pass | `GuiHit.over` true over undo, timer, budget and to-do; ghost does not move while the pointer stays on them. Card suppression follows from the same test (no item sits under the HUD in the default view). |
| Device rotation relayout | Not tested | The simulator cannot change device during Play. |

Observations (not listed steps):
- The catalog button and belt sit about 44 px above the bottom edge (room for the cost labels), while the action cluster sits 16 px above it.
- PC: the open catalog drawer covers the Ctrl Z / Ctrl Y key labels.
