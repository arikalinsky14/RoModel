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
| 15 | done | 2bf433e | 3d8663c | sonnet-review CHANGES (hook order, haptic seed, unmount guard, touch hover), round 1 read by controller. Shows the barState word (Under/Near/Over) per decision 13: taste item for Ari in task 23. Track spans 1.25x budget with a tick at 1.0. Haptics.confirm not wired yet (tasks 18, 21). Studio screenshots collected for task 22. |
| 16 | done | e62a7e7 | 11037c3 | sonnet-review APPROVE. Plan amended: clean stays open on s3 (worn frame). Should-fixes folded into task 18 (previewing confirm/cancel/compare wiring, belt gating while previewing, onReplace, scroll works into view, R cap and binding, canvas padding). Studio screenshots collected for task 22. |
| 17 | done | 69e43ba | 12f2893 | sonnet-review APPROVE. Tap-while-previewing rule added to the task 18 brief. Items behind a wall from the camera are not selectable (nearest hit). Studio check (wall highlight while Full fades) collected for task 22. |
| 18 | done | d9738a6 | 81c299a | reviewer (Opus) CHANGES: replace never selected the new item, client surface preview destroyed server Flaw parts, stale pick-to-replace after drawer close, locked snapshot left an in-flight placement ghost; also unused ModeTable removed, Enter bound in previewing, public cancel renamed forceRestore. Round 1 read by controller. Follow-up: placement never sets ghostCost, so a placing or Replace ghost shows no landing segment on the budget bar (decision 23). Studio check (single outline during item preview, surface marks) collected for task 22. |
| 19 | done | 8ac2327 | a238f56 | sonnet-review APPROVE with should-fixes, round 1 read by controller: blotches only on Full and follow Cutaway fade, interior face only (from wall normal), first snapshot seeds reveals without playing (rejoin), report and draft receipt exclusive, fixed label width. Studio check (open report on both sizes, ticks after each fix, reveal face and once-only) collected for task 22. |
| 20 | done | 2fd0519 | 3e5ae5b | sonnet-review CHANGES: hover showed world info through React panels (new GuiHit helper shared with Hud), lockHeld could swallow a later tier tap; also long-press cancels on drag, shared Metrics and useViewport. Round 1 read by controller. Extra files: UiStore (typed info), Icons, ToolBelt, Hud, TopBar, OptionPicker. Studio check (hover s3 and wall_K_W card, card position at 667x375, touch emulator branch, belt lock card) collected for task 22. |
| 21 | done | 024782c | 09c7b41 | Combined with the end-of-phase review (Opus). Task 21 APPROVE. Whole branch CHANGES: client still editable after lock (catalog pick, tap-select then R, undo/redo lit); fixed in 52cc2af with Hud.setLocked, tap guard and gated undo/redo. Same round: GuiHit for placing hover, shared react Icon, shared Viewport cut (Metrics.isBig), Theme.blueprint, Remove haptic, chip tap closes receipt (UiStore.receiptOpen). Read by controller. Checker on the whole branch: all pass, no em dashes, all new files strict. Studio checks (chips vs budget bar at 667x375, chip flip and cutaway, post-lock inputs, haptics on device) collected for task 22 and 23. |
| 22 | done | 68d1fea | e14a108 | Studio pass on Ari's PC (main session on Sonnet). Fix tasks 24 and up. |
| 24 | done | 68d1fea | 64cc061 | React HUD does not mount (found by task 22). |
| 25 | done | 02d97fd | bedb268 | Belt covers undo, redo and commit controls on phone. |
| 26 | done | 51fdd4c | ccbedc7 | Belt press handlers, wrong React signature. |
| 27 | done | eeee87d | e0863de | Draft receipt full screen width. |
| 28 | done | b0a2a70 | 00a5fbd | Wall flaw mark on the outside face. |
| 29 | done | 63382ac | 62d1ecb | Paint flaw marks float on a cut wall. |

Fix round from Ari's phone feedback: branch `claude/project-thread-26fcdk`, cut from
`claude/nice-gates-szlgef` at 6d1567d. Tools installed by hand in the cloud container (no rokit);
selene runs with a `std = "luau"` config (Roblox std download blocked), art counts skipped.

| Task | Status | Base | Commit | Notes |
|---|---|---|---|---|
| 30 | done | 26727a0 | 31255dc | reviewer CHANGES (doorway snapped to wall ends), round 2 read by controller. wallSnap and snapAt removed. Studio check collected for task 38. |
| 31 | done | 9a8afb2 | 598f82f | sonnet-review APPROVE with one fix folded into task 35: the belt ladder ramp text flip at t 0.5 has poor contrast in both modes; task 35 drops the ramp (all belt buttons panel with secondaryIcon, armed one accent with accentInk, per the branding page). Nit: worn and Near now use the points colour (blue in light); Studio look in task 38. |
| 32 | done | 58b2b1c | 419ea1a | reviewer CHANGES (BindToClose did not wait for saves in flight), round 2 read by controller; debounce 6 s (Roblox per-key write limit, amends the brief), client throttle and echo guard. Studio check (toggle, rejoin) collected for task 38. |
| 33 | done | dbd9338 | f3f73c7 | sonnet-review APPROVE. Hud now uses Viewport.isSmall on camera height (same cut as React). New HudLayout with spec. Minor: drawer can overlap gear sheet and info card on the left; catalog and belt sit 28 px above the margin (cost labels hang below). Studio checks collected for task 38. |
| 34 | done | 93fe60f | 0095e78 | Read by controller (UI plus a small pure model with spec): APPROVE. InspectorReport deleted; reportOpen, reportSeen, receiptOpen removed from UiStore; catalog pulse now starts at session start. Studio checks (tick and fade, budget tag clipping at 667) collected for task 38. |
| 35 | done | fbf4bbc | de3b3d1 | sonnet-review APPROVE. New ArmedOutline (cap 24). With a tier armed, tapping the floor no longer deselects. Folded into task 37: Catalog name tag in Hud, RenovateController.setSnapshot ends a preview whose target vanished (pre-existing). Studio checks collected for task 38. |
| 36 | done | a9f1966 | 20bad93 | Read by controller: APPROVE. RoomChips (React and pure helper with spec) deleted. Name text orientation on the Top face untested (Studio check in task 38). Icons.room now unused. |
| 37 | done | eb8f0e3 | c032896 | Read by controller: APPROVE. Look.frontColors with spec. Folded (b) needed no change: setSnapshot already ends a preview whose target is gone (the task 35 review misread it); Studio check kept. |
| 37b | done | c032896 | 3634b67 | Whole-round review (Opus) CHANGES: a hold ended a sticky preview (must-fix), catalog tag under the drawer, settings sheet vs drawer overlap, belt tag vs to-do panel, to-do rows capped at 4, tag x offset, RoomMarks colours to Theme.world. Read by controller. |
| 38 | done | 3634b67 | a378058 | Studio pass on Ari's PC via Remote Control (Sonnet). Fails: rotate faces into wall (39), PC belt over catalog (40), to-do values shift (44, waits on Ari's scoring pick), disarm after confirm and Esc (41), room names speckle (42). Also: dark budget figures unreadable (40), corner flips to side wall (39). Persisting theme untestable (API access off). |
| 39 | done | a473e77 | 0d038ab | Read by controller: round 2 after the controller found a second rotate still ended facing the wall (new PlaceMath.rotateFree: front gap at least 0.45 m). Hysteresis 0.1 m on the current wall. Studio recheck in task 43. |
| 40 | todo | | | |
| 41 | todo | | | |
| 42 | todo | | | |
| 43 | todo | | | needs-studio |
