# Phase 4 task 23: random surprise pools

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (460 tests).

## Changes
- `src/server/zones/ZoneSurprises.luau`: rewritten. `pool(zoneId)`, `entry(zoneId, id)` (label and good flag for task 24), `draw(zoneId, rng)` returning `{id, target, cost}` (the Budget/HouseState shape). Entry: `{id, target, good, min, max, label}`. `get` and `TestZoneSurprises.luau` are removed.
- Draw: one `NextNumber` for good (0.33), one for count (40% two), then picks; bad-only rounds draw 1 or 2 distinct targets, a good round has one good plus (if count 2) one bad on another target. Costs uniform in range, step $50. Uses `NextNumber` only.
- `RoundService.enterBrief` draws once (after the zone is settled, using the round rng) into `roundSurprises`; passed to every `HouseService.beginRound` (including late-join `onAttach`).
- `HouseService.beginRound(slot, budget, zoneId, surprises?)`; `newState` takes the list. Lobby houses (`attach`) get an empty list (decision: no surprises outside a round).
- Bots unchanged: they never read the list, and pay through Budget.
- Replication: unchanged path, only `Revealed` leaves HouseState.

## Pools (all targets are surfaces; Budget.revealed only reveals on surface replace)
- kitchen: mold wall_K_W (bad 1000-2000), leak in the sink wall wall_K_S (600-1400), old wiring behind the cabinets wall_K_N (800-1600), hardwood under the vinyl floor_kitchen (good -650 to -300).
- living: hardwood under the carpet floor_living (good -700 to -350), cracked joist under the entry floor floor_entry (700-1500), water stain behind the window wall wall_L_S (500-1200), solid oak trim wall_L_W (good -250 to -100).
- bath: rotten subfloor floor_bath (600-1400), leak in the tub wall wall_B_N (700-1500), mold behind the vanity wall_B_S (600-1300), original tile under the vinyl floor_bath (good -200 to -100).

## Specs
New `tests/shared/ZoneSurprises.spec.luau`: pool shape, targets exist, non-negative invariant (cheapest replace cost >= largest refund, plus a HouseState spent >= 0 check), determinism, 500-seed distribution per zone (1 or 2, no duplicate targets, range, multiples of 50, good share 0.25 to 0.42), both range ends reached. Removed fixed-surprise assertions from RoundBrief and ZoneContent specs; Budget and HouseState specs use an inline kitchen mold fixture.

## Notes and concerns
- Invariant forced smaller refunds than the brief hinted: the cheapest replace of living floor costs 770, kitchen floor 680, bath floor 216, so the good ranges above are capped to fit. Bath tile is only -200 to -100 because the bath floor is tiny.
- Bath tile (good) shares floor_bath with rotten subfloor (bad); they never appear together (one per target). Spec said "under the vinyl"; hall floor is carpet and too small to refund anything, so I used floor_bath.
- Window wall: living has no windows yet, wall_L_S stands in.
- The brief allowed item targets; Budget.revealed only supports surfaces, so none are used. Item targets would need a Budget change.
- If a pool's good entry is excluded (none), draw falls back to bad-only.
