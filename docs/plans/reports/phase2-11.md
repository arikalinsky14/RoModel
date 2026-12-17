# Phase 2 task 11: House state

Renamed `placement/PlacementState` to `house/HouseState` (spec renamed too). All phase 1 tests pass unchanged apart from the name.

- `HouseState.new(zone, content, surprises)`: content is a `Content` table (budget, startItems, startSurfaces, fixes). The server passes `TestZone` as both zone and content. Content and surprises are deep-copied at construction. All three trailing args are optional for tests.
- New methods: `renovate`, `replace`, `lock`, `isLocked`. Item `replace` and `remove` through `renovate` return `bad_args`. Unknown target is `not_found`. A renovate that changes nothing (including `keep` on an unchanged target) is ok with no history entry.
- History entries are lists of changes (`item` or `surface`, before, after). A replace is one entry with two changes. Undo returns the restored id (replace undo returns the old item id); redo returns the new item id.
- Lock is checked first in every mutator, undo and redo (`time_up`).
- `copy` now carries wall, start, damage (deep), reno (deep), replaces. Move copies the current placement, so start flag, damage, reno and replaces survive moves.
- Snapshot fills surfaces, spent, budget, fixes, revealed (id, target, cost only) and locked from `Budget`.
- Server: `PlacementService` requires `Shared.house.HouseState` and `../zones/TestZoneSurprises` (relative string require) and builds `HouseState.new(TestZone, TestZone, TestZoneSurprises)`. Behaviour otherwise unchanged (Renovate and Replace stubs remain for task 13).
- Ladder (task 9 review items): header comments on `check` and `apply` say item replace and remove are not handled; reface `check` requires `Recipe.applyFront(item, option) ~= nil` (else `bad_args`); `check` target typed `Target` (spec casts `nil :: any`); applyFront and allowed-material tests moved to `Recipe.spec`.

Tests: 36 new HouseState cases (tiers on items and surfaces, locks, remote args, replace start and bought, undo restores id/damage/reno, mold reveal and undo, lock, copies, history cap with mixed entries). `bash scripts/check.sh --fix`: ALL CHECKS PASSED.

Concern: the reface-applyFront guard in `Ladder.check` is unreachable with current Palette data (option validation already catches bad ids), so it has no dedicated test.
