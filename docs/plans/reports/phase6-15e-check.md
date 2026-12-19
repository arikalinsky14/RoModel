# Phase 6 task 15e: Studio recheck

Test and report only, no game code changed. Commit under test `a01551e`. Studio Play, phone emulator `iphone_7` (666x374), `rojo serve` plus Connect, real 15 s showcase houses, renovate shortened with debug skip. Camera positions, frame times and part counts come from a PreRender logger injected at runtime (not in the repo). Positions are metres from the plot origin; the deck starts at z 8.55.

## Summary

| # | Check | Result |
|---|---|---|
| 1 | Kitchen walk goes onto the deck, items on it | Pass |
| 1 | Same with only a deck restain | Pass |
| 1 | Dining sliding door hidden in the walk, back after | Pass |
| 2 | Bath walk moves the whole slot at about 0.7 m/s | Pass by numbers, but it paces back and forth |
| 2 | Start yaws 45 degrees or more apart | Pass |
| 2 | Upward tilt of 20 degrees or more | Pass (one walk of four) |
| 3 | No spikes at cuts | Pass (cuts 24 to 28 ms) |
| 3 | No spikes at tour start or mid house | Mostly: 40 ms once at a tour start, 36 to 57 ms mid house in one round |
| 3 | Next house does not look empty | Pass by part counts |
| 4 | Console | Clean except the known `rbxassetid://203785492` message (3 times) |

## 1. Kitchen: deck walk

Items run: patio armchair, fire pit table and side table placed on the own deck at (6.0, 9.6), (8.85, 9.6) and (10.8, 9.6). Own house was house 4.

- Own walk: on the deck from 3.0 s to 6.5 s of the slot, furthest z 10.8, 11.5 m at 0.91 m/s.
- Camera samples (second: x, z): 3: 9.0, 10.7. 4: 8.1, 10.7. 5: 7.7, 9.9. 6: 7.4, 8.9. 7: 7.5, 8.0. 8: 8.0, 7.2.
- The sliding door slab (`Trim_2_Door` at 7.35, 8.61) was out of the world for the whole walk and back after the tour.
- The three bot houses also walked onto the deck, at 0.77 to 0.83 m/s.

Restain only (`deck_walnut`, `DeckRenovated` true, no patio items):

- Own walk: on the deck from 3.0 s to 8.2 s, 14.3 m at 1.13 m/s, door hidden and back. Samples: 3: 5.5, 9.2. 5: 8.0, 9.4. 7: 8.4, 9.2.
- Bot houses in that round: 0.90 to 1.11 m/s, all on the deck.

Walk speed on deck routes is 0.77 to 1.13 m/s, above the 0.7 target and within the accepted 1.3.

## 2. Bath round

| House | Speed | Start yaw | Max upward pitch | Walk extent (x, z) |
|---|---|---|---|---|
| 1 | 0.70 m/s | -25 | 0 | 2.5..3.7, 3.7..4.1 |
| 2 | 0.62 m/s | -135 | 0 | 2.6..4.0, 3.8..4.0 |
| 3 | 0.62 m/s | -76 | 0 | 2.7..3.8, 3.8..4.1 |
| 4 | 0.63 m/s | 64 | 28 | 2.6..4.0, 3.8..4.1 |

- One frame at the cut into house 3 still had the camera at the previous plot (not seen on screen, data only).
- Every walk moves for 12.7 of 13.0 s. Consecutive start yaws differ by 110, 59 and 140 degrees.
- The path is a straight line about 1.4 m long between the bath (x under 3.15) and the hall, so the camera turns around about every 2 s: house 2 samples at seconds 4 to 9 are x 3.0, 3.0, 3.7, 3.0, 2.9, 3.5. It is no longer static, but it may read as pacing. Not judged by eye, no bath screenshot.

## 3. Frames and the next house

| Round | Cut frames | p99 / max | Over 33 ms |
|---|---|---|---|
| Kitchen, deck items | 25 to 26 ms | 22 / 57 ms | 40 ms around tour start; 36 and 57 ms in house 1 (3.0 s, 7.0 s); 53 ms in house 3 (2.1 s) |
| Bath | 24 to 28 ms | 21 / 29 ms | none (tour start 29 ms) |
| Kitchen, restain only | 25 to 26 ms | 22 / 32 ms | none |

Next house, sampled over the last 9 s of the slot before it: at most 13 to 15 of about 830 to 850 visible parts were hidden on bot houses (bath and restain rounds). When the next house was the player's own, up to 158 were hidden: cutaway wall stubs and ceilings, the normal dollhouse view, not an empty plot. Not checked by screenshot.

## Screenshots (`phase6-15e-check/`)

`01` own walk in the dining room, `02` own walk in the kitchen (both from the deck items run), `03` camera on the walnut deck in a restain only walk.

## State left behind

Play stopped, device simulator off, `rojo serve` stopped, place not saved.
