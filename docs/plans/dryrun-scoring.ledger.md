# Ledger: dryrun-scoring

Branch: claude/project-thread-c21wo4 (session-required name, not phase/dryrun-scoring)

| Task | Status | BASE | Commit |
| --- | --- | --- | --- |
| 1 Scoring math | done, reviewer APPROVE (no must-fix) | 2024b90 | 5e19710 |
| 2 Receipt | in progress, carries task 1 should-fixes | 5e19710 | |

## Carried forward

- Task 1 review should-fixes folded into task 2: split the bad-ballot test into explicit cases, test drop-then-flat order, NaN guard in overrun, comment that unvoted houses default to PriorStars.
- For the future server voting task: a ballot must rate every eligible house, otherwise a voter can rate one rival at 1 star and pass the flat-voter filter.
