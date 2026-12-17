# Phase 4 task 19: bots for the new content

## Changed
- `src/shared/round/RoomFit.luau` (new, not in the brief's list): which categories belong in a room. Entry, hall and category-less rooms take decor and light only; light and decor fit anywhere. Shared by planner and voter.
- `src/shared/round/BotPlanner.luau`:
  - `buy` picks a room, then an item: 68% the room's category, otherwise light or decor, 5% anything. Surface decor prefers hosts in that room. Rugs are placed on the floor (the only free-standing buy). Wall items use wall faces of that room only.
  - Counter runs: a base unit with a top (CounterJoin.itemInfo) continues a run of counters 70% of the time with a gap of 0 to 0.1 m, the CounterJoin spacing.
  - Replace keeps the item's category. Reface on upholstered items (reupholster) gets extra weight. Wall, floor and item finishes and replacements (wallpaper, plank, tile) were already drawn from Ladder options.
  - Budget: target = budget * (1.1 - 0.45 * thrift) +-5%, cap = min(target * 1.06, budget * 1.12). Required fixes still ignore the cap, as before.
- `src/shared/round/BotVoter.luau`: new `content` term in the formula (room fit and paint harmony), clamped to [-0.35, 0.5], zero for an untouched house. Noise and per-ballot taste unchanged.
- `tests/shared/BotContent.spec.luau` (new): per zone, 50 seeds with a drawn budget (0.75 to 1.25 of the zone's): all actions apply, 80% within +15% of budget and some over, 85% room fit and entry or hall only decor or light, every category of the zone bought across seeds, diversity (Jaccard over bought items and finishes: at most 10% of pairs at 0.6 or above, at most 2 identical houses), voter content term in range and ratings vary. Kitchen: at least 10 bought counters join. Living: at least 3 reupholstered items. All zones: wallpaper, plank and tile finishes appear. Measured: 0 similar pairs of 1225, 19 joined bought counters, 79 reupholsters, fit 91 to 99%.
- `tests/shared/BotPlanner.spec.luau`: high spend check is now above 1.0x budget (was 1.15x), rugs exempt from the wall-or-surface rule.
- BotService.luau needed no change (it already passes the drawn budget).

## Folded fixes (task 13a review)
- `src/client/camera/Cutaway.luau`: trim parts get the CastShadow toggle with the wall (glass stays shadowless); stop() restores each trim part's own value (`trimShadow`).
- `src/client/placement/PlacementController.luau` and `src/client/Main.client.luau`: when Grid reports otherId "opening", the blocking wall's trim (wall item's own wall, or walls whose opening region the item's corners reach) pulses for 0.6 s. Context gained optional `roomModel`, passed from Main. `pulse` now holds a list of highlights.
- `src/server/plots/RoomBuilder.luau`: `full :: Part` replaced by an assert; frosted windows use lighter glass colour and transparency 0.25.
- `src/shared/Types.luau`: `Opening.frosted: boolean?`. `src/shared/zones/BathZone.luau`: window set `frosted = true`, header comment rewrapped.

## Tests
`SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes (all checks).

## Concerns
- RoomFit.luau and Main.client.luau were outside the brief's file list. The client changes (Cutaway, PlacementController pulse, frosted glass) are not Studio-tested.
- Pulse for "opening" recomputes the blocking walls on the client; Grid still reports only the string "opening".
- Voter harmony uses Palette paint groups since no other colour harmony signal exists yet.
- `git pull` merged the other session's materials commits cleanly before committing.
