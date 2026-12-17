# Phase 4 task 20: Studio functional pass

Branch `claude/phase4-plan` at aa53381. No game code changed.

## Setup
- Rojo sync verified before testing: all 113 `src` scripts in the open place matched disk, and the 16
  `RM_` MaterialVariants were present.
- Studio MCP, device simulator: iPhone 7 (667x375, touch) and HD 1080 (1920x1080, keyboard and mouse).
- `RoundFast = true` with a long `RenovateSeconds` (600, later 200 and 130). Six solo rounds.
  Zones are random: living, kitchen, kitchen, bath, kitchen, living.
- Placements and renovations were mostly driven through the game remotes; cameras for some shots were
  moved by script, and a few shots un-hid cut walls by script.
- Screenshots are in `phase4-20/`, named `size-subject.jpg`. Phone captures are saved downscaled
  (450x253). Captures do not show `Highlight` instances. Bath has 1920x1080 shots only.

## Failures
1. **Start items built before the pieces load stay greybox.** At renovate in round 1 the server still
   had 28 greybox items across 4 plots, although all 136 assets had loaded after about 12 s (recliner,
   sofa frame, coffee table top, armoire, lamps, plants, prints). The sofa showed as a pink box and a
   plant as a green box. `HouseService.sync` only rebuilds an item when its placement changes, and
   nothing rebuilds when `PieceLoader` finishes. Items placed later, and later rounds, use real meshes.
   See `667x375-living-greybox.jpg`, `1920x1080-living-wallpaper-greybox.jpg`.
2. **The server does not check doors and windows** (hard rule 1). `copyWalls` in
   `src/shared/house/HouseState.luau` copies every wall field except `openings` (`copyRooms` also
   drops `category`). The server accepted `sofa_track` in front of the entry door (cell 47,4),
   `cab_wall60_shaker` across the south living window (`L_S`, cell 19,2, rot 12) and
   `cab_pantry60_shaker` against a window. `Grid.check` on the client, with the full zone, refuses the
   same placements. Bots are probably affected too (not checked).
   See `1920x1080-living-blocked-door-window-accepted.jpg`.
3. **The kitchen catalog tab has no icon**, only a blank orange square. `paintTab` in
   `src/client/ui/Hud.luau` looks up `Icons[cat]` and there is no `Icons.kitchen` (the plan says to
   use `Icons.counter`). See `667x375-catalog-kitchen-tab-blank-icon.jpg`.
4. **The countertop colour row is below the fold on phone.** The card is 271 px tall in a 193 px list,
   so the row needs a scroll, and it is 188 px wide in a card of about 184 px.
   See `667x375-catalog-countertop-row-scrolled.jpg`.
5. **Reupholster picker chips are blank**: four dark squares, no colours. In `OptionPicker.luau`,
   `swatch()` uses `FrontThumb` for the reface tier and upholstered items have no front.
   See `1920x1080-reupholster-blank-chips.jpg`.
6. **The kitchen start dining chairs face away from the table**, backs against it (s10 to s13 in
   `src/shared/zones/TestZone.luau`). See `1920x1080-kitchen-materials-chairs.jpg`.

## Smaller findings
- MeshPart `CollisionFidelity`: 124 are `Default`, 12 are `Box`. CLAUDE.md asks for box or hull.
  `RenderFidelity` is `Automatic`.
- The bath window glass is `Glass` material at transparency 0.25. Head on it reads pale, but at an
  angle the ground shows through clearly, so it does not read as frosted.
  Compare `1920x1080-bath-frosted-glass.jpg` with `1920x1080-bath-vanity-stretched-join.jpg`.
- Phone: the catalog category tabs scroll, and with living selected the kitchen and dining tabs are
  off screen with nothing to show there is more.
- Phone: the surprise notice card overlaps the top of the to-do panel.
- Reupholster changes cushions and arms only; the frame keeps its old colour (a dated pink frame with
  green cushions looks odd). May be by design.
- The brief card shows no zone icon (zone `icon` is empty). See `667x375-brief-kitchen.jpg`.
- A 0.075 m counter gap cannot be produced: cells are 0.15 m, so 0.6 and 0.9 units only leave gaps in
  steps of 0.15 m.
- Counters only join at the same height and front line. The oak and shaker vanities differ by 7 cm in
  height, and a vanity never joins a 0.58 m base cabinet (fronts differ by 6 cm).
- Looks, my judgement: joined tops show a faint seam; quartz reads as blue veins in shade; plank
  texture looks large; window trim reads blue grey more than almond; a wall finish also paints the
  outside face of the wall.
- The camera yaw from a rotation carried into the next round.
- The console has many `No asset content representation found` lines for ContentIds that are not in
  `src` and that no instance I scanned refers to. Source not identified. The only other errors seen
  were DataStore access being off in Studio and ContentId 203785492 (known from phase 3).

## Checks

| Check | Result |
|---|---|
| 1. All 136 assets load through InsertService | Pass |
| 1. No greybox once loaded | Fail (failure 1) |
| 1. Cabinet, sofa and plant orientation and front | Pass |
| 2. All three zones, shell rebuild, to-do panel and cutaway restart | Pass (camera yaw carries over) |
| 3. Walls split cleanly, trim in place, wallpaper has no seams | Pass |
| 3. Cutaway hides the right pieces, no trim shadows when cut | Pass |
| 3. Frosted bath glass | Present, does not read as frosted at an angle |
| 4. MaterialVariants on walls, floors, counters | Pass |
| 4. Normal maps | No inversion seen on tile or plank (visual judgement) |
| 5. Wall cabinet over base allowed, into fridge refused | Pass |
| 5. Decor sits on hosts and moves with them; rugs under furniture, rug on rug refused | Pass |
| 5. Blocked opening pulses the wall trim | Pass on the client (checked on the instance) |
| 5. Server refuses a blocked opening | Fail (failure 2) |
| 6. Countertop colour row fits phone | Fail (failure 4) |
| 6. 0.15 m gap joins (base 60 with base 90; two vanities) | Pass |
| 6. 0.075 m gap | Not possible on the grid |
| 6. Stretched vanity basin | Looks fine (`1920x1080-bath-vanity-stretched-join.jpg`) |
| 7. Drawer opens on the focused room's category | Pass (checked in living) |
| 7. Category tabs at 667x375 | Fail (failure 3), see also the scroll finding |
| 8. Notice headline and money, X closes, 5 s auto close, labels not truncated on phone | Pass (longest of 12 labels fits) |
| 8. No repeat after undo and redo; bad floor and wall reveal effects appear | Pass |
| 9. Reupholster a sofa | Pass (failure 5 on the chips) |
| 9. Toilet repaint and refinish, tub repaint refused as locked | Pass |
| 10. Bot houses varied and plausible | Pass (living) |

## Not run
- Phone screenshots of the bath zone.
- The good news floor shimmer effect (no good floor surprise was looked at).
- Dragging the ghost by touch: a simulated drag did not move it in touch mode (mouse hover works).
  Probably a limit of the simulation; worth a try on a real phone.

## Studio state afterwards
Play stopped, device simulation off, the two Workspace attributes cleared, Rojo server stopped, place
not saved by me. The open place now holds the synced branch scripts (it had older ones before).

## Recheck

Branch at 974cbb5 (task 21 fixes). No code changed. 7 items pass, 1 fails (frosted glass).

Setup: Rojo sync verified (all 113 `src` scripts in the open place matched disk, 16 `RM_` variants).
`RoundFast = true`, `RenovateSeconds = 600`. Device simulator: iPhone 7 (667x375) and HD 1080.
Zones seen: bath, living, kitchen. Screenshots are `phase4-20/recheck-*.jpg`; phone captures are
saved downscaled (450x253).

| Item | Result |
|---|---|
| 1. All pieces load, no PieceLoader warnings, start items are meshes | Pass |
| 2. Server refuses sofa at entry door and cabinet across window | Pass |
| 3. Kitchen catalog tab has an icon | Pass |
| 4. Countertop colour row fits on phone, dots tappable | Pass |
| 5. Reupholster chips show fabric colours | Pass |
| 6. Kitchen dining chairs face the table | Pass |
| 7. Bath window reads as frosted at an angle | **Fail** |
| 8. Rotate button rotates a sofa on a rug | Pass |

Notes:
1. 136 of 136 pieces present. The only non-mesh visible parts seen were decals drawn on purpose
   (`Band`, `Crack`). Items were inspected about 12 s after start, so the pop-in itself was not watched.
2. Tested through `Remotes.Place` from the client, which skips the client check. `sofa_track` at cell
   (47,4), rot 0 and 12: `overlap`. `cab_wall60_shaker` and `cab_pantry60_shaker` on `L_S` cell
   (19,2), rot 12: `overlap`. Controls accepted: the same sofa at (47,20) and the same wall cabinet at
   (32,2), both undone afterwards.
4. Dots are 44 px hit areas; tapping the third countertop dot selected it.
5. Four chips on the sofa. The charcoal chip has low contrast on the dark picker.
7. The pane is SmoothPlastic at transparency 0.3, which tints but cannot blur. From inside at an angle
   the character standing outside and the ground are sharp through it
   (`recheck-1920x1080-bath-frosted-angle.jpg`). A much lower transparency (about 0.05 to 0.1) would
   probably read as frosted (not tried). The cut wall was un-hidden by script for this shot, and for the
   chair shots some cut walls were hidden by script.
8. Tried with a `sofa_track` standing free on `rug_rect`, on both screen sizes.

Studio afterwards: play stopped, device simulation off, both Workspace attributes cleared, Rojo server
stopped, Rojo widget closed, place not saved by me. The open place now holds the 974cbb5 scripts.
