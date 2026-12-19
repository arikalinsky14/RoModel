# Phase 5 task 16c brief: Ari's Studio notes, walls and structure (2026-12-18)

Owner: luau-implementer. Review: reviewer (Opus; server rule change). Report: docs/plans/reports/phase5-16c.md.
Keep decision 16's mode table in docs/plans/phase5.md (update it for item 4). Hard rules in CLAUDE.md
apply (server checks everything; no explanatory text; touch first). Never use em dashes.

1. **Floor items no longer block wall removal** (amend decision 11 in docs/plans/phase5.md, server +
   pure). Today `WallEdit.firstBlocked` refuses removing `w_living_entry` in the living scope because
   start item `l4` (armoire_oak, a floor item placed against that wall, `wall("l4", ..., "w_living_entry",
   "a", ...)` in House1994.luau) fails Grid.check once its wall is gone. New rule: an item whose mount
   is the floor (anything not hung: not mount "wall"/upper cabinets/prints/shelves/mirrors, not
   "doorway") keeps its position and simply loses its wall reference (it becomes free standing) when
   its wall is removed or moved; the edit is not refused for it. Hung items still refuse `occupied`.
   Make sure saved placements, undo/redo and the bots stay consistent (undo restores the wall ref).
   Spec: removing w_living_entry in the living scope succeeds with l4 in place; a hung item still
   blocks; undo restores l4's wall ref.
2. **New wall invisible** (Ari: "I built a wall but it was invisible and only affected the floor
   highlights"). Find why an added run (`w_add_N`) shows no parts on the client: HouseBuilder.update for
   added runs, the client Cutaway (does it pick up Wall_ models added after start; does a newly added
   run get cut to nothing or hidden; transparency), streaming. Fix the cause; extend
   tests/engine/HouseBuilder.engine.luau to assert the added run's parts exist, are visible
   (Transparency < 1) and full height before any cutaway. Note the root cause in the report.
3. **Outline ignores stray walls** (src/shared/camera/CellOutline.luau from 16b): wall cells whose
   both faces belong to the same scope room, or to two scope rooms, are inside the outline, so a free
   standing wall inside a room draws no extra loop. Rooms still split only when a wall fully closes a
   component (RoomGraph already uses 4-connected floor cells; keep that, add a spec that a wall with a
   gap of at least one cell does not split a room, and that a closed loop with a doorway does).
4. **Structure tab in the catalog** (Ari: "I don't love that the wall features are in a different
   place than the build menu"). Remove the separate wall tool button. The catalog gets a tab
   "structure" (icon only, like other tabs; CatalogTabs) whose cards are: "Wall" (arms wall drawing,
   same as the old wall tool's press and drag), and the door items (category door). Selecting a wall
   face in idle mode (tap a wall) shows ONE action row: its usual surface tiers (paint, wallpaper,
   etc.) plus the structural actions that apply (remove, cut door, close door, move) from WallModel,
   with the same costs, dimming and pulses. Keep touch first, name tags on press and hover. Update
   the mode table rows accordingly.

Done when: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes; specs
for 1 and 3; engine spec updated for 2 (the controller runs `python3 scripts/engine_test.py`);
commit on claude/project-thread-88zi52, do not push.
