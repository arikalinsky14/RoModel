---
name: romodel-build
description: Use when executing a RoModel plan from docs/plans/. Opus controls; each task goes to a fixed-model agent, then checks, then review, one task at a time. Adapted from Superpowers subagent-driven-development.
---

# Build a RoModel plan

You are the controller, on Opus. You dispatch, judge and decide. You do not write task code yourself unless the brief's owner is `main`.

## Setup

1. Work on a branch named `phase/<phase>`, never on main.
2. Create or resume the ledger at `docs/plans/<phase>.ledger.md`: one line per task with status and commit. Read it first after any context reset.

## Per task, strictly one at a time

1. Record the current commit as BASE in the ledger.
2. Dispatch the brief's owner agent (`luau-implementer` or `asset-builder`) with: one line of project context, the brief path, interfaces from earlier tasks, your answers to any ambiguity, and the report path. Do not paste earlier task history.
3. If it reports `blocked` with a question, answer it and resume the same agent.
4. Run `bash scripts/check.sh` yourself (one command, short output). Dispatch `checker` (Haiku) only when it fails with something beyond formatting, or for art tasks, so it can fix trivial lint and report. Failures go back to the implementer.
5. Review:
   - Tier `reviewer`: dispatch the `reviewer` agent (Opus) with the brief, `git diff BASE..HEAD`, and the checker report.
   - Tier `sonnet-review`: dispatch `luau-implementer` in a fresh session with the reviewer instructions from `.claude/agents/reviewer.md` and the same inputs. Start the prompt with "You are acting as REVIEWER: do not edit or commit", since the implementer's own definition tells it to write code.
   - Write the diff to a file (`git diff BASE..HEAD > <scratch>/t<n>.diff`) and pass the path, not the text.
   - After CHANGES, resume the same reviewer with only the fix diff; it keeps its context, so the re-review is cheap.
6. CHANGES: send the must-fix list back to the implementer. Rounds 1 to 3 resume the same implementer. If round 3 still fails, either do the task yourself on Opus or rewrite the brief; do not retry the same model unchanged.
7. APPROVE: mark done in the ledger with the commit.
8. Task marked `needs-ari`: stop, tell Ari exactly what to do in Studio or on a device, and wait.

## End of phase

1. Run `checker` on the whole branch.
2. Dispatch `reviewer` once on `git diff main..HEAD` for cross-task problems.
3. Give Ari the playtest checklist and the gate question. Merge only after Ari says the gate passed.

## Cost discipline

- Never dispatch a generic subagent. Use the named agents so models stay fixed.
- Keep dispatch prompts short; point to files instead of pasting them.
- If Opus review finds nothing on a kind of task three times running, suggest moving that kind to `sonnet-review` in future plans.
- If an agent's work keeps failing, suggest moving that kind of task up a tier.

## Red flags

Parallel implementers. Skipping the review. An implementer spawning its own reviewer. Using `HEAD~1` as the diff base. The controller quietly fixing code instead of sending it back.
