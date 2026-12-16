# Ledger: dryrun-scoring

Branch: claude/project-thread-c21wo4 (session-required name, not phase/dryrun-scoring)

| Task | Status | BASE | Commit |
| --- | --- | --- | --- |
| 1 Scoring math | done, reviewer APPROVE (no must-fix) | 2024b90 | 5e19710 |
| 2 Receipt | done, reviewer CHANGES (decision 4), fixed in round 1, controller re-checked | 82b1cc6 | 2d40365, e04ef68 |

## Carried forward

- Task 1 review should-fixes were folded into task 2 (done).
- For the future server voting task: a ballot must rate every eligible house, otherwise a voter can rate one rival at 1 star and pass the flat-voter filter.
- buildReceipt must run on the server with the server's own spent, budget and fix list. Clients only call previewBudgetPoints.
- UI phase: the stars shown on the Design line are rounded to one decimal, so 4.65 shows "4.7" but scores 930.
- Selene has not run with the Roblox std yet (cloud container could not download it). Run `selene src` on the PC.
