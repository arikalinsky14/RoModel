# RoModel starter kit (pre-dev step 2)

Copy everything in this folder into the root of the `romodel` repo, so you get
`CLAUDE.md` and `.claude/` at the top level. Then commit it.

```
romodel/
  CLAUDE.md
  .claude/
    agents/   luau-implementer (Sonnet), asset-builder (Sonnet), checker (Haiku), reviewer (Opus)
    skills/   romodel-plan, romodel-build, romodel-furniture
```

Also install Superpowers for its general skills (brainstorming, TDD, debugging):

```
/plugin install superpowers@claude-plugins-official
```

Our `romodel-plan` and `romodel-build` adapt Superpowers' `writing-plans` and
`subagent-driven-development` (MIT license, https://github.com/obra/superpowers)
with fixed model tiers and Roblox checks. When both could apply, use the RoModel ones.

## How to use it

1. Start Claude Code on Opus in the repo.
2. "Plan phase 1 with romodel-plan" -> Opus writes `docs/plans/<phase>.md` with task briefs.
3. Read the plan, edit anything, then "Build it with romodel-build".
4. Playtest in Studio at the end of each phase.

## Dry run (first thing to do)

"Use romodel-plan for one task: the budget scoring module and points receipt from the
design doc. Then romodel-build it." No Studio work needed, so it tests the agent loop alone.

## Checks

After cloning on a new machine, run `rokit install`. Then, from Git Bash or any shell:

```
bash scripts/check.sh
```

It runs stylua, selene, luau-lsp, the Rojo build and every Lune test in `tests/`, and
downloads `globalTypes.d.luau` (luau-lsp's Roblox types, gitignored) the first time.

Packages (React) are vendored under `Packages/`; run `wally install` only to upgrade them.
