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
Not verified in Studio (toggle, rejoin). Notes: Hud.new() was moved after the theme wait so the
plain-instance HUD also does not flash. If the player changes theme during a load, the change wins.
The gear is at (8,8) inside CoreUISafeInsets; task 33 will place undo/redo beside it.
