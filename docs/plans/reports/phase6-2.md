# Phase 6 task 2: Ceiling geometry and rules

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` all pass (829+ unit tests).

## Changed
- `HouseGeo.surfaceInfo`: every floor piece gets `ceiling_<patch>[@room]` (CeilingId.fromFloor) with the same room and area. Door thresholds (floor_door_*) are not floor pieces, so they get none.
- `HouseState`: planRenovate ceiling guard removed. `rebuildSurfaces` emits a ceiling per floor piece; it follows the old ceiling of the same patch/room (same rule as floors), a new strip patch gets smooth drywall (#F5F3EE SmoothPlastic), good, no flaw, with a start look (goes to `startExtra`).
- `Budget`: ceilings priced per m2 (repaint 8, refinish by texture rate 18/14/10, replace drywall 30; clean = 5% of area x wallRate). `StartLooks.clean` accepts kind ceiling.
- `House1994`: one start ceiling per seed, ivory #EDE6D3, worn. Smooth (SmoothPlastic): kitchen, bath, ensuite, laundry. Popcorn (Pebble material): all other rooms. Bath ceiling has flaw `stain`. `HouseCheck` requires a ceiling surface per floor piece.
- `ZoneSurprises`: bad surprise `ceiling_stain` "Water stain on the ceiling" (500 to 1100) in kitchen (ceiling_kitchen), living (ceiling_living) and bath (ceiling_bath) pools; drawn once per round by the existing draw.
- Tests: new `tests/shared/CeilingPieces.spec.luau` (ids mirror floor pieces across 4 edit sets, strip ceiling on removal and undo, start data, costs per tier, scope refusals and door thresholds, surprise determinism, snapshot growth). Removed the obsolete refusal test from `CeilingId.spec`. `HouseState.spec` kitchen surface count 71 to 84.

## Snapshot size (kitchen scope, fresh, JSON)
17912 bytes without ceilings, 18979 with (+1067 bytes, about 6%). The spec asserts growth under 3000.

## Notes and concerns
- Stain flaw: fixes are all required in this codebase, so the stain is a surface flaw only (ceiling_bath, no FixDef), as the brief allowed. It is still cleanable by repaint/refinish/replace.
- Garage has no seed in House1994, so "smooth in garage" has nothing to apply to. Dining, closet_main, hall_main are popcorn (not named in the brief); ensuite is smooth like the bath.
- Start ceiling ref is the patch id text (seed id), per the Types comment, not a room id.
- Ceiling condition is worn for all start ceilings including the stained one.
- Clean on a ceiling already refinished returns "locked" (Ladder behaviour), unchanged.
- HouseBuilder does not build ceilings yet (task 4); surfaces of kind ceiling exist in state and snapshot. I did not check that the server builder ignores unknown kinds, run the engine specs to confirm.

## Round 2
- Must-fix: new spec "a split mirrors the floor pieces..." in `tests/shared/CeilingPieces.spec.luau`: kitchen scope, repaint ceiling_kitchen, then `editWall("add", 66, 29, 66, 56)`. Asserts the `ceiling_kitchen@...` pieces mirror their floor pieces (same area), include `ceiling_kitchen@kitchen`, keep the earlier repaint, and are all gone after undo.
- `Budget.surfaceBasis` comment now says ceilings use wallRate (clean only).
- `ZoneSurprises`: ceiling_stain removed from the bath pool (ceiling_bath already carries a stain flaw). The surprise spec now checks kitchen and living draw it and bath has no entry.
- `HouseState`: dead `if parsed` branches replaced by a single `patch` local.
- `HouseGeo` surfaceInfo comment wrapped. Ledger follow-up added.
- Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes.
