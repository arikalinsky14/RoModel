# Phase 1 ledger

| Task | Status | Base | Commit | Notes |
|---|---|---|---|---|
| 0 tooling | done (main) | a9a735f | 4ad95be | check.sh, Lune runner, roadmap excerpt |
| 1 contracts | done | 513e311 | 1515431 | reviewer APPROVE; fixes: single get() deadline, contract comments, `no_plot` reason. impl ~73k, checker ~17k, reviewer ~42k tokens |
| 2 grid | done | a747727 | 8bc1425 | reviewer CHANGES (NaN passed check) then APPROVE. impl ~84k, checker ~15k, reviewer ~80k |
| 3 furniture data | done | cd5c0ef | d0d81c5 | sonnet-review APPROVE; fixes: array checks, deep-frozen data. impl ~88k, sonnet reviewer ~38k |
| 4 placement state | done | 8cdce89 | c019ddc | reviewer APPROVE; moved to src/shared (decision 24), methods-only State type. impl ~94k, reviewer ~43k |
| 5 assembler | done | 14c2f3a | 9845d15 | sonnet-review APPROVE; fix: mesh pivot at bbox bottom centre. impl ~70k, sonnet reviewer ~40k |
| 6 plots and room | done | 3f8ac6b | 6b6977b | reviewer CHANGES (no client-readable plot record; room could stream out) then APPROVE; decision 25. impl ~99k, reviewer ~129k |
| 7 placement service | done | 8a2f3a5 | e90b455 | reviewer APPROVE; fixes: real result returned when model sync fails, Main sole setupServer caller. impl ~87k, reviewer ~56k |
| 8 gestures and input | done | 39730ed | 18c9c4b | sonnet-review CHANGES (per-finger moves made pinch and orbit noisy) then APPROVE; pinch and orbit now come from tick. impl ~89k, sonnet reviewer ~85k |
| 9 camera | done | 365b1a9 | 47a2bbf | sonnet-review APPROVE; fixes: WASD honours gameProcessed, focus-loss reset. impl ~97k, sonnet reviewer ~41k |
| 10 cutaway | done | b93c280 | fbb10c0 | sonnet-review APPROVE; fixes: evaluate every pose change, debounced mounted rescan. impl ~85k, sonnet reviewer ~37k |
| 11 HUD | done | 4f25a43 | 79f5349 | sonnet-review APPROVE; fixes: offset sizes per display size (scale inside AutomaticSize collapsed), right column list. impl ~127k (one usage-limit stop, resumed), sonnet reviewer ~48k |
| 12 placement controller | done | 5f1b264 | 7314038 | reviewer CHANGES (PC ghost chased cursor onto HUD; nudge axis flipped at diagonal yaws) then APPROVE; Assembler now resizes meshes to piece size. impl ~114k, reviewer ~167k |
| 13 selection and client entry | done | 2cfadc9 | 4cda510 | reviewer CHANGES (selection went stale when placement started; could force idle mode mid-placement) then fixed; also focus-loss cancel, Q/E camera turns, selected rotate, Scriptable movement modes. impl ~56k + ~64k fixes, reviewer ~106k |
| 14 cabinet art | done | 2f9b809 | c79cbc4 | sonnet-review APPROVE; should-fix: committed __pycache__ removed (main). Export axis 'Z' verified by the builder. asset-builder ~58k, sonnet reviewer ~35k |
| 14b handle socket | done | cc13079 | 6d2bfad | main-verified render: handles inside the doors. impl ~21k, asset-builder ~19k |
| 15 Studio import and PC playtest | needs-ari | | | steps in docs/plans/reports/phase1-15.md |
| 16 phone test and Gate A | needs-ari | | | steps in docs/plans/reports/phase1-15.md |
| 17 catalog cards | done | 8a9d208 | 54671cb | branch phase/phase1-fixes. Controller verified in Play: Pick 312x220, drawer top clears chat. Diff read by controller (small). impl ~95k |
| 18 mouse drag camera | done | 7b4252d | 6675d4a | Controller verified in Play with simulated input: fresh start at pitch 50, right-drag 150px = 45 deg yaw, hold E 1 s = 90 deg, Up pans, cabinet placed with 4 meshes. Diff read by controller. impl ~108k |
| 19 touch twist and tilt | done | 05aac50 | 407948e | Lune specs for twist (wrap), tilt, pinch alone. Twist sign needs Ari phone feel check. Diff read by controller. impl ~98k |
| 20 template parts (main) | done | | (place file) | Baseplate and SpawnLocation deleted via MCP, RoModel.rbxlx saved |
