# Task 24: React HUD fails to mount

## Change
In `src/client/ui/react/TopBar.luau`, the two child keys that received a plain keyed table now
wrap it in `e(React.Fragment, nil, ...)`:
- `DashedPanel`: `Content = props.children`
- `row`: `Items = children`

Layout order and instance names are otherwise unchanged.

## Other places checked
All files in `src/client/ui/react/` were read. No other child key gets a plain table of
elements: the rest pass tables as the third argument of `createElement`, or already use a
Fragment (`DraftReceipt` rows, inspector report rows).

## Tests
`bash scripts/check.sh --fix`: all checks pass (stylua, selene, sourcemap, luau-lsp, Rojo
build, unit tests, triangle counts).

No new unit test: the behavior is React rendering inside Roblox, which Lune cannot cover.

## Not verified here
The Studio recheck (HUD mounts, no React errors) is the controller's step.
