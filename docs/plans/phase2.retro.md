# Phase 2 retro: kit friction

One line per problem a skill, agent, brief or the environment caused.

- Task 0, environment: the session must use branch `claude/nice-gates-szlgef`, not `phase/phase2`; noted at the top of the ledger.
- Task 0, roadmap: the phase lines live in an embedded SVG chart node inside the roadmap Claude Doc, not in its text, so they had to be read from the chart's source code. A plain-text phase list in the roadmap doc would make this a one-call copy.
- Task 0, design doc: the doc reads back as 75 KB of XML (over the tool result limit), so sections had to be extracted from the saved file with a script. One bold-run typo ("s****how why") came through from the doc's formatting.
- Task 2, environment: api.wally.run is not on the cloud environment's allowlist (proxy 403), so Wally cannot install React-lua here. Fix: add api.wally.run (and github.com/UpliftGames/wally-index read access) to the RoModel environment, or vendor Packages/ from Ari's PC once.
- Task 8, implementer: it reported a must-fix (sync re-pose on wall change) as already done when its edit had never applied; the controller caught it by grepping. For romodel-build: on any 'already fixed' claim, grep for it before re-review.
- Task 2, environment (resolved): Ari allowed api.wally.run on the RoModel environment mid-session; task 2 was rerun after task 13.
- Task 2, environment: github.com/JohnnyMorganz/wally-package-types is refused by the session's GitHub proxy (repo scope), so React type aliases such as React.Element are unavailable; UI code uses inferred types or any for elements.
- Task 18: the 5-hour usage limit stopped the implementer mid-task and the worker restart wiped its uncommitted edits; implementers should commit work in progress before long steps.
- End of phase, process: the Opus whole-branch review found a cross-task gap (client stayed editable after lock across Main, SelectionController and Hud) that no single-task review caught; keep the whole-branch review in romodel-build.
- Task 22, process: the React HUD had never been mounted before the Studio pass, so a render error that blanked it got through every cloud check and review. Add a Studio mount smoke check (or a headless render spec) to any phase that changes UI.
- Task 22, environment: on a Windows checkout `stylua --check` in `scripts/check.sh` fails only because of CRLF line endings; `--fix` clears it.
- Task 22, environment: the Roblox Studio MCP is registered for the repo folder only, so a session started elsewhere cannot see it.
- Task 22, tooling: Studio MCP mouse coordinates are offset from screenshot coordinates (58 px at 1920x1080), and `require` in `execute_luau` gets a separate module cache, so client controllers cannot be driven from it.
