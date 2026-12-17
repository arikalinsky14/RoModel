# Phase 2 task 2 report: Wally and React-lua

Status: done (Studio check deferred to task 22; no Studio MCP in this session).

## Pinned versions
- wally CLI 0.3.2 (pinned in `rokit.toml`; binary not committed, used from a scratch dir).
- `jsdotlua/react@=17.2.1` and `jsdotlua/react-roblox@=17.2.1` in `wally.toml` (aliases `React`, `ReactRoblox`), realm shared, private package `arikalinsky14/romodel`. `wally.lock` committed; 17 packages vendored into `Packages/` (2.9 MB).
- `wally-package-types` NOT used: its GitHub repo was refused by the proxy (403), and it proved unnecessary.

## How types resolve
`Packages/React.lua` and `ReactRoblox.lua` are wally redirect stubs (`return require(script.Parent._Index[...])`). `default.project.json` maps `Packages` to `ReplicatedStorage.Packages`, so the sourcemap includes it and luau-lsp follows the require chain to the real modules. Verified by injecting `local bad: number = React.createElement` in a strict client file: luau-lsp reports a TypeError showing the real `createElement` signature (then reverted). Type aliases re-exported by wally-package-types (`React.Element` etc.) are not available, so use inferred types or `any` for element types.

## Changes
- `wally.toml`, `wally.lock`, `Packages/`, `rokit.toml` (wally pin), `default.project.json` (Packages mapping), `README.md` (one line).
- `scripts/check.sh`: luau-lsp analyze gets `--ignore` for Packages. stylua and selene already only scan `src`, `tests`, `art/tools`, so Packages is skipped by construction. No install step; works with the network off (only the cached globalTypes download needs network on first run).
- `src/client/ui/react/Mount.luau`: `Mount.mount(tree?)` creates ScreenGui `ReactHud` (ResetOnSpawn false, ScreenInsets CoreUISafeInsets, ZIndexBehavior Sibling) and renders an empty fragment via `ReactRoblox.createRoot`.
- `src/client/Main.client.luau`: `require` of Mount and one `Mount.mount()` call after `Hud.new()`.

## Tests
`bash scripts/check.sh --fix`: ALL CHECKS PASSED (stylua, selene, sourcemap, luau-lsp, rojo build, unit tests, triangle counts).

## Notes
Studio check outstanding (task 22): Play shows no require errors and `ReactHud` exists under PlayerGui.
