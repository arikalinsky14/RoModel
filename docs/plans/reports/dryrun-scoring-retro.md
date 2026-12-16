# Dry run retro: how the agent loop went

Plan (Opus), 2 tasks, 7 agent dispatches, about 1 hour of wall time in a cloud session.

## Rough cost (subagent tokens)

| Agent | Model | Dispatches | Tokens |
| --- | --- | --- | --- |
| luau-implementer | Sonnet | 3 | about 71k |
| checker | Haiku | 2 | about 35k |
| reviewer | Opus | 2 | about 63k |

Plus the main Opus session for planning and control. Opus review was the most useful
spend: it caught a spec deviation (zero-point fix lines), a contract break (0% under
budget line) and a voting exploit for a later task. It also made one wrong claim (an
example input it said would produce a zero line did not); the implementer caught it.

## Friction to fix in the kit

1. **Agents cannot be resumed.** romodel-build says "resume the same implementer" for
   review rounds, but each dispatch starts fresh. Rounds worked fine with a fresh agent
   pointed at the report file. Suggest rewording the skill to "dispatch again with the
   must-fix list and the report path".
2. **No test runner was defined.** Added Lune (`rokit.toml`) and `lune run tests/<x>.spec.luau`
   for pure modules. Suggest naming this in CLAUDE.md and the checker agent.
3. **`globalTypes.d.luau` is not in the repo,** but the checker's luau-lsp command needs it.
   Now gitignored. Each machine downloads it from the luau-lsp repo
   (`scripts/globalTypes.d.luau`). Suggest a one-line fetch step in README.
4. **Selene's Roblox std needs a download** that the cloud container could not reach, so
   lint ran with the plain luau std. Fine on the PC.
5. **Checker only covers `src/`.** Tests are not linted or type-checked. Suggest adding
   `tests/` to stylua and luau-lsp.
6. **Branch name.** The skill says `phase/<phase>`; this cloud session had to use its own
   branch name. No action needed on the PC.
7. **Checker is purely mechanical.** A `scripts/check.sh` (or `.ps1`) would do the same
   for zero tokens; the Haiku agent then only needs to read failures.
8. **Two Opus passes were merged.** For the last task, the task review and the
   end-of-phase branch review ran as one reviewer dispatch. The small round 1 fix diff was
   re-checked by the controller instead of a third reviewer pass. Suggest writing both
   shortcuts into romodel-build.

## Applied (2026-12-16)

1. romodel-build: agents are dispatched again with the report path, never resumed.
2. CLAUDE.md, luau-implementer, romodel-plan: Lune tests in `tests/*.spec.luau` are the default for pure modules.
3. `scripts/check.sh` fetches `globalTypes.d.luau` when missing; README says so.
4. `scripts/check.sh` accepts `SELENE_CONFIG` for machines that cannot download the Roblox std. No change on the PC.
5. `scripts/check.sh` checks `tests/` as well as `src/`.
6. romodel-build: use the session's branch name when one is required, and note it in the ledger.
7. `scripts/check.sh` runs every check; the checker agent runs it and reports.
8. romodel-build: the last task's review merges with the end-of-phase review, and small must-fix rounds are re-checked by the controller.

Also added: romodel-plan asks for numbered decisions and a "tests must cover" list per task, since both made the review sharper in this run.

