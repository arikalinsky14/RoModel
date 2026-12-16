# Phase 1 retro: kit friction

One line per problem a skill, agent or brief caused. "Fixed" lines name the kit commit.

- Task 0, checker agent: its luau-lsp command needed `globalTypes.d.luau`, which was never in the repo, and it ran each tool by hand. Fixed in 9111c45 (checker and implementer now run `scripts/check.sh`).
- Task 0, CLAUDE.md: Ari's request cites "load-speed rules" and "lean Blender previews" in CLAUDE.md, but this CLAUDE.md has neither. Plan decisions 21 and 22 stand in for them. For Ari: add the real rules to CLAUDE.md.
- Task 0, roadmap: `docs/design/roadmap-phase1.md` did not exist. Copied from the design doc (a Claude Doc, readable with the Docs connector, not `read_artifact`). CLAUDE.md's link format points at the artifact id, which only the Docs tools can open.
- Task 0, environment: no toolchain in the cloud container and selene cannot fetch its Roblox API dump through the proxy (webpki roots). Worked around for this session (rokit tools from GitHub release URLs, selene std built from source, bpy wheel for Blender). For Ari: a cloud environment setup script would save about 15 minutes per session.
- Task 0, Studio MCP: not connected in cloud sessions, so every Studio check becomes needs-ari here.
- Task 1, checker agent: it still ran the old per-tool list after 9111c45. Agent definitions load at session start, so kit edits to `.claude/agents/` take effect next session. For this session the dispatch prompt names `scripts/check.sh` explicitly.
- Task 1, check script: `luau-lsp analyze` covers `src` only; specs under `tests/` are not type-checked because they require `@lune/*`. Small and clear but needs Lune type definitions (`lune setup`), so listed for Ari rather than fixed.
- Task 2, brief: did not say validators must fail closed on NaN and inf, so `Grid.check` returned ok for NaN. Reviewer caught it. For future plans: every validation brief states "reject NaN, inf and wrong types, test it".
- Task 3, romodel-build: the Haiku checker repeated exactly what the implementer had just run (`check.sh`), adding a dispatch for each task. Fixed in the next kit commit: the controller runs `check.sh` itself and dispatches `checker` only on non-format failures and for art.
- Task 3, romodel-build: the sonnet-review tier reuses `luau-implementer`, whose definition says to write and commit code. It behaved, but only because the prompt said "acting as REVIEWER". Same kit commit adds that line, plus diff-to-file and resume-the-reviewer notes.
- Task 4, plan: decision 6 ("string requires everywhere") ignored that Rojo splits server, client and shared into different services, so relative requires cannot cross them. The implementer added a `.luaurc` alias; replaced by decision 24 (pure modules in src/shared, instance requires from server and client). For romodel-plan: add "check the Rojo tree before choosing require paths" to the contracts step. Small and clear, fixed in the next kit commit.
