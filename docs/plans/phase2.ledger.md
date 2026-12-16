# Phase 2 ledger

Branch: `claude/nice-gates-szlgef` (the cloud session requires this name; it stands in for
`phase/phase2`, created from main at 8225956). Plan: `docs/plans/phase2.md`.

| Task | Status | Base | Commit | Notes |
|---|---|---|---|---|
| 0 | done | 8225956 | (this commit) | roadmap excerpt written by main |
| 1 | done | b3b3f60 | 8c08f3c | reviewer APPROVE. Plan amended: task 5 makes `Wall.room` required (task 1 left it optional); tasks 7 and 11 say `copy` must carry the new placement fields; RoomDef comment reworded. Nit for later: empty snapshot literal repeated 5 times. |
| 2 | blocked | 22e98ab | 6b78e0b (report only) | `curl https://api.wally.run/v1/package-metadata/jsdotlua/react` -> `curl: (56) CONNECT tunnel failed, response 403`; proxy: `api.wally.run:443 - connect_rejected, HTTP 403 (this session's network settings don't allow this host)`. Needs api.wally.run allowed or `wally install` on Ari's PC. Tasks 14 to 21 (React UI) wait on it. |
| 3 | done | 8c9e185 | 3c341fd | sonnet-review APPROVE. Slide yaw sign -dx (as mouse orbit), unchecked on device. Studio check: none. |
| 4 | done | 2a54bc0 | cc60650 | sonnet-review APPROVE. Studio check (667x375 touch, 1920x1080 mouse, HUD area under 25%) collected for task 22. |
| 5 | done | a68e792 | a858351 | reviewer APPROVE. Nits folded into task 6: rename TestRoom locals and CameraMath 'room' params to zone, CutawayMath header notes the interior line is the owning room's face, one TestZone yaw-45 cutaway case. |
| 6 | done | d9f6d0f | aff8e4c | sonnet-review APPROVE. Cutaway re-evaluates on every pose change (superset of the brief's trigger, writes only on goal change). RoomBuilder assumes two rooms (revisit in phase 3). Studio check collected for task 22. |
| 7 | done | e6ebb97 | 29a9bcd | reviewer APPROVE. Folded into task 8: one shared span helper (Grid.spanInFace) for Grid and PlaceMath, comment fixes (Grid:222, PlaceMath.spec:81), client runs Grid.check on the snapped placement before showing a snap. |
| 8 | done | a15c569 | cb083e7 | reviewer CHANGES x2, then APPROVE (round 2 read by controller). Plan decision 6 amended: rotate of a wall item steps off the wall (PlaceMath.rotateOffWall); re-snap suppressed after rotate or nudge-away until drag, tap or click. A rotate with no fit is silent (no shake exists yet; reuse task 16's shake later). Studio check collected for task 22. |
| 9 | done | 9f252ea | 674dadd | reviewer APPROVE. Should-fixes folded into the task 11 brief (renovate rejects item replace/remove, reface check needs applyFront ok, Target type, Recipe tests to Recipe.spec); Recipe.resolve note added to task 12; clean-lock good glyph note added to task 16. Palette shape is { list, byId } with surfaceReplace.wall/.floor. |
| 10 | done | 86051d6 | 7ff61d4 | reviewer CHANGES (tests only), round 1 read by controller, one dropped assertion restored. Rounding is per tier cost. ZoneDef gains optional budget/startItems/startSurfaces/fixes. Nit for phase 3: Budget.unfixedIds reads TestZone.fixes directly. |
| 11 | done | 2ed86fa | 15a5f9f | reviewer APPROVE. Should-fix (mixed history-cap test) and nits folded into the task 13 brief. Undo of a replace returns the old id, redo the new id. |
| 12 | done | c947042 | 32d4159 | sonnet-review CHANGES (painted-over stain drew the blotch), one-line round read by controller. Look.surface takes {kind, cond, flaw, reno, color, material}: task 13 merges StartSurface colour/material. Studio check (flaw visuals, SurfacePainter thin-axis assumption) collected for task 22. |
| 13 | done | bcd030e | 654a81c | reviewer CHANGES (history-cap test lacked item replace/clean), round 1 read by controller. Lazy expiry check in each remote plus the 1 s Heartbeat. Studio check (RenovateSeconds 30, time_up on every remote, surface colours) collected for task 22. |
| 2 | done | b89ebac | c13c132 | rerun after api.wally.run was allowed. sonnet-review APPROVE. react and react-roblox 17.2.1, wally 0.3.2, Packages vendored (2.9 MB). No wally-package-types (proxy 403), so no React.Element alias. Studio check (ReactHud exists, no require errors) collected for task 22. |
| 14 | done | 2fbe73b | a552474 | sonnet-review CHANGES (state not frozen), round 1 read by controller. Pure store in src/shared/ui/Store.luau; Store.CLEAR unsets fields; Hud.Mode still lacks previewing/locked (task 16 adds previewing). Icon story behind IsStudio + Workspace IconStory, screenshot collected for task 22. |
