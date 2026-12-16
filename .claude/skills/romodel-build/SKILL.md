---
name: romodel-build
description: Use when executing a RoModel plan from docs/plans/. Opus controls; each task goes to a fixed-model agent, then checks, then review, one task at a time. Adapted from Superpowers subagent-driven-development.
---

# Build a RoModel plan

You are the controller, on Opus. You dispatch, judge and decide. You do not write task code yourself unless the brief's owner is `main`.

## Setup

1. Work on a branch named `phase/<phase>`, never on main. If the session requires another branch name (cloud sessions do), use it and note it at the top of the ledger.
2. Create or resume the ledger at `docs/plans/<phase>.ledger.md`: one line per task with status and commit. Read it first after any context reset.

## Per task, strictly one at a time

1. Record the current commit as BASE in the ledger.
2. Dispatch the brief's owner agent (`luau-implementer` or `asset-builder`) with: one line of project context, the brief path, interfaces from earlier tasks, your answers to any ambiguity, and the report path. Do not paste earlier task history.
3. If it reports `blocked` with a question, answer it and resume the same agent (SendMessage to its id). If it cannot be resumed, dispatch the same agent type again with your answer, the brief path and its report path; the report file is the hand-over.
4. Run `bash scripts/check.sh` yourself (one command, short output). Dispatch `checker` (Haiku) only when it fails with something beyond formatting, or for art tasks, so it can fix trivial lint and report. Failures go back to the implementer.
5. Review:
   - Tier `reviewer`: dispatch the `reviewer` agent (Opus) with the brief, `git diff BASE..HEAD`, and the checker report.
   - Tier `sonnet-review`: dispatch `luau-implementer` in a fresh session with the reviewer instructions from `.claude/agents/reviewer.md` and the same inputs. Start the prompt with "You are acting as REVIEWER: do not edit or commit", since the implementer's own definition tells it to write code.
   - Write the diff to a file (`git diff BASE..HEAD > <scratch>/t<n>.diff`) and pass the path, not the text.
6. CHANGES: send the must-fix list (and any should-fixes you accept) back to the implementer, resuming the same agent when possible; it appends a "Round N" section to the report. Up to 3 rounds. If round 3 still fails, either do the task yourself on Opus or rewrite the brief; do not retry the same model unchanged.
   - If the reviewer's finding is about the plan rather than the code (a decision that turns out wrong), amend the plan yourself first and say so in the ledger, then send the code change.
   - Re-review after a round: if every fix was on the must-fix list and the round's diff is small (under about 50 lines), run `bash scripts/check.sh` and read the diff yourself instead of another review. Otherwise resume the same reviewer with only the round's diff; it keeps its context, so the re-review is cheap.
7. APPROVE: mark done in the ledger with the commit.
8. Task marked `needs-ari`: stop, tell Ari exactly what to do in Studio or on a device, and wait.

## End of phase

1. Run `checker` on the whole branch.
2. Dispatch `reviewer` once on `git diff main..HEAD` for cross-task problems. For the last task of the phase, combine this with the task's own review in one dispatch: give the reviewer both diffs and ask for a verdict on each.
3. Give Ari the playtest checklist and the gate question. Merge only after Ari says the gate passed.

## Cost discipline

- Never dispatch a generic subagent. Use the named agents so models stay fixed.
- Keep dispatch prompts short; point to files instead of pasting them.
- Save diffs to files (`git diff BASE..HEAD > /tmp/task<n>.diff`) and pass the path.
- Fold a reviewer's should-fixes into the next task that edits the same files, instead of a separate round.
- If Opus review finds nothing on a kind of task three times running, suggest moving that kind to `sonnet-review` in future plans.
- If an agent's work keeps failing, suggest moving that kind of task up a tier.

## Red flags

Parallel implementers. Skipping the review. An implementer spawning its own reviewer. Using `HEAD~1` as the diff base. The controller quietly fixing code instead of sending it back.
