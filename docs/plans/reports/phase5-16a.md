# Phase 5 task 16a: whole-branch review fixes

Branch claude/project-thread-88zi52, from head 9c3bfda.

## Changes

1. Showcase roof. `RoundTuning.roofVisible(serverShown, toured)` is the rule. `RoofGuard` now watches the
   player's plot and the toured plot (`RoofGuard.setToured`), so the roof of the plot the tour orbits gets
   LocalTransparencyModifier 1 while other plots keep theirs in showcase, lobby and results. `ShowcaseTour`
   sets it on every plot change and clears it in `clearTour`. `BeforeView.setReal` no longer touches Roof
   parts (it would have reset the modifier). The before view has no roof.
2. Before view. `PlotService` builds `ReplicatedStorage.StartHouse` once (HouseBuilder.build with no edits,
   start looks painted, world origin, no Roof, no plot identity). `BeforeView` clones it, shifts the parts to
   the plot origin, and builds start items from `Zones.get(ZoneClient.id())` (not the live zone). The old
   repaint code is gone.
3. Tour zone. `EditsCodec` (new, pure) encodes a plot's wall edits to a compact string. `HouseService.syncShell`
   sets it as attribute `WallEdits` on that plot's Room whenever the shell changes (it holds run and cell ids,
   no owner). `ShowcaseTour` builds the toured plot's zone with `ZoneView.forEncoded` (cached per string) for
   `TourCamera` and `Cutaway`. The before view's cutaway uses the start zone.
4. Preview after edits. `Snapshot.startExtra` carries the start looks of ids the start house lacks
   (`StartExtra.extra`, called by `HouseState.snapshot`). `ZoneClient.setStartExtra` and `ZoneClient.startLook`
   keep them; `RenovateController.startOf` reads them.
5. Duplicate geometry. `ZoneView.build` and `WallDraw.context` both use `HouseGeo.shared`, so one geometry per
   edit set on the client.
6. `WallToolController.setRoom` removed with its call in Main (the tool reads the snapshot's walls, so
   `setSnapshot` from applySnapshot is its one evaluation).

Nits: WallEdit comment fixed; `historyBucket` reads state inside a pcall (falls back to the normal limiter);
`Budget.revealed(snap, surprises, zone?)` scales a good surprise's refund (negative cost) by the replaced
pieces' share of the target's base area, rounded down to whole dollars. Costs are never scaled, no zone means
no scaling. `Budget.spent` and `HouseState.snapshot` pass the zone, so the notice and the ledger agree.

## Files

New: src/shared/house/EditsCodec.luau, src/shared/house/StartExtra.luau, src/shared/zones/StartLooks.luau,
tests/shared/EditsCodec.spec.luau, tests/shared/StartLooks.spec.luau.
Changed: RoundTuning, ZoneView, WallDraw, WallEdit (comment), HouseState, Budget, Types (Snapshot.startExtra),
RoofGuard, BeforeView, ShowcaseTour, ZoneClient, RenovateController, WallToolController, Main.client,
HouseService, PlotService, tests RoundTuning.spec and Budget.spec.

## Tests

`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all checks passed.
New Lune specs: roof rule per phase and toured plot, codec round trip and malformed input, forEncoded,
start looks for new ids (floor_strip_w_dining_kitchen after a wall removal, every surface has a look),
before-view data from Zones.get, scaled refund. `python3 scripts/engine_test.py`: 83 passed, 0 failed.

## Not verified in Studio

RoofGuard, BeforeView, ShowcaseTour and the StartHouse template touch Roblox globals, so only the pure rules
are under test. Needs a Studio pass: showcase tour roofs (toured plot hidden, others shown), before view
walls and paint after wall edits, preview on a floor strip. The StartHouse template replicates one extra
house of parts to every client (about one house, no roof).
