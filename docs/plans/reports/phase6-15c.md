# Phase 6 task 15c: fixes from the Studio recheck (14b)

BASE 383b305. Six commits, one per fix. `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes (all steps, Lune 914 specs). Nothing was run in Studio (no Studio in this session), so fixes 1, 2 and 6 need a recheck by eye and by frame log.

## Fix 1: doors in the first house (commit 5d609f3)

Root cause not provable without Studio. What the code showed: the first house waits in its before view, so its walk starts on the clone and the real doors are swung once, at the before to after switch. `ShowcaseTour` swung the leaves exactly once per switch from whatever path was ready at that instant: if the path was nil the doors were restored and never retried, and if the real house's items or poses changed after the single swing (late arrival, a rebuild of the own plot) the leaves stayed closed.
Change: `DoorSwing.apply` now returns the item count and remembers the swung pivot; new `DoorSwing.stale(furniture, count)` says whether a swung leaf was moved back or the item count changed. `ShowcaseTour.syncWalk` runs every frame while walking: it takes the path of the house on show (cache), points the camera at it, and swings again when the path, the house shown (clone or real) or the items changed, or every 0.5 s when stale. This applies to every slot, the first included. No pure part changed, so no new Lune spec; `TourDoors` (pure) is unchanged and already covered.
Recheck needed: first house of a showcase, `swung` should be 2 from about 3 s in.

## Fix 2: frame hitches (commit 28a69e4, made after the doors commit 5d609f3)

Sliced to about 4 ms a frame (os.clock checks, coroutine yield, or `task.wait()`), or cached. Expected cost per frame after the change is estimated, not measured.

| Step | Before | Now |
|---|---|---|
| `TourPath.build` for the next house (after path and before path) | one 78 to 87 ms frame each (suspect) | `Options.tick` callback inside the grid build, A* (every 256 pops), stand point scans, densify and the room loops; `ShowcaseTour.prepareNext` runs it as a coroutine, 4 ms a frame. Pure, results identical (new spec). Residual: `HouseGeo.build`/`HouseGeo.shared` and `EditsCodec.decode` before it are single calls |
| Path of the toured slot (`PREBUILD`, `PREBUILD_OTHER`, DATA_WAIT retries) | built in one frame | `pathSliced`, same slicing; the camera keeps orbiting until the path exists |
| `zoneOf(nextPlot)` | at the switch | own prepare step, cached per edits text |
| `BeforeView` clone build (room copy, part moves, furniture assembly, flags) | staged in one frame | coroutine, `pause()` per part, 4 ms a frame (`prepare` is now called each frame until true); `show()` finishes a half built job synchronously if needed |
| Real plot part list for hiding (`setReal(true)` descendant walk) | at the switch | collected inside the clone job, reused at `show()` unless Room or Furniture child counts changed. The set of LocalTransparencyModifier writes stays at the switch (about 3 to 6 ms for a few thousand parts, not sliced on purpose: slicing would show both houses for a frame or two) |
| Clone destroy (`release`, `discard`) | `Destroy` of the whole container | container unparented, pieces destroyed 4 ms a frame on Heartbeat |
| `LightController.setViewed` descendant walk | at the switch | `LightController.warm(plot, 4 ms)` ahead (the entry keeps DescendantAdded and Removing watchers), `setViewed` adopts it; `forget` when the tour leaves the house. `GetDescendants` itself is one call (a few ms) |
| `Cutaway.start` wall reading (`reconcileOnce`) | all walls in one frame | reads walls for 4 ms, evaluates what it has so far, `task.wait()`, continues. Visible side effect: walls not yet read stand for 1 to 3 frames at slot start |

Not fixed: the 99 ms at tour start (the first house has no lead time to prebuild in), `BeforeView.show()` parenting the clone container into Workspace in one frame, and `Cutaway.stop/start` costs beyond the wall reading. If 14b style logging still shows spikes, the next candidates are the container parenting and `HouseGeo.build`.

## Fix 3: ceiling stain decal (commit 94a57a0)

`scripts/upload_materials.py` now writes `assetId` (Image id) into `MaterialDecalAssets.luau`; comments in the script and `SurfacePainter` fixed; module regenerated from `art/out/uploads.json` with no upload (`ceiling_stain` 132494525401268). The module now equals `MaterialAssets`, kept as its own file so `SurfacePainter` keeps its name. Only user: `SurfacePainter` (ceiling stain), which wants the Image id. `python3 -I scripts/upload_materials.py --self-test` fails on an old assertion (expects 16 material ids, there are 25); it failed the same way before this task and is not part of check.sh. Not touched.

## Fix 4: ceiling selection survives leaving eye mode (commit 31ec4a0)

Cause: Main called `SelectionController.clear()`, which drops the outline but leaves the HUD mode "selected", so the belt stayed. Now `SelectionController.select(nil)` (HUD back to idle). Mode table row updated in `docs/plans/phase6.md`. No pure part, no spec.

## Fix 5: walks fill the slot (commit 272a17c)

`TourPath`: `at()` slows a short route down to `MIN_SPEED` 0.35 m/s (new `slowTime`), then holds the position and sweeps the look direction at 20 deg/s (turn sign seeded, new `Path.turn`) instead of a frozen hold. Start point: a seeded floor cell of the first room (clearance 0.35 m where the room allows) replaces the entry door point, so the first sample is the start and the 1 m past the door jump is gone (`entryStart` removed). Scrambled the first random output, since the generator's first output is linear in the seed. Specs: slot fills the time, look-around turns 20 deg/s with the same direction, no cut at the start (first step under 0.2 m for every scope and seed), bath routes differ across slots 300 to 303, tick spec (fix 2).
Note: the old first-frame "21 stud cut" is not in the path itself (max sample step 0.14 m before and after); it was most likely the before to after path switch. Before and after paths of one slot still differ when the house was edited, so that cut remains by design. Bath variety is modest (start cells within a small room differ by 0.2 to 0.5 m, route length and laps differ); the mirrored route option was not used because the route must end facing the focus.

## Fix 6: ceiling refinish chips (commit 48d7944)

New pure `src/shared/ui/ChipLook.luau` (spec `tests/shared/ChipLook.spec.luau`): ceiling chips tile the texture at 66 percent of the chip (about one tile across, was 30 percent) on a darker warm grey backdrop (#8A8478) with the map 12 percent transparent so the relief reads; walls and floors unchanged. Real colour stays where the chip has a colour (ImageColor3). `OptionPicker` uses it. Smooth has no texture and stays a plain chip. Not checked by eye.

## Concerns

- Fixes 1, 2 and 6 are unverified in Studio; 14b style recheck needed (door `swung` counts, frame log at house changes, chip look on the phone emulator).
- Fix 1 root cause is inferred; the new sync covers the candidate causes (nil path at the switch, late items, re-posed leaves) rather than one proven one.
- `LightController.setViewed(clone)` is called with the clone's Room, not the container, so the before view probably lights nothing (furniture sits in the container's Furniture). Left as is (not in scope, "do not change what is shown").
- Files outside the brief list touched: `scripts/upload_materials.py`, `docs/plans/phase6.md`, `src/client/camera/Cutaway.luau`, `src/client/lighting/LightController.luau`, `src/client/round/BeforeView.luau`, `src/client/round/DoorSwing.luau`, `src/client/Main.client.luau`, `src/shared/ui/ChipLook.luau`, plus the specs listed above.

## Round 2 (Opus review changes)

Commits: 92de1ee (items 1 to 5, 7, 8 and nits), aeba1df (item 6, the LightController bug, on its own).

1. `Cutaway`: the first reconcile after `start` reads every wall in one go (`firstRead` flag set in `start`, consumed by `reconcileOnce`), so no frame shows unread walls at a house start. Later reconciles still slice. This replaces the "walls not yet read stand for 1 to 3 frames" side effect noted under Fix 2. The cost is that the first wall read of a house is again one frame (not measured).
2. `ShowcaseTour.reconcile`: when `wantBefore` is already true at the cut, the real room's `setViewed` and `cutawayOn` are skipped (the before block sets up the clone instead).
3. One per-frame deadline: `frameEnd = os.clock() + SLICE` is set once at the top of `reconcile`; `runSlice`, `pathSliced`, `BeforeView.prepare(plot, origin, deadline)` and `LightController.warm` (remaining time) all use it, about 4 ms in total. A step whose time is already spent still advances to its next yield point, so nothing stalls.
4. `PRELOAD_TAIL` 4 to 8 s.
5. `BeforeView`: a `Watch` per clone (DescendantAdded on the real Room and Furniture, connected before the part list is collected) marks the cached list dirty; `show()` collects again when dirty or when child counts differ. Disconnected on release and discard.
6. LightController bug: `setViewed` now gets the clone container (`cloneRoot`), where the start items live, not the clone's Room. `BeforeView.containerOf(plot)` is new; `prepareNext` has a step 6 that `LightController.warm`s the staged container, and `clearTour` forgets it with the plot's entry (`lightsOf` now holds a list per slot).
7. Bath variety spec now also requires two slots' start points at least 0.3 m apart. It already passes with the current `TourPath` (no change needed there).
8. `DoorSwing`: door candidates per Furniture folder are cached (ChildAdded and ChildRemoved mark dirty; a child without ItemId keeps it dirty), `DoorSwing.warm` lists them in `prepareNext` step 5, `apply` only reads the list. Weak keys, so a destroyed folder frees its entry.

Nits: local `after` renamed `paths`; `liveJobs` is `{ [string]: Job }` with `type Job = { job: thread? }` (`runSlice` takes a Job); the always-true `entered` is folded into an if/else in `TourPath`; the commit-order sentence under Fix 2 is corrected.

Design decision (Opus): the cut at the before to after switch 1 s into the walk is accepted as the intended compare cut and left as is.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes (941 unit tests). Nothing was run in Studio; the 14b style recheck (frame log at house changes, before view lit, no unread walls at a house start) is still due.
