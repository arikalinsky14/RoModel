# Phase 4 task 3: Zone everywhere

Status: done. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` passes.

## What changed

Shared
- `RoundBrief`: `drawZone(rng, available)` and `drawRound(rng, available, referenceOf)` (zone first, one rng value, then the old draw with that zone's reference). `draw(reference, rng, zone?)` keeps its old shape (zone defaults to kitchen) so existing specs stand. Works for any number of zones >= 1.
- `Budget.draftReceipt`, `Budget.previewPoints`, `TodoModel.build` take the `ZoneDef` as first parameter; no shared module requires `TestZone` any more (only `Zones`).
- `BotPlanner` reads `zone.budget or zone.reference`.

Server
- `src/server/zones/ZoneSurprises.luau`: registry per zone id (kitchen = TestZoneSurprises, others empty).
- `HouseService`: sessions hold zoneId, zone and plot. `attach` reads the zone from the Room model's `ZoneId` attribute (falls back to kitchen). `beginRound(slot, budget, zoneId)` re-reads the plot surfaces, resets warnings and builds the state from that zone.
- `PlotService`: `setZone(zoneId)` rebuilds the room shell in place for plots on another zone (the `Room` model keeps its identity; ground resized; `ZoneId` attribute set last; `RoomId` player attribute updated). New plots use the current zone (kitchen at start). `PlotAssigned` and `RoomId` now carry the zone id.
- `RoundService.enterBrief` draws the round with `Zones.available()` and `Zones.get(id).reference`, calls `PlotService.setZone` and then `beginRound` with the zone. Bots get the zone def (`BotService.beginRenovate(zone, ...)`, `scheduleVotes(order, show, zone, rng)`).

Client
- `round/ZoneClient.luau`: current zone, validated with `Zones.isZoneId` and `Zones.available`, with `onChanged`. `RoundClient` applies `brief.zone` before the store push; `Main` applies the `RoomId` attribute at start.
- Every direct `TestZone` read in client code now reads `ZoneClient.get()` (InfoCard, ResultsScreen, ToolBelt, OptionPicker, TodoPanel, TopBar, RenovateController, ShowcaseTour, BeforeView, Main).
- On zone change Main waits (up to 5 s) for the Room's `ZoneId` tag, then restarts DollhouseCamera, Cutaway and RoomMarks and calls new `PlacementController.setRoom` and `SelectionController.setRoom`.
- `BriefCard` shows `ZoneDef.icon` as an ImageLabel only when non-empty (nothing today).

Specs: RoundBrief (drawn zone is available, deterministic per seed over 50 seeds, reaches all ids of a 3-zone list, uses the drawn zone's reference), ZoneSurprises registry; Budget and TodoModel specs pass an explicit zone.

## Notes and concerns
- `ZoneDef.budget` is NOT retired: `HouseState` copies the zone and stores the per-house budget in `room.budget`, which the snapshot reads. Retiring it needs a HouseState change. RoundService no longer reads it.
- The Room shell rebuild and the client restart are untested in Studio (no Studio here). Things to check: no flicker or stale walls in Cutaway after a zone change, and the 5 s wait fallback.
- `RoomBuilder.build` asserts exactly two rooms; living and bath (task 4) must keep that or change it.
- `RoomMarks`/`ZoneDef.icon` expects an asset id string; an empty string renders nothing.
- Pre-existing uncommitted change to `docs/plans/phase4.ledger.md` was left alone.
