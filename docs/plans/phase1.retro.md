# Phase 1 retro: kit friction

One line per problem a skill, agent or brief caused. "Fixed" lines name the kit commit.

- Task 0, checker agent: its luau-lsp command needed `globalTypes.d.luau`, which was never in the repo, and it ran each tool by hand. Fixed in 9111c45 (checker and implementer now run `scripts/check.sh`).
- Task 0, CLAUDE.md: Ari's request cites "load-speed rules" and "lean Blender previews" in CLAUDE.md, but this CLAUDE.md has neither. Plan decisions 21 and 22 stand in for them. For Ari: add the real rules to CLAUDE.md.
- Task 0, roadmap: `docs/design/roadmap-phase1.md` did not exist. Copied from the design doc (a Claude Doc, readable with the Docs connector, not `read_artifact`). CLAUDE.md's link format points at the artifact id, which only the Docs tools can open.
- Task 0, environment: no toolchain in the cloud container and selene cannot fetch its Roblox API dump through the proxy (webpki roots). Worked around for this session (rokit tools from GitHub release URLs, selene std built from source, bpy wheel for Blender). For Ari: a cloud environment setup script would save about 15 minutes per session.
- Task 0, Studio MCP: not connected in cloud sessions, so every Studio check becomes needs-ari here.
