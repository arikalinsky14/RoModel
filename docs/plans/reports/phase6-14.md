# Phase 6 task 14: Studio in-game pass (ceilings, ceiling lights, eye mode, walk-through)

Run by Sonnet in one Studio Play session, then a phone-simulator pass. Test and report only, no game code changed.

- **Commit under test:** `2fe5d0a` (branch `claude/project-thread-88zi52`). Every check below ran on 2fe5d0a. The tree was fast-forwarded from 6eeb360 to 2fe5d0a before testing and was clean.
- Setup: `rojo serve` 7.7.1, Rojo plugin connected, 139 of 139 scripts under Server, Shared and Client match disk. No script errors in the console (only the known ContentId noise: 132494525401268, 203785492, 92289642363863).
- Display: PC mouse at the Studio window size (1622x772 viewport, not a true 1920x1080) and iPhone 7 device simulator (667x375, PreferredInput Touch).
- Screenshots are in `docs/plans/reports/phase6-14/`, numbered. Referenced below as `NN`.

## Limits of this pass (read first)

- MCP can drive mouse, wheel and keys only. **Pinch zoom and finger taps were not driven**, so touch eye mode and touch ceiling taps were not exercised. The phone pass covers layout, the compare control and the tour at phone size.
- Only one human player exists in Studio, so "other avatars hidden" cannot be seen (AvatarHider skips the local player on purpose, `AvatarHider.luau:83`, and bots have no characters).
- The first-time camera nudge hint was not observed (it fires once per session and my sampler started after the first zoom).
- GroupService rank path for the Debug menu was not exercised (Studio sets `DebugAllowed` directly). Debug remote calls (skip, addTime, setRenovate, fast) all returned ok.
- Server timings were not taken.

## Failures and findings (most severe first)

1. **The walk-through camera passes through closed door leaves and starts about 1.4 studs from one.** Early frames of every house are filled with wood grain (24, 25, 27, 31, 33). Bath scope, every house: path starts in bed_2 at about (13.1, 5.7, 9.56), walks +z through the closed leaf `door_sixpanel_w075` into the hall, then -x through the closed `dr_d_bath_hall` leaf into the bath. Nothing in `src/client/round` handles door leaves (only `ZoneClient.luau:85` mentions doors). Guess: hide or open leaves along the path in `ShowcaseTour.luau` or `TourCamera.luau` (and keep them hidden while the tour runs), or start the path in the scope room and use `TourPath.luau` (about lines 412 to 480) to avoid starting at a door.
2. **The 2 s overhead establishing shot shows ceiling tops, not the rooms** (28). Grey pebble slab and white smooth slab hide the interior. Ceilings should be hidden for the overhead segment (guess `ShowcaseTour.luau` plus `CeilingGuard.luau`).
3. **Start popcorn renders as large cobblestone pebbles.** Start ceilings use `Enum.Material.Pebble` with no `RM_popcorn_ceiling` variant (`House1994.luau:250`), so 01, 02, 03 look like cobbles. Refinish to popcorn on an already-popcorn ceiling still charges $227 with no visible change (06). The real popcorn variant is never seen. Guess: apply the `RM_popcorn_ceiling` variant on start ceilings in `HouseBuilder` or the surface painter, or skip the charge when the finish matches.
4. **Over-exposure with lights on.** Ceilings and walls are blown out white, and the lit glass pendant globe is a huge white blob beside the camera (19, 29). The pendant bottom hangs at y=5.48 studs, below eye height 5.714, so the eye camera passes through or beside pendants. Guess: lower PointLight brightness or range in `LightController`, and shorten the pendant drop or raise it above eye height.
5. **Walk is very slow and identical in every house.** About 0.72 studs/s (about 0.2 m/s), about 15 s per house in real time. Path is the same start and route for all 4 houses in the bath round.
6. **Frame hitches at house change.** Real-time showcase: p50 16.7 ms, p99 19 ms, but spikes of 40 to 96 ms at house change instants (see numbers). Likely building lights and ceilings for the next plot. Guess `ShowcaseTour.luau` plot prebuild timing.
7. **Refinish swatches look identical.** The three options (smooth $408, knockdown $318, popcorn $227) show the same cream swatch (04, 05). The third delta can show negative values (new total minus sunk cost, for example -$93).
8. **Bath stain decal is tiny and shows a square edge.** `Flaw` part is 0.6 x 0.6 studs with a Decal `Stain` (22). Clean tier ($9) removes it correctly.
9. **Ceiling selection persists invisibly after leaving eye mode.** Label and ladder still show for a hidden ceiling.
10. **Placeable ceiling lights: only 3 of 6.** The light tab ceiling row offers drum flush, pendant, can trim. Fan, chandelier and brass flush are dated start fixtures hidden from the drawer by design (`Hud.luau:652`, `682`) and `Place` returns `unknown_item`. The fan clearance refusal (`Grid.FAN_CLEAR 0.45`) therefore could not be exercised. Confirm this is intended.
11. **Own avatar visible in the overhead shot** (`AvatarHider.luau:83` skips the local player). Likely intended, noted for the showcase.
12. **Compare hold inconclusive.** Holding the Compare button (phone sim) for 0.7 s during a house was captured (32), but no visible before or after difference could be confirmed in that frame. The B hold is untested beyond not erroring.

## Passes

**1 Eye mode (PC)**
- 10 to 12 wheel notches from the dollhouse drops the camera to y=5.714 studs (1.6 m) in the focus room (01). Right-drag up looks up and shows the ceiling (02). About 7 notches out returns to the dollhouse.
- No flicker: logging camera y every render step showed only two states (5.714 or 15+) with a wide hysteresis gap.

**2 Ceilings (PC)**
- Start finishes: Pebble (popcorn) in living, entry, hall, hall_main, bedrooms, closet, dining. SmoothPlastic in kitchen, bath, laundry, ensuite.
- Tap in eye mode selects the ceiling (03). Ladder shows clean, repaint, refinish (smooth, knockdown, popcorn) and replace ($680 living). Preview works (04, 05), confirm smooth charged $408 (07).
- Multi-select works (09): knockdown on living plus entry charged +$33 (10). Undo twice restored $0 and Pebble.
- Dollhouse: all 14 Plot_0 ceilings hidden (`LocalTransparencyModifier=1`, 11), floor taps are not blocked by ceilings (12).
- Strip ceiling after `EditWall remove w_living_entry`: `strip_w_living_entry_1` (SmoothPlastic), cost $504, undo removed it (20, 21).
- Bath stain present on all 4 plots (22, 23).

**3 Ceiling lights (PC)**
- Placed drum from the dollhouse (13 to 16) and pendant from eye mode (18, 19). Ghost follows the pointer. Models hang under the slab (top y=8.57 below the slab at 8.66).
- Refusals: overlap, move onto the fan, and the wall clearance edge (cells 28 to 33 `out_of_bounds`, cell 34 ok, matches `CEILING_CLEAR 0.3`). Move and Undo and Redo restore correctly.
- Start fixtures: flush_brass in hall, bed_2, hall_main, bed_3, bed_main. Fan in living.
- Real lights: exactly 8 PointLights enabled at most, all `Shadows=false`, in `RoLightAt` parts, cap held after adding the pendant. Lamps lit too.

**4 Walk-through (apart from failures 1, 2, 4, 5)**
- 2 s overhead then eye-level walk per house. Ceilings and lights on in the walk, lights off (0) at each overhead moment, 8 during the walk. Roof hidden on the toured plot.
- Fast mode (`RoundFast`): about 1.5 s overhead and 4 s walk per house.
- Edited house (living_entry wall removed) walked entry then living with no visible failure.

**5 Bots**
- Plots 1 to 3: ceilings are mostly start finishes. One bot change seen: Plot_3 `ceiling_bath` is Concrete (knockdown). No ceiling lights counted on bot plots at the sample times (`RoLightAt` 0, lights are built per house for the tour), so the "at most one new ceiling light per room" rule was not verifiably checked.

**6 Debug menu**
- `DebugAllowed` true. Remote actions skip, addTime, setRenovate, fast all ok.

## Numbers

Real-time showcase, 4 houses, 8 lights, build 2fe5d0a, Studio on PC (1622x772) and phone simulator (666x374):
- Frames: 4745 (phone pass) and 4330 (PC pass).
- PC pass dt ms: p50 16.7, p90 17.9, p99 19.0, max 96.5. Spikes over 40 ms: 76.6, 40.9, 47.2, 53.4, 65.6, 64.6, 96.5, 70.9 (all at house changes).
- Phone sim pass dt ms: p50 16.7, p90 17.9, p99 18.8, max 75.3. Spikes over 40 ms: 75.3 at 11 s, 40.1 at 12 s, 67.9 at 26 s, 71.9 at 41 s.
- Memory (whole Studio process, not a phone number): about 2.80 GB, flat over the tour (2799 to 2798 MB). Real device memory was not measurable here.
- Lights enabled: 8 during walks, 0 during overhead shots.

## Screenshots

00 to 23: PC pass (dollhouse, eye mode, ceilings, lights, strip, stain). 24 to 29: PC tour. 30 to 33: phone simulator (renovate view, tour door fill, compare held, house 2 door).

## State left behind

Studio in Edit mode, Rojo still serving and connected. No game files changed.
