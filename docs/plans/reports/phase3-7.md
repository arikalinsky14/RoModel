# Phase 3 task 7: PlotService for rounds and bots

## Changed
- `src/server/plots/PlotService.luau`: 12 slots (`RoundTuning.MAX_SLOTS`), slot-keyed records for humans and bots.
  - `start(remotes, onAttach, onDetach)`; `addBot(name) -> slot?`; `removeBot(slot)`; `slotOf(player)`; `houses()` (slot ascending, `HouseRef`); `getPlot` kept.
  - Plot attributes: `Slot`, `OwnerUserId` (0 for bots), `OwnerName` (DisplayName or bot name), `Bot`.
  - `plot.ModelStreamingMode = Persistent` (valid Enum value) replaces the Room's PersistentPerPlayer and `AddPersistentPlayer`.
  - Humans keep `ReplicationFocus`, `PlotAssigned`, player attributes and character spawn logic.
  - Leave and `removeBot` both go through one `release`: onDetach (pcall), then plot destroy.
- `src/server/Main.server.luau`: temporary wiring moved to the new signature. Humans: attach, beginRound, unlock. Bots: attach and beginRound only. onDetach calls `HouseService.detach`.
- `src/server/house/HouseService.luau` (outside the brief file list): removed its own detach on PlayerRemoving (kept `limiter:forget`).

## Detach path
Exactly one: PlotService PlayerRemoving or removeBot -> onDetach -> HouseService.detach. HouseService no longer detaches itself.

## Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass. PlotService touches Roblox globals, so no Lune spec.

## Studio checks for task 15
- Call `PlotService.addBot("Hazel")` from a temporary server hook: `Plot_1` appears with Bot=true, OwnerName=Hazel, OwnerUserId=0, and it stays visible from the first player's client when streamed far away.
- Plot model ModelStreamingMode reads Persistent for human and bot plots.
- Leave and rejoin: plot destroyed, house detached once, no warnings; new join gets a free slot.
- Fill 12 slots: the 13th join warns and gets no plot.
