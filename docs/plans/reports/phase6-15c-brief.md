# Phase 6 task 15c brief: fixes from the Studio recheck (14b)

Owner: luau-implementer. Review: reviewer (touches the showcase flow). BASE 383b305.
Read first: docs/plans/reports/phase6-14b.md (findings), phase6-15.md (last round), docs/plans/phase6.md (decisions, mode table).
Report: docs/plans/reports/phase6-15c.md. Done when `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes, plus new or updated Lune specs for every pure change.

## Fixes

1. **Doors in the first house of a showcase never swing.** Houses 2 to 4 work. Find why slot 1 skips the TourDoors / DoorSwing step (first house starts from the before view, or the slot-1 path comes from a different code path than prepareNext). Make every slot, including the first, open the doors its path crosses and close them at the overhead. Pin it with a spec on the pure part if there is one.

2. **Frame hitches at house changes (64 to 128 ms, target under 33 ms).** p50 is fine; only single long frames. Suspects in 14b: `BeforeView.prepare`, `ShowcaseTour.prepareNext` (one 78 to 87 ms frame about 5 s before a change), `LightController.setViewed` (descendant walk), Cutaway start and `setReal` at the switch, plus 99 ms at tour start. Time-slice the heavy work: budget about 4 ms per frame (os.clock checks, `task.wait()` between chunks), so clones, path builds and light scans spread over several frames during the previous house. Cache what can be cached per plot (light lists, door lists) instead of walking descendants at the switch. Do not change what is shown. In the report, list each step you sliced or cached and its expected cost.

3. **Ceiling stain decal does not load.** Runtime says "Asset type does not match requested type" for 133442516258973. `scripts/upload_materials.py` writes the Decal asset id (`decalId`) into src/shared/reno/MaterialDecalAssets.luau, but `Decal.Texture` at runtime needs the Image id (`assetId` in art/out/uploads.json). Fix the generator to emit the Image id, fix its comments, regenerate the module (no re-upload needed; use the ids already in uploads.json). Check every user of MaterialDecalAssets still wants the Image id.

4. **Ceiling selection survives leaving eye mode.** With a ceiling selected in eye mode, zooming out to dollhouse keeps the belt up with ceiling tier costs. Leaving eye mode must clear a ceiling selection (belt hides, outline gone), like any other mode exit in the mode table. Add the row to the plan's mode table if missing.

5. **Short walks hold still for most of a 15 s house; bath routes identical in all four houses.** Decision (Opus): the walk should fill the slot. When the route at 0.7 m/s finishes early, slow down to as low as 0.35 m/s, and if still short, end with a slow seeded look-around (yaw sweep, about 20 deg/s) instead of a frozen hold. Seed the start point and direction from the existing seed (round*100+slot) so small zones (bath) still differ per house: pick among stand points, mirror the route, or start from the other end. Remove the first-frame 21 stud cut (start the walk at the first stand point). Keep TourPath pure and deterministic; update its specs for: slot fills the time, two slots in a small zone differ, no jump at start.

6. **Ceiling refinish swatches look the same at phone size.** Knockdown and popcorn chips both read as a pale square. Make the chip show the pattern: larger texture scale in the chip (show a few blobs, not a tile of fine grain) and a slightly darker shade behind it so the relief reads. Keep the real colour where the chip shows colour. No text labels (hard rule 3).

Not in scope: pendant globe look (taste call for Ari).

Commit each fix separately with a clear message, push to claude/project-thread-88zi52.
