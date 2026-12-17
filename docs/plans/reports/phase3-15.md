# Phase 3 task 15: Studio functional pass

Branch `claude/project-thread-88zi52` at b63ead7. No game code changed.

## Setup
- Rojo sync verified: all 96 `src` scripts in the open place match disk.
- Studio MCP, device simulator: iPhone 7 (667x375, touch) and HD 1080 (1920x1080, keyboard and mouse).
- `RoundFast = true`. Two solo rounds at each size, light then dark. One two-player test
  (StudioTestService) plus a third player added during renovate.
- Screenshots are in `phase3-15/`, named `size-theme-screen.jpg`.

## Failures
1. **More button covers the renovate timer at 667x375.** More sits at x 314 to 358, the timer chip is
   centred on the same spot, so the time cannot be read. 1920x1080 is fine.
   See `667x375-light-renovate.jpg` and `667x375-dark-renovate.jpg`.
2. **More button overlaps the first results row at 667x375.** See `667x375-light-results-podium.jpg`.

## Smaller findings
- A grey disc shows in the empty space around houses (lobby, brief, renovate, showcase). It is the
  default sky moon below the horizon; it disappears with `Sky.CelestialBodiesShown = false`.
  See `667x375-extra-sky-disc-on.jpg` and `-off.jpg`.
- Bots do not yet read as people. A bot house adds only 1 to 4 items, some standing alone in the open
  floor. See `667x375-light-showcase-vote.jpg` and the `1920x1080-*-showcase-vote.jpg` shots.
- A `Vote` sent in the lobby returns `bad_args`; the task 8 report expects `wrong_phase`. The vote is
  still rejected.
- At 1920x1080 the 1 to 5 key caps cover part of each star glyph.

## Checks

| Check | Result |
|---|---|
| Phase order and lengths (5, 3, 30, 24, 12 s), two rounds per size | Pass |
| Lobby list fills one name at a time (fast mode and normal 30 s lobby) | Pass |
| Brief card with 4 dots | Pass |
| Renovate shows HUD; HUD hidden in every other phase | Pass |
| Showcase tours 4 houses | Pass |
| Every bot house changed at showcase, and untouched during renovate | Pass (see bots finding) |
| Results have 4 rows, then lobby | Pass |
| Round 2 resets the player's house (after removing two start cabinets in round 1) | Pass |
| Before view appears at each house and clears | Pass |
| Hold B; hold compare button; release off the button | Pass |
| No `BeforeView` left after results; no part stuck hidden (only live cutaway walls) | Pass |
| Other avatars visible in renovate, hidden with name tags off in showcase (two players) | Pass |
| Own house shows the house glyph; own vote returns `own_house` | Pass |
| Early tap shakes and sends nothing; re-vote replaces | Pass |
| Vote rejects NaN, 2.5, 9 (`bad_args`), before unlock (`wrong_phase`), 60 at once (20 ok, 40 `rate_limited`) | Pass |
| Results vote counts above 0 | Pass |
| More button opens and closes in lobby and results; theme tap works | Pass (overlaps above) |
| `RoundState` has no `bot` key, no `houses`; no house count in showcase or results | Pass |
| Late join during renovate: third player is in the tour and results | Pass |
| Owner leaves mid-showcase: house gone, camera moves to the next, absent from results | Pass |
| Catalog and belt buttons on the bottom safe edge at both sizes; cost labels above | Pass |
| PC drawer below the Ctrl Z and Ctrl Y labels (1920x1080, and 667x375 with keyboard) | Pass |
| Locked tier info card sits above the cost labels | Pass |
| Camera ignores input in lobby | Pass |
| `Remove` returns `locked` in lobby, brief and after renovate | Pass |
| Item selected when renovate ends: belt, HUD and outline all cleared | Pass |
| Plot models are `Persistent` | Pass |
| `RenovateSeconds` override applies | Pass |

Vote counts: in the 1920x1080 rounds rival houses show 2 votes because the script missed one rival, so
the human ballot was incomplete and not counted. That is the designed behaviour.

## Not run
- 13th join with 12 slots full, and rejoin into the same slot.
- Results scrolling with 8 to 12 rows.
- Join during showcase, and the late joiner's own screen.
- Second human joining a lobby that already has bots.
- Brief card fade timing, and a notched phone.

## Output
No script errors or warnings from game code. Seen in every run:
- `DataStoreService: StudioAccessToApisNotAllowed` for `PlayerSettings_v1` (expected, API access is off).
- `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type`, three
  times at start. The id does not appear in `src` or `Packages`.

## Recheck (task 17)

Branch at b48e9e4, Rojo sync verified (96 of 96 scripts). Fast mode, iPhone 7 (667x375) and HD 1080
(1920x1080), two solo rounds at each, light then dark. No game code changed.

| Check | Result |
|---|---|
| 667x375, both themes: timer readable, More clear of timer, undo, redo and budget bar | Pass (More ends x 358, timer 364 to 442, budget from 449) |
| Lobby and results content starts below More | Pass |
| No moon disc | Pass (`CelestialBodiesShown` is false) |
| `Vote` in the lobby returns `wrong_phase` | Pass |
| 1920x1080: key caps clear of the stars | Pass |
| 1920x1080: key caps not clipped at the bottom | **Fail** |
| Bot houses have more items than the start (6 to 8, start 5), every item touches a wall | Pass (12 bot houses, largest gap 0.00 studs) |
| Full solo round with no script errors | Pass |

**Fail detail.** The 1 to 5 and B key caps start at y 1071 and are 16 high on a 1080 screen, so the
bottom 7 px are cut off and the letters are only half visible. See
`phase3-15/1920x1080-light-showcase-vote-r2.jpg`. By the same layout, 667x375 with a keyboard would cut
about 11 px (calculated, not captured).

Output shows only the same DataStore and `ContentId 203785492` lines as the first pass.

Screenshots: `phase3-15/*-r2.jpg` (bot houses are the three `bothouse` files).

## Recheck 2

c42b5c2: **Pass.** With keyboard and mouse the key caps are fully on screen and below the stars (bottom
at 364 of 375, and 1065 of 1080). Touch keeps the bar on the safe edge (button bottom 367 of 375). No
errors in Output. Screenshots: `phase3-15/*-showcase-r3.jpg`.
