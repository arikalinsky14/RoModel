# Round autotest ledger

Branch: claude/project-thread-kiiuc5 (cut from claude/project-thread-88zi52 at 070a7f1; PR into it).
Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.
Cloud tools: release zips in ~/.local/bin; `.cache/robloxish.yml` std (luau + Roblox globals as any), copied to repo root (excluded from git).

| Task | Status | Base | Commit |
|---|---|---|---|
| 1 boot and seams | done (controller read: APPROVE) | f47fa04 | 512da85 |
| 2 RoundProbe | done (controller read: APPROVE; plan takes a ZoneId; door then remove same run, assert doorway between) | 3861ad9 | 4ef6f76 |
| 3 FullRound engine spec | done (passes live 27.7 s, suite 138/138; controller read) | ffc92d4 | 20216d9 |
| 4 Studio AutoPlay + runbook | done (controller read; untested until task 5) | acbacec | 4692055 |
| 5 first Studio run (needs-studio) | done: AUTOPLAY PASS, 11/11 steps, 4 result rows; hold added after (screenshots missed) | 4692055 | 8013c2d |

## Follow-ups
- Task 5: phases were skipped faster than the watcher could screenshot; Workspace attribute `AutoPlayHold` (seconds, max 20) now holds lobby, brief and the finished house, extending lobby and brief with addTime first. Untested in Studio.
- Output warned 3 times `ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type`. The id is not in src; probably in RoModel.rbxlx or a Roblox default. Trace in the next Studio pass.
- Results screen background looked very dark (taste item for Ari).
