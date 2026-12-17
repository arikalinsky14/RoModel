# Phase 3 task 9: Client round controller and HUD gating

## What changed
- New `src/client/round/RoundClient.luau`: `start(remotes)`, `phase()`, `state()`, `onChanged(fn) -> disconnect`. Subscribes to `RoundState`, asks `GetRound` at start and retries once a second (up to 8 tries) while it returns nil (rate limited). A push that arrives first wins over a slower `GetRound` answer. Bad payloads (not a table, unknown phase) are ignored. Mirrors each state into `UiStore.round`.
- `UiStore`: added `round: Types.RoundPublic?`.
- `Hud`: added `setVisible(b)` (toggles the ScreenGui, closes the drawer and stops pulses when hiding). `GuiHit` already skips disabled ScreenGuis, so a hidden HUD never blocks input.
- `DollhouseCamera`: added `orbit(on)` (6 degrees per second yaw spin around the current focus) and `setControlEnabled(on)` (drag, pinch, wheel, keys and gestures ignored while off; pose, orbit and listeners keep running). `stop()` clears the orbit flag, and `stop()` then `start()` was already re-callable. The control flag survives restarts.
- `Main.client.luau`: the React tree is now `buildTree(renovating)`. TopBar (with the to-do panel), InfoCard and ToolBelt mount only in renovate; SettingsSheet (More menu) is always mounted. The catalog drawer and action cluster belong to the Hud and hide with `setVisible`. `applyPhase` runs on every phase change and once at startup (unknown phase counts as not renovate):
  - enter renovate: React panels on, `hud:setVisible(true)`, mode `idle`, orbit off, camera control on, catalog pulse if nothing has been placed yet.
  - otherwise: `RenovateController.endQuiet`, `PlacementController.cancel(true)`, `SelectionController.clear`, info card cleared, mode `idle`, Hud hidden, armed/target/preview/ghostCost cleared, React panels off, camera control off, orbit on.
  - Input router `dispatch`, `cancelAction`, undo, redo and the hover poll do nothing outside renovate.
- Showcase and results currently leave the dollhouse camera on the player's own house with orbit on (placeholder for task 11). Cutaway keeps running as before.

## Tests
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all checks passed (stylua, selene, luau-lsp, rojo, unit). No new Lune spec: RoundClient requires UiStore and remotes, which touch Roblox globals, and the brief listed no pure behavior.

## Studio checks for task 15 (one per phase-table row touched)
- lobby: orbit spins slowly; no HUD, no top bar, belt, to-do, info card, catalog or undo/redo; More button visible; drag, wheel, WASD do not move the camera.
- brief: same as lobby; house locked.
- renovate enter: HUD and top bar appear, mode idle, orbit stops, drag/zoom/WASD work, catalog button pulses until first placement; phase 2 mode table (idle, placing, selected, previewing) still behaves.
- renovate, snapshot locked (time up): mode `locked`, catalog toggle hidden.
- renovate, placing then phase moves on: ghost gone, mode idle, HUD hidden. Repeat while previewing a tier (preview restored) and while an item is selected (deselected, armed tier cleared).
- showcase and results: HUD hidden, More button visible, camera orbits the own house, input ignored (placeholder until task 11).
- results to lobby to brief to renovate again: HUD returns cleanly, catalog open state reset, no stale selection.
- late join mid-round: `GetRound` result applies phase (retry works if rate limited).
- Settings sheet opens and theme tap works in every phase.

## Concerns
- Before any round state arrives the client treats the phase as not renovate (HUD hidden). If the server never answers, the HUD stays hidden; a warning is logged after 8 tries.
- The React panels are unmounted outside renovate, so their local state resets on each entry.
