# Phase 6 task 15d brief: last recheck items (14c)

Owner: luau-implementer. Review: reviewer. Read docs/plans/reports/phase6-14c.md and phase6-15c.md first.
Report: docs/plans/reports/phase6-15d.md. Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.

1. **Spikes at every house cut (39 to 85 ms) and at tour start (71 to 121 ms).** Nothing mid-house now. Find what
   still runs in the cut frame (14c and the 15c reviewer list: container parenting of the staged clone into
   Workspace, `setReal` transparency writes, `HouseGeo.build`, Cutaway first full read, LightController.setViewed,
   DoorSwing.warm results being applied, TourCamera setup). Move each to the previous house's lead time where
   possible (parent the clone early but hidden, e.g. far below the lot or with all parts at LocalTransparencyModifier
   1 set while building; precompute setReal target lists; build HouseGeo ahead). For tour start: start the prep at
   the start of the showcase phase change notice (results of the renovate end) or during the 2 s overhead of house 1,
   whichever exists, so house 1 also gets lead time. Write in the report a table of what runs in the cut frame
   before and after, with your estimate per step.
2. **Bath routes all look the same.** The bath is about 1.5 x 2 m, so position cannot vary much. Vary the VIEW
   instead: seeded choice of start facing (for example toward the vanity, the tub, or the window), seeded look-around
   direction and pitch (some houses look up at the ceiling for a moment), and for small zones a route that can
   extend into the adjacent hall when the hall is visible. Spec: in a small zone, at least 3 of 4 slots differ in start
   yaw by 45 degrees or more.
3. **Walk speed.** Two living walks ran at 1.1 m/s (target 0.7, cap 1.2). Keep 0.7 m/s as the normal speed; only
   go above it when the route is longer than the slot and say how often that happens in the house. Prefer a shorter
   route (drop the farthest stand points) over walking faster. Spec it.
4. **Ceiling chips: knockdown vs popcorn still look alike at phone size.** Make them clearly different without
   text: knockdown chip = a few large soft blobs (draw the chip from a 2 x 2 tile crop or a dedicated chip image if one
   is cheap to bake from the existing art; say which), popcorn = dense fine dots with a darker shade, smooth = flat.
   If a baked chip image is needed, bake it in art/ with the existing material scripts and upload with
   scripts/upload_materials.py (the Open Cloud key is set as a network secret in this session).
5. **Debug attributes persist in the place file.** RoundFast and RenovateSeconds were set as workspace attributes
   by debug actions and got saved in Ari's local place. Make the server clear its own debug workspace attributes on
   start (unless set by a Studio-only test flag) so a saved place never ships fast rounds. Spec the pure part.

Commit each item separately, push to claude/project-thread-88zi52 (pull and merge if rejected).
