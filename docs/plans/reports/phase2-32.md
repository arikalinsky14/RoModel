# Task 32: Theme setting saved per player

Changed: new `src/shared/ui/SettingsArgs.luau` (+ `tests/shared/SettingsArgs.spec.luau`), new
`src/server/settings/SettingsService.luau`, `Remotes.luau` (SetTheme RemoteEvent),
`Main.server.luau`, `Main.client.luau`, new `src/client/ui/react/SettingsSheet.luau`, `Icons.luau`
(gear, sun, moon, also in the story list).

- Server: attribute Theme = "dark" on join, then DataStore load (PlayerSettings_v1, key "u"..userId,
  { theme }), then SettingsLoaded = true (also on failure). Handles players already present.
  SetTheme validated with SettingsArgs.parseTheme, RateLimit 4 per 10 s, save debounced 5 s,
  flushed on leave and BindToClose. All DataStore calls in pcall.
- Client: waits up to 3 s for SettingsLoaded before building the Hud and mounting React, applies
  attribute Theme on load and on change. Tapping a mode calls Theme.set then FireServer.
- Gear at top left of the React tree; sheet with sun (light) and moon (dark), tap-outside catcher.

Checks: `SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix` all pass.
Not verified in Studio (toggle, rejoin). Notes: the theme wait was inserted above Hud.new() so the
plain-instance HUD also does not flash (Hud.new() itself was not moved). If the player changes theme during a load, the change wins.
The gear is at (8,8) inside CoreUISafeInsets; task 33 will place undo/redo beside it.

## Round 2

- SettingsService: in-flight save counter (incremented before SetAsync, decremented after the pcall).
  BindToClose copies the dirty keys, flushes each with task.spawn, then waits until the counter is 0
  or 25 s pass, so saves started on PlayerRemoving are awaited too.
- Debounce 6 s (Roblox per-key write limit). DataStore warnings skipped in Studio.
- Late-load path checks themes[player] ~= nil instead of player.Parent.
- Client (Main.client.luau): throttle of 4 taps per 10 s before applying locally, and Theme attribute
  updates that differ from the last local pick are ignored for 2 s after a tap.
- SettingsSheet: tap-outside catcher is now a full-screen sibling layer (Fragment), no 4000 px size.
- Report fix: Hud.new() was not moved; the wait sits above it.
