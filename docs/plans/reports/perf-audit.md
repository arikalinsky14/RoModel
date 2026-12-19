# Phone performance audit (about 125 catalog items, whole house, 12 plots)

Measured 2026-12-19 on branch claude/project-thread-88zi52 (head 070a7f1). Specs and tools:
`tests/engine/Perf.engine.luau`, `tests/engine/PerfAssets.engine.luau` (run with
`python3 scripts/engine_test.py --filter Perf`), `art/tools/meshstats.py` (run with
`bash scripts/blender.sh --background --python art/tools/meshstats.py -- art/out .cache/meshstats.json`).

What the cloud can and cannot tell us: it counts instances, parts and triangles exactly and gives
total server memory. It cannot give phone GPU time, frame rate or client memory. Those need a real
phone, so every "fine" below means "inside the load-speed rules and well under common Roblox mobile
guidance", not "measured at 60 fps".

## Meshes (307 pieces, 125 catalog items)

| Measure | Result |
|---|---|
| Triangles, all 307 piece meshes together | 118,508 (163,670 unique vertices) |
| Estimated Roblox mesh data, all pieces | about 8.0 MB (40 bytes per vertex + 12 per triangle); FBX sources total 6.8 MB |
| Largest single mesh | acc_credenza_case, 2,352 triangles (limit 20,000) |
| Catalog items | average 1,063 triangles, median 968, 90th percentile 2,004, max 2,836 (curtains_240); cap is 3,000 |
| Items over the 3,000 cap | 0 |
| Visible parts per item | max 6 plus one hitbox (Assembler spec checks all 125) |
| Average parts per item | 4.2 including the hitbox |
| Loading all pieces on the server (PieceLoader, 8 in parallel) | 307 of 307 loaded in 7.7 to 11.2 s |

The heaviest families by estimated bytes: decor 0.96 MB, living 0.90 MB, kitchen 0.54 MB, smalls
0.53 MB, cabinets2 0.48 MB. The heaviest single pieces are plant leaves (leaves_silk 5,248 vertices,
leaves_fiddle, leaves_pothos) and the credenza case. Nothing here breaks a rule.

## House and lobby (cloud engine, real server)

| Scene | Instances | Parts | Notes |
|---|---|---|---|
| One house and lot, empty | 633 | 567 (8 wedges) | walls are 15 to 39 parts each, 39 wall models; lot 26; floors 26; ceilings 14 |
| 12 houses, empty | 7,608 | 6,804 | build time 0.28 s total; server memory +23.5 MB |
| 12 houses plus 40 items each | 10,105 | 8,821 | +8 MB |
| 12 houses plus 80 items each | 12,604 | 10,840 | +10.5 MB, 3,076 of them MeshParts with real meshes |

Server memory for the full 12 plot, 80 items each lobby is about 45 MB above an empty server, plus
about 12 MB once the 307 piece meshes are loaded. In one plot, 80 items average about 85,000
triangles. All 12 plots at that fill would be about 1.0 million triangles, but only the plot in
view is ever drawn by the dollhouse camera or the tour.

## Findings, worst first

1. **All 12 plots are `Persistent`** (`PlotService.luau:108`). Streaming is on, but a persistent
   model is never streamed out, so every phone holds all 12 houses (about 6,800 plain parts, plus
   up to 80 items per plot) for the whole round. It is the largest single lever and the only
   finding that is not already fine. Not changed in this PR: the showcase tour, before view and
   voting read other plots from the client (`ShowcaseTour.luau:70`), so making plots streamable
   also needs the server to call `RequestStreamAroundAsync` on each tour step, and that has to be
   checked in Studio with a phone camera. Proposed follow-up below.
2. **House walls are most of an empty plot's parts (floors 26, lot 26, ceilings 14; the rest is walls, trim and roof).** Each wall run is split into Full and
   Stub segments, per-face skins and trim pieces so painting and the cutaway work. Merging them
   would break per-surface painting, so it is left alone. 567 parts per house is small enough that
   it only matters because of finding 1.
3. **The 307 piece meshes replicate to every client** through `ReplicatedStorage.Assets.Pieces`
   (about 8 MB of mesh data). That is fine for the download, but the client holds all of them in
   memory even when a round uses 20 items. Loading is already off the critical path on the server.
4. **Item and mesh budgets are healthy.** No item is over 3,000 triangles or 6 MeshParts, so no
   mesh was decimated or re-uploaded. The top 15 meshes by size save under 25,000 triangles in
   total, which is nothing next to finding 1, and each re-upload risks a look change Ari has to
   review. Plant leaves are the only meshes worth a later pass.
5. **Lights are already capped** by `LightController` (client side, nearest first, shadows off), so
   no change is needed there.

## What changed in this PR

Measuring tools and guards only, no game code and no asset changes:

- `tests/engine/Perf.engine.luau` builds 12 plots, then fills them with 40 and 80 items, prints the
  `PERF` lines above and fails if one empty house passes 3,000 parts or the 12 plot, 80 item scene
  passes 40,000 parts.
- `tests/engine/PerfAssets.engine.luau` loads the real uploaded pieces the way the game does, fails
  if any piece does not finish loading in 150 s, and prints memory and counts for the real mesh
  lobby.
- `art/tools/meshstats.py` writes per-piece triangles, vertices and estimated bytes to
  `.cache/meshstats.json`.

## Suggested follow-ups (need Ari or a Studio session)

1. Stream plots: make non-own plots `Atomic` instead of `Persistent`, set a streaming radius that
   holds one plot, and have the server request streaming around the plot a tour or before view is
   about to show. Expected result: a phone holds about 1 of 12 houses outside the showcase. Needs a
   Sonnet Studio pass on the tour and voting flow.
2. A real phone measurement once, with the Developer Console (memory by tag, frame time) in a bot
   round with 12 plots. This is the number the cloud cannot give.
3. Optional: lighter leaves meshes for the three plant pieces if the phone number is tight.

## Update: plots now stream (follow-up 1, code in this PR)

- Plots use `PersistentPerPlayer` instead of `Persistent`. A plot is held by its owner always, and by
  every player whenever `RoundTuning.plotsShared(phase, secondsLeft)` is true: every phase except
  renovate, plus the last 25 s of renovate so the showcase tour finds all houses streamed in.
  `PlotService.setShared` applies it; `RoundService` calls it on every phase change and each
  heartbeat during renovate. New players are added to the plots they should hold.
- Workspace `StreamingTargetRadius` 256 and `StreamingMinRadius` 64 (plots are 520 studs apart and
  each player's `ReplicationFocus` is their own floor), so neighbours stay out of range in renovate.
- Expected effect: during the 8 minute renovate a phone holds 1 of 12 houses (about 570 parts
  instead of about 6,800) and the other houses' furniture.
- Not verifiable in the cloud (no players): needs a Studio session with 2 or more clients. Checks:
  (1) renovate: `workspace.Plots` on a client holds only its own `Plot_n`; (2) 25 s before renovate
  ends the other plots appear; (3) the showcase tour visits every house with no pop-in or pause;
  (4) results, then the next round's renovate drops them again; (5) a player joining mid-renovate
  gets their own plot and, when shared, the others.

### Streaming gap fix (Opus review of the whole branch)

The tour read `Plot_n` straight from `workspace.Plots` and treated a missing plot as "owner left", so a
plot that had not streamed in yet would have been skipped and its vote bar entry marked inactive.
Fixes: (1) the server asks Roblox to stream each other plot around every player (`RequestStreamAroundAsync`,
one per plot) as soon as plots become shared and for players who join while shared; (2) the client
`ShowcaseTour` counts a plot as gone only once it was seen and vanished, or 30 s after the tour began.
A plot is a whole model when it arrives (PersistentPerPlayer models stream atomically), so floorRects,
zoneOf, DoorSwing.list and LightController.warm, which run only on a plot `plotOf` returned, see all of it.

### StreamOutBehavior (Studio recheck, 2026-12-19)

The recheck showed plots never unloaded: the default StreamOutBehavior only streams out when the device
is low on memory. `default.project.json` now sets `StreamOutBehavior` to `Opportunistic`, which streams
out whatever is beyond the radius. In a throwaway Studio window that setting made renovate hold only
the own plot, with all plots back 25 s before the showcase.
