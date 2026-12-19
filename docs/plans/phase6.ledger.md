# Phase 6 ledger: ceilings, ceiling lights, walk-through

Branch: claude/project-thread-88zi52 (session branch; Phase 5 PR 13 grows to include this until split).
Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.
Plan written on Claude's defaults (decisions 1 to 11); amend by number if Ari differs.

| Task | Status | Base | Commit |
|---|---|---|---|
| 1 contracts | done (read by controller) | 4411669 | 0240a74 |
| 2 ceiling geometry and rules | done (Opus review; round 2 read by controller) | 10697a4 | f4f22e8 |
| D debug menu (Ari 21:49 UTC) | done (Opus APPROVE; should-fixes folded into task 3) | f4f22e8 | 61acf0b |
| 3 ceiling items | done (Opus review; round 2 read by controller) | 347e59d | 787db23 |
| 4 HouseBuilder ceilings | done (Opus review; round 2 3ec8f03) | cf8405c | 9bf0257 |
| 5 lights runtime | done (Sonnet review; round 2 read by controller) | 986ccdb | fcc6aaf |
| 6 eye mode camera | done (Sonnet review; round 2 read by controller) | 986ccdb | fcc6aaf |
| 7 ceiling UI | done (review folded into Studio pass) | c1dc02a | bb96b45 |
| 8 TourPath | done (Opus APPROVE; should-fixes folded into task 4 round 2) | 9bf0257 | 199679d |
| 9 walk-through showcase | built, Sonnet review + Studio pass | fcc6aaf | f58569b |
| 10 bots | done (Opus review; round 2 read by controller) | bb96b45 | fdd3e69 |
| 11 art: ceiling fixtures | done (14 pieces uploaded; registered in 11b) | 787db23 | e3a0f4c |
| 12 art: ceiling textures | done (popcorn, knockdown + normals, stain overlay uploaded) | 787db23 | e3a0f4c |
| 13 engine tests | 90/90 pass (place v15) | | fdd3e69 |
| 14 Studio pass (Sonnet RC) | todo | | |
| 15 fixes | todo | | |
| 16 taste check + Gate B (needs-ari) | todo | | |

## Follow-ups
- Task 1: SurfaceInfo has no kind field (nothing to change). Task 2: remove the HouseState planRenovate ceiling guard; Budget.surfaceCost and StartLooks need ceilings; no ceiling surface over door thresholds (floor_door_*): the header covers them; ceiling textures greybox until task 12.
- Task 10: BotPlanner already treats ceilings as targets via Scope.hasSurface and BotVoter counts ceiling renos; tune there. ceiling_stain cost 500 to 1100 vs a cheap ceiling replace: tune at Gate B. Stain on ceiling_bath is a flaw, not a FixDef (taste item for Ari). The bath pool no longer draws ceiling_stain (task 2 round 2).
- Task D should-fixes (fold into task 3): limiter before access check in RoundService ~431 (or cache failed rank lookups 30 s); debugLimiter:forget on leave ~511; refuse addTime in showcase (wrong_phase); a Debug `clear` action that resets setRenovate/fast overrides, and reset them when no permitted player remains; retry DebugAllowed once after a failed first rank lookup; log setRenovate/fast.
- Phase 5 16h (5dfe6ab): ContentId noise ids are not in the repo (probably nested in uploaded piece models); arc lamp pole still ~0.14 m off, waiting on a Studio measurement (task 15c).
- Task 4: wire ceiling_stain as a Decal on the ceiling underside for flaw stain (SurfacePainter.addMark skips horizontal parts). DebugService now uses GroupService:GetRolesInGroupAsync (return shape unconfirmed: check in Studio pass).
- Task 9: build TourPath lazily, once per slot, cached; obstacles from replicated placement data; seed = round + slot.
- Task 7: RenovateController preview hides only BasePart flaws (ceiling stain is a Flaw part after 4 round 2).
