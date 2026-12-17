# Phase 3 ledger

Branch `claude/project-thread-88zi52` (cloud session), cut from main at 89ae49a.
Cloud checks: tools installed from GitHub release zips into ~/.local/bin (no rokit);
selene runs with `SELENE_CONFIG=.cache/selene-cloud.toml` whose std (`.cache/robloxish.yml`)
is luau plus the Roblox globals as `any`, because the Roblox std download host is blocked;
`SKIP_ART=1` (no Blender). Command: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.

| Task | Status | Base | Commit | Notes |
|---|---|---|---|---|
| 0 | done | 89ae49a | | roadmap excerpt written while planning |
| 1 | done | ac1d2a8 | 1a49eca | Controller read (contracts only, small diff): APPROVE. RoundTuning.lengths(isFast) picks normal or fast. |
| 2 | done | 66e13a8 | 864777e | Controller read (pure, 150 lines, 12 specs): APPROVE. setLengths added; server must call beginShowcase right after tick returns showcase. |
| 3 | done | c17720c | e818db0 | Controller read: APPROVE. CLIENTS/STYLES are arrays of {id,text}; budget floored at 500; sixth client added. |
| 4 | done | 1ef37dc | a5073ca | Controller read: APPROVE. voteCounts replicates Scoring's flat-voter rule (keep in sync). Plan amended after: bots per Ari's answer (decision 9, task 5). |
| 5 | done | 1187f1e | 7a4a4a4 | Controller read: APPROVE. 50 seeds: 1006/1006 ok, spend 60-134%, all plans distinct. BotVoter adds a per-ballot taste offset +-0.4. Plans assume a fresh house; surprises can push real spend above target. Catalog has only cabinets, so purchases are cabinets. |
| 6 | done | 195ca75 | d2eef5e | Controller read: APPROVE pending the combined Opus review of tasks 6 to 8 (server). Added HouseState.unlock (+ spec), outside the brief's list. Temporary per-join wiring in Main.server until task 8. |
| 7 | done | 84b69dd | 9283a8f | Controller read: APPROVE pending combined server review. One detach path: PlotService -> onDetach -> HouseService.detach. |
| 6-8 review | changes | 195ca75 | adb7bb2 | Opus reviewer on tasks 6 to 8 together: CHANGES. Must-fix: non-participant slots in results/votes; lockAll must not set timeUp. Should-fixes 1 to 6 accepted; plan decision 13 amended (blind in data). |
| 6-8 r2 | done | de99c15 | b17f9e9 | Round 2 read by controller: must-fixes and should-fixes applied. Plot owner attributes removed (only Slot). GetRound returns nil when rate limited. |
| 9 | done | 3dcb4a6 | 0426eeb | Checks pass; review folded into the combined client review (tasks 9 to 14) and the end-of-phase review. Added DollhouseCamera.setControlEnabled. |
| 10 | done | e781bd1 | d4d6c87 | Checks pass; review folded into combined client review. New BriefLines (+spec), useServerNow hook. Screens self-gate by phase so the brief card can fade. |
| 8b | done | 751bdd9 | 5b03185 | Ari's follow-up: bots pass as people (no bot field on remotes, 12 player-style names, join during lobby countdown) and plan applied in one go at renovate end. Controller read: APPROVE. |
| 11 | done | cf1a2b5 | c5964c0 | Checks pass; review folded into combined client review. Added ShowcaseTour (orchestration, setCompare for task 12), TourSchedule (+spec), InputActions.bindHold, RoundTuning.SLOT_SPACING. Phone framing to tune in task 15. |
| 12 | done | d4c70a2 | 6d1ae27 | Checks pass; review folded into combined client review. VoteBarModel (+spec), new icons starFilled, compare, house. |
| 13 | done | 5d7c405 | 562d484 | Checks pass; review folded into combined client review. ResultsModel (+spec); new receipt rows modelled on TodoPanel. |
| 14 | done | 84c25b7 | bcaf95c | Checks pass; review folded into whole-branch review. Drawer starts below the key labels instead of moving undo/redo; touched SafeEdges and Metrics too. |
| end review | changes | origin/main | 2110882 | Opus whole-branch review: A (client 9-14) APPROVE with should-fixes; B CHANGES: avatars beside houses in showcase; houses slot->name map sent in brief/renovate. Controller: hide other avatars on the client outside renovate; replace houses with a count; Player PlotSlot/PlotOrigin attributes stay (exploit-level only, accepted). Roblox player list kept (standard feature). |
| review fixes | done | ee3f731 | 86b421e | All must-fix, should-fix and nits applied; 377 Lune tests pass. AvatarHider (client), houseCount, RoundPublic.startsAt, one drawerTop formula. Client parts need the Studio pass. |
| 15 | done | 86b421e | da73b65 | Studio pass on Ari's PC: loop passes; fails: More over timer and results at 667x375; findings: sparse bots, moon disc, lobby vote reason, key caps over stars. |
| 17 | done | da73b65 | 4c6d245 | Fixes for task 15: timer pill shifts clear of the top-left cluster, contentTop for lobby/results, Sky celestial off, wrong_phase outside showcase, key caps under buttons, bots wall-only purchases and no removals (6 to 8 items, 1008/1008 ok). Controller read: APPROVE; Studio recheck next. |
| 17 recheck | done | b48e9e4 | 675cdb0 | Studio recheck: all pass except key caps clipped 7 px at the bottom. Controller fix: VoteBar lifts by CAP_ROOM 22 when caps show. |
| 17 recheck 2 | done | c42b5c2 | 90599b1 | Key caps fully visible at 1920x1080 and 667x375 keyboard; touch bar on the bottom edge. Studio pass complete. |
