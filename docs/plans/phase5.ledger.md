# Phase 5 ledger: whole house and buildable walls

Branch: claude/project-thread-88zi52 (cloud session branch name), restarted from main 949311d. PR opens when task 1 lands.
Cloud checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` (see phase3 ledger header for the std).
Plan written on Claude's recommended answers to Ari's four questions (decisions 1 to 4); amend by number if Ari differs.

| Task | Status | Base | Commit |
|---|---|---|---|
| 0 design doc + roadmap | done (Claude Doc Houses section; docs/design/roadmap-phase5.md) | fd1a110 | (this commit) |
| 1 contracts | done (Opus review, round 2 read by controller) | 525b36f | ce81c75 |
| 2 CellMap + RoomGraph | done (Opus review x2, round 3 read by controller) | ee1a07a | 42fc901 |
| 3 House1994 + HouseCheck | done (3a to 3d, Opus review x2, 3d read by controller) | 882f515 | e960c62 |
| 4 HouseState | done (4a, 4b + round 2; Opus review each) | 12dddfb | c58bb2f |
| 5 wall edits (server) | done (Opus review) | c58bb2f | 5a2aee2 |
| 6 HouseBuilder + engine spec | done (Opus review; round 2 read by controller) | e44d5cf | 7a56bab |
| 7 rounds and scopes | done (src diff 195 lines, read by controller; rest is spec port) | 40a1468 | 70eaef4 |
| 8 camera, cutaway, selection | done (Sonnet review APPROVE) | 9d83369 | b587a03 |
| 9 wall tool UI | done (Sonnet review; round 2 read by controller) | a69aa23 | c241823 |
| 10 bots | done (Opus review x2, round 3 read by controller) | c014cc7 | 22e671c |
| 11 art: out-of-scope rooms + doors | done (renders checked by controller) | c6f3347 | 98f2d18 |
| 12 exterior textures | done (sheet checked by controller) | 0858e8d | 7929ca3 |
| 13 engine tests + uploads | done: engine 83/83 pass (place v8), 31 pieces + 9 maps uploaded under the group | dab97c5 | 9c3bfda |
| 14 performance pass (needs-ari) | todo | | |
| 15 Studio pass | todo | | |
| 16 fixes | 16a to 16g done (Ari's Studio notes 2026-12-18: cutaway per room, one outline, fix list fold, hover names, wall rule, invisible wall, Structure tab, first-try paint, multi-select + RenovateMany, floor choices + hidden hardwood, art fixes; Opus review CHANGES fixed in 16g; engine 83/83 v11). Was: 16a done (whole-branch Opus review fixes, engine 83/83 place v9); 16b after tasks 14/15 | 9c3bfda | ec6008f |
| 17 phone check + Gate B (needs-ari) | todo | | |

## Follow-ups
- Task 4: make Snapshot.walls required (optional in task 1 so old builders compile).
- Task 5 (doors): Category "door" has no CatalogTabs entry; RoomFit treats "door" as a room category (decide fit rule); Grid.check refuses mount "doorway" with bad_args until door placement lands.
- Task 2: flood fill should loop offsets inline, not Units.neighbours (allocates 5 tables per call).
- Tasks 4 and 5 (from task 2 reviews): cache the RoomGraph per edit (7 to 10 ms build at 150x100), never per placement; "both sides in scope" is checked per face (refuse when a face has no rooms or any room out of scope); validate edits before storing (CellMap asserts on diagonal runs, cellKey on non-integers); reject duplicate run/door ids; face spans include doorway cells, subtract openings from face area.
- Task 3: HouseCheck asserts one seed per start room, start runs a <= b, seed ids must not start with strip_, door_ or room_.
- Task 4 (from task 3 reviews): decision 7a face pieces: split wall_w_wing_b_b (living/dining), wall_w_baths_bed3_a (bath/hall; mildew fix and surprise B_N go to @bath), wall_w_bed2_baths_b (bath/hall; B_S to @bath), wall_w_hall_south_a (laundry/closet/ensuite; ensuite stretch rose), wall_w_entry_laundry_b; HouseCheck coverage over face pieces. Drop floor_door_* from startSurfaces and the coverage rule; threshold finish from the larger neighbour. HouseGeo: replace Grid.inBounds rectangle rule with cell containment, honour edits, never persist virtual wall ids (run/side/n), un-hardcode zoneId/stubHeight/wallThickness, add the 0.8 m keep-clear strip at door cells. Collinear runs (kitchen south x3, dining west x2) make false wall ends. Re-target ZoneSurprises with the id map in docs/plans/reports/phase5-3.md (3b).
- Task 6: lot frontYard 12, depth 34, driveway 6 m.
- Task 4a done f502beb (Opus APPROVE). (Task 6 replaced RoomBuilder; plot build no longer asserts 2 rooms.)
- Task 4b gate (before task 5): remotes and HouseState use wall = runId + face (drop HouseState.new swap at ~256, tighten ArgCheck MAX_WALL); out_of_scope refusals on place/move/replace/renovate/surfaces with fail-closed Scope helpers (nil scopeRooms or unknown surface = out of scope), faces per piece room; port HouseState.spec + HouseStateMounts.spec to house views with out_of_scope tests; PlaceMath clamps drags to the whole room (all rects) + merged-room spec; state rebuilds surfaceInfo/rooms/walls from edits as NEW arrays (Grid caches by table identity); Snapshot.walls required; fix "never persisted" comments.
- Task 5: rebuild surfaceInfo from HouseGeo.build(house, edits) per edit; keep-clear strips vs walls added within 0.8 m of a doorway (clip or refuse).
- Nits: exterior wall area keeps windows in (decision 7 says minus openings); two localise functions (HouseGeo vs Grid); ZoneSurprises header line length.
- Tuning note for Ari: surprise refund minimums lowered (living hardwood 650, trim 200, bath tile 150) since rooms got smaller. Task 14: snapshot payload is about 5x larger (whole house).
- Task 4b done c58bb2f. Deferred: port HouseState.spec + HouseStateMounts.spec to the kitchen scope in task 7 (mount stacking and opening checks on virtual walls have thin house coverage).
- Task 5: write its specs on House1994, not the fixture; wall edits share the item undo stack (LIFO keeps item restores valid); refresh HouseService session.zone from the state after setEdits (poseOf, CounterJoin.compute); setEdits must re-check placed items (decision 11) and rebuild self.surfaces.
- Task 7: clear undo history when a state's scope changes (if a state outlives a round).
- Task 5 done 5a2aee2. Carry-overs: task 7 (HouseService): Undo/Redo of a "walls" history step draws from the EditWall limiter (rebuilds geo); note in Remotes.luau that clients pass exactly the action's args (select("#") counts trailing nils). Task 9: InfoRows.luau ~42 and LadderModel.luau ~62 compare fix targets by base id (export Budget.baseId). Door item task: itemsInDoorways needs a Scope.hasItem check.
- Task 6 done 7a56bab. Task 8 must: Cutaway re-scan Wall_ models replaced by HouseBuilder.update (today it scans once); SelectionController ~160 isCut(sub(sid, 6)) receives face piece ids (w_x_a@room), map to run ids; RevealEffect matches only a part named exactly "Full" (runs now have Full_n/Stub_n); hide the Roof (tag Roof) during renovate. Door item task: slab width = doorway minus 2 x CASING (jambs sit inside door cells). Driveway still ends at garage.x + garage.w (garage east edge moved by t).
- Task 7 done 70eaef4. Task 8: if the next round draws the same scope, ZoneClient.apply returns false and Cutaway does not restart after the reset (re-scan Wall_ models anyway); port CameraMath/CutawayMath specs off tests/fixtures/TestZone where touched. Grid/PlaceMath specs still use the fixture.
- Task 8 done b587a03. Folded into task 9: SelectionController Highlight per slab (cap, skip Stub parts, Roblox renders max 31); RoofGuard watch room.ChildAdded always; Cutaway reconcileOnce snaps only newly read walls; cache Cutaway infos list. Task 15 Studio: Highlight on a stub with LocalTransparencyModifier 1 draws no stray outline; selected face outlines while its wall is cut.
- Task 9 done c241823. Studio (task 15) and phone (task 17): drag feel, door slide, highlight on hidden/moved run, wall button and action row on small screens, HouseGeo rebuild cost while dragging.
- Task 10 done 22e671c. HouseGeo.shared: one server LRU (cap 24) of frozen Geos for equal edits; WallEdit.firstBlocked memo weak-keyed with an early return when geos are equal (Luau weak keys are not ephemerons). BotService plans one bot per frame; a single plan can still take ~200 ms (watch for renovate-start hitches in task 14).
- Task 11 done 98f2d18 (pieces only). Task 11b (luau): register pieces (Pieces.luau), catalog items (dated bed/dresser/nightstand/washer/dryer/shelf start-only; six panel door sold), new material slot linen (Look/Palette), door items with mount doorway (Grid placement, RoomFit rule, CatalogTabs entry, itemsInDoorways Scope check), hollow core doors in every start doorway, bedroom/laundry/closet start items in House1994. Uploads in task 13 (fresh session).
- Task 12 done 7929ca3 (7 maps + 2 normals in art/out/materials, not uploaded). Materials.luau mat() rows needed before upload_materials.py sees them; check grain direction on real parts.
- Task 11b done 0a92092 (Opus APPROVE). Should-fixes going into 11c: wall tool cost label includes door removal/refund; doorKind hinged on door items (half open per round still a follow-up); BotPlanner budget spec asserts cap-crossing actions are required fixes (not 1.16); door pick snaps to nearest free in-scope doorway; Cutaway hides door items in cut runs; exterior cladding parts so siding shows on the house; nits (Doors.spec exact spend, ZoneView mount filter, ArgCheck/HouseState comments, shared CASING, DOOR_WIDTH constant).
- Task 11c done d3a5126 (should-fixes from 11b, exterior siding skins, 504 parts). This session HAS the Roblox key (engine tests and uploads work here).
- Whole-branch Opus review (main..9c3bfda): CHANGES, server sound. Task 16a ec6008f fixed: showcase roof (RoofGuard hides the toured plot's roof), before view clones ReplicatedStorage.StartHouse (roofless template built from Zones.house), per-plot WallEdits attribute (EditsCodec) for the tour zone, StartLooks for new ids, one geometry build per edit, WallToolController.setRoom removed, Budget.revealed scales good-surprise refunds by replaced share of base area. None of 16a's client code has run in Studio.
- Task 15 Studio checklist: showcase with edited houses (roof, before view, cutaway on others); renovate preview on strips and @room pieces; edit/undo/redo shell consistency, flaw marks on Full_n; round reset same and different scope; door items (place, slide, replace, hide with cut run, refund on close, undo); server MicroProfiler (bot planning ~200 ms/bot, applyPlans at renovate end, ~21 ms per EditWall); client cost per edit; snapshot ~18 KB per action; highlights on stubs; action row on small screens; time-up mid-draw; beam, strip and merged floor cost.
- 16b to 16g (2026-12-18): briefs and reports in docs/plans/reports/phase5-16{b..g}*.md. Open: arc lamp mesh written x-mirrored on the theory that Roblox FBX import mirrors x (unconfirmed, Ari to check); syncIdle subscription kept across stop(); no spec for decor on a freed floor host; L-shaped focused rooms may over-cut.
