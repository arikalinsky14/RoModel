# Phase 5 tasks 15 and 14: scripted pass (partial)

Branch `claude/project-thread-88zi52` at fd1a110. No game code changed. Ari's rule for this session:
everything is code based, and every in-game check is done by Ari from the checklist.
**In-game checks: Ari.** No screenshots, no play, no clicking were done.

## Failures and blockers

1. **The place open in Studio is stale.** It still holds the phase 4 scripts, not fd1a110. The
   Rojo sync check failed: the script list in `ReplicatedStorage.Shared`, `ServerScriptService.Server`
   and `StarterPlayerScripts.Client` has no `house/CellMap`, `RoomGraph`, `WallEdit`, `House1994`,
   `HouseBuilder` (it still has `plots/RoomBuilder`), `zones/TestZone`, and so on. The Rojo plugin was
   never connected (`rojo serve` was running on port 34872 and answered the API). The plugin widget showed
   "Couldn't connect to the Rojo server" from an earlier attempt and I could not dismiss it by MCP mouse
   input. Cause on my side: the Studio main window was minimized, so plugin input and capture did not
   work ("The window is minimized"). I restored the window with a Win32 call; the widget still did not take
   the click.
2. **Engine side measurements not taken** (house build time, part count, memory with 12 houses, per
   EditWall server cost including shell rebuild, snapshot size as sent, MicroProfiler). They need the
   fd1a110 scripts running in Studio. I built a fresh place from the project
   (`rojo build default.project.json`, saved outside the repo) and tried to swap it in with `close_place`
   and `open_place`. The permission check refused `close_place` (it can discard Ari's open place), so I
   stopped. Next step: Ari either lets that call through, or connects the Rojo plugin by hand (Rojo
   widget, Connect), then I continue with the engine measurements.

## Passes

- `lune run tests/run`: 776 passed, 0 failed (fd1a110).
- `rojo build default.project.json` builds without errors (2.7 MB place).
- `rojo serve` answers on port 34872.

## Perf table (Lune, pure modules, this PC)

Measured with a throwaway Lune script (30 bot seeds per scope, 480 s renovate, `os.clock`).
Lune runs the same Luau code as a Roblox server, but without the engine, so treat these as state-only
costs and a lower bound. Snapshot size is the JSON encoding of `HouseState:snapshot()`; the real remote
payload uses Roblox serialization and will differ.

| Measurement | Kitchen | Living | Bath | Expected |
|---|---|---|---|---|
| Bot plan per bot (mean / p90 / max, ms) | 58 / 141 / 226 | 60 / 94 / 116 | 31 / 47 / 59 | about 200 |
| Apply a whole bot plan to a house (mean / max, ms) | 1.8 / 4.3 | 2.3 / 5.0 | 1.2 / 3.3 | n/a |
| Actions per bot plan (mean) | 27 | 38 | 22 | n/a |
| Snapshot size, fresh house (KB) | 17.5 | 17.5 | 17.5 | about 18 |
| Snapshot size, end of bot plan (KB) | 17.9 | 17.9 | 17.7 | about 18 |

`HouseState:editWall("remove", "w_dining_kitchen")` (the load bearing run) takes 0.9 ms mean (max 3.2),
undo 0.2 ms, redo 0.2 ms; the snapshot after it is 17.6 KB. The expected 21 ms per EditWall must
therefore be in the engine side (`HouseService` shell and model sync), which I could not measure.

Notes:
- A bot plan reaches 226 ms in the worst kitchen seed, so the "about 200 ms" expectation holds for the
  worst case, not the mean. `BotService` plans one bot per frame, so a worst case plan is one visible
  hitch at renovate start (engine frame cost still to measure).
- The snapshot is almost constant (17.5 to 17.9 KB), so every action sends about 18 KB to the owner.
  Nearly all of it is the house itself, not the edits. A diff would cut this a lot if it matters on phones.
- No phase 4 performance numbers exist in `docs/plans/reports` (searched for frame time, memory, MB, fps),
  so there is nothing to compare against.

## Still to do (needs Studio on fd1a110)

- Rojo sync check of every `src` script (Studio checksums vs disk).
- Server MicroProfiler: planning per bot in engine, applyPlans at renovate end, EditWall cost, snapshot as sent.
- Client: frame time and memory with 12 furnished houses, part and instance counts, cost per wall edit.
- Scripted shell check: build a house, apply a removal and a new wall by calling the server modules, check
  floors, walls and Full_n flaw marks against the data (`tests/engine/HouseBuilder.engine.luau` covers
  part of this and was run in cloud in task 13).
- All in-game checks in the task 15 list: Ari.
