# Phase 3 task 12: Showcase vote bar

## Changed
- `src/shared/ui/VoteBarModel.luau` (new, pure): given the tour order, own slot, server time and
  picks, returns the house on show, own, unlocked, active, lit star count and one dot state per
  house. Reuses `TourSchedule.at`.
- `tests/shared/VoteBarModel.spec.luau` (new): locked before unlock, active at unlock, own house,
  pick per house and clamp, dots, empty tour.
- `src/client/ui/react/VoteBar.luau` (new): bottom centre bar inside the safe edges. Dots row,
  then compare button and five star buttons (44 pt, 52 on big viewports). Stars dimmed until
  unlock, one UIScale pulse at unlock, pick filled in accent. Own house shows a house glyph.
  Keys 1 to 5 via `InputActions.bindKey` (key caps only when preferred input is keyboard and
  mouse). Compare button holds `ShowcaseTour.setCompare(true/false)` on touch and mouse press;
  the B key stays the task 11 binding. Vote runs in `task.spawn` through `Remotes.get().Vote`;
  the pick shows at once, and on a rejected or failed call the row shakes and the earlier pick is
  restored (unless a newer pick replaced it). A press on an inactive star shakes locally and
  sends nothing.
- `src/client/Main.client.luau`: `buildTree(renovating, showcasing)` mounts `VoteBar` only when
  the phase is showcase; `ownSlot` is the `PlotSlot` attribute.
- `src/client/ui/Icons.luau`: added `starFilled`, `compare`, `house` (and to the icon story).

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.

## Studio checks for task 15
At 667x375 and 1920x1080, both themes:
1. Showcase on a rival house before unlock (first 5 s): stars dimmed, dots show position, no
   keys shown on touch.
2. At unlock the star row pulses once; tapping star 4 fills four stars at once; the server
   accepts (re-vote replaces, fill follows the tap).
3. On the player's own house a house glyph replaces the stars; compare still works.
4. Press and hold compare (mouse and touch): before view shows while held, returns on release;
   releasing off the button also returns. B key does the same.
5. Early tap on a dimmed star shakes the row and sends nothing; a server rejection (rate limit
   by tapping rapidly) shakes and restores the earlier pick.
6. With keyboard and mouse preferred, key caps 1 to 5 and B show; keys 1 to 5 vote.
7. Bar stays inside safe edges on a notched phone and clears the bottom corners; absent in
   lobby, brief, renovate and results.

## Unsure
- Filled star is the outline plus spokes (frame-built glyph), not a true fill.
- The fill of a rejected vote restores the previous pick, which may be nil (cleared).
