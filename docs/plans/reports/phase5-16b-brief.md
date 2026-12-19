# Phase 5 task 16b brief: Ari's Studio notes, client (2026-12-18)

Owner: luau-implementer. Review: sonnet-review. Report: docs/plans/reports/phase5-16b.md.
Keep the mode table in docs/plans/phase5.md (decision 16). CLAUDE.md hard rules apply (rule 3: no
explanatory text; a one-word name tag is fine). Never use em dashes.

Ari's words: "Back wall is going half-height all together; can we compartmentalize? Also the fix
list is not collapsible by clicking. When mouse hovers over item it should say what button does.
[Living/entry round] the orange is separately highlighting the two rooms and leaving them locked;
should really be a continuous orange box."

1. **Cutaway per room span** (src/client/camera/Cutaway.luau, pure math in CutawayMath if it
   exists): a long run that borders several rooms (for example the back exterior wall, or an
   interior run with face pieces `wall_<run>_<side>@<room>`) must not drop to a stub along its
   whole length. Cut only the stretch of the run that lies in front of the room in view (the
   focused room per decision F13 / 14); the rest of the run stays full height. Runs are built by
   HouseBuilder as Full_n / Stub_n parts per span between openings; if a run's parts do not split
   at room boundaries, split the cut by part, or add split points at room boundaries in
   HouseBuilder (keep part count low; engine spec tests/engine/HouseBuilder.engine.luau must still
   pass logically). Mounted items follow the stretch they hang on. Pure helper + Lune spec for
   "which spans of a run are cut for a focused room".
2. **One scope outline** (src/client/camera/RoomMarks.luau): instead of one outline per scope room,
   draw one continuous outline around the union of all scope rooms' floor cells (doorway cells
   between two scope rooms count as inside; walls between scope rooms are inside too, so the
   living/entry pair reads as one area). Pure helper that turns a cell set into boundary segments
   (merge collinear segments), Lune spec (two rooms sharing a wall with a door give one loop; an
   L shape; a hole). Pulse behaviour unchanged.
3. **Fix list collapses** (src/client/ui/react/TodoPanel.luau and its header in TopBar if that is
   where it sits): tap or click the panel header toggles collapsed (rows hidden, header with the
   count of fixes left stays). Touch first. Remember per session only.
4. **Hover name tags** (src/client/ui/react/ToolButton.luau and every icon button that already
   shows a name tag on press: belt tools, wall tool and its actions, catalog button, top bar
   buttons): with a mouse (`UserInputService.PreferredInput` is KeyboardAndMouse), MouseEnter shows
   the same name tag the press shows, MouseLeave hides it. No new text beyond the existing names.

Done when: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes, new
specs pass, commit on claude/project-thread-88zi52 (do not push).
