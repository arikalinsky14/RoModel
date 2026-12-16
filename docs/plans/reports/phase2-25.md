# Task 25: tool belt no longer covers other controls on a phone

Status: code done, Studio recheck at 667x375 still needed.

## Cause
- The belt's ScrollingFrame had `ClipsDescendants = false`, so a row wider than the frame spilled
  to the right over undo, redo, cancel and confirm, and still took taps there.
- Its width reserve (190 px per side) assumed that clipping.

## Changes
- `src/client/ui/react/ToolBelt.luau`: the frame clips; the belt is hidden while mode is
  `previewing` (the option picker stays and drops to the bottom row); widths come from
  `BeltLayout`; a lock info card is dropped when the mode changes; removed the preview-only dim and
  guard code that can no longer run.
- `src/shared/ui/BeltLayout.luau` (new, not in the brief's file list): pure widths, so they can be
  tested under Lune.
- `tests/shared/BeltLayout.spec.luau` (new).

No change to `Mount`, `useUi` or `Hud` in round 1. `placing` mode (new item or item replace) already
unmounted the belt.

## Layout at 667x375 (safe area 667x296, worked out from the brief's numbers, not measured)
| Control | x | y |
|---|---|---|
| Belt frame, 9 buttons (widest row) | 107.5 to 559.5 (452 wide) | 199 to 287 |
| Belt button faces, 44x44, 4 px apart | 115.5 to 551.5 | 207 to 251 (labels to 279) |
| Undo, redo | 563 to 657 | 177 to 221 |
| Catalog toggle | 10 to 54 | 243 to 287 |
| Option picker (preview only, max) | 178 to 489 (311 wide) | 217 to 287 |
| Compare, cancel, confirm | 497 to 657 | 227 to 287 |

The belt sits left of the history buttons: 3.5 px between the frames, 11.5 px between buttons.
The full row fits without scrolling. Desktop (height 700 or more) keeps the old spacing and width,
bottom centre.

## Test results
`bash scripts/check.sh --fix`: all checks passed (stylua, selene, sourcemap, luau-lsp, rojo build,
unit tests, triangle counts).

## Unsure or to check
- The belt is hidden during a preview on every screen size, following the brief's wording. On
  desktop this means cancelling before picking a different tier.
- A wall or floor preview of a tier without options shows only the commit cluster.
- `InfoCard` still leaves room for the belt during a preview, so it sits higher than it needs to.
  No overlap with the controls listed above; not changed.
- Studio recheck: no overlap, confirm tappable, pulse and shake not visibly cut off by the now
  clipping frame.

## Round 2
Review approved; the Studio recheck passed for undo, redo and confirm. It found one more problem
at 667x375: after Replace on s3, the belt was drawn over the lower half of the catalog drawer and
hid the first card's swatches and price.

- The belt is now hidden while the drawer is open on small screens (height under 700). Closing the
  drawer brings it back. Desktop is unchanged. The rule is `BeltLayout.beltVisible`, with a test.
- The Hud has a new `onDrawerOpened` signal; `Main.client.luau` writes `UiStore.drawerOpen`.
  Files added to the change: `Hud.luau`, `UiStore.luau`, `Main.client.luau`.
- Removed the unused `dim` prop from the belt button.
- `docs/plans/phase2.md`: the mode table no longer says another tier can be picked while
  previewing.

`bash scripts/check.sh --fix`: all checks passed. The drawer fix has not been rechecked in Studio.
