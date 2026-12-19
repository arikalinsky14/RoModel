# Alpha debug menu

The More menu ("...") shows a Debug section for permitted players. It skips timers so testers and
agents do not wait on them.

Who: Studio sessions, UserIds listed in `src/shared/round/DebugTesters.luau` (empty by default),
or rank 254 or more in group 558526997. The server checks on every call (`DebugAccess`); anyone
else gets `forbidden` and never sees the section (player attribute `DebugAllowed`).

Remote `Debug(action, arg) -> Result` (RemoteFunction, 2 calls per second per player):

| action | arg | effect |
|---|---|---|
| `skip` | none | end the current phase now |
| `addTime` | whole seconds 10 to 600 | push the current phase end back |
| `setRenovate` | whole seconds 10 to 900 | renovate length for the following rounds |
| `fast` | boolean | RoundFast lengths on or off for the following phases |
| `clear` | none | drop the `setRenovate` and `fast` overrides |

The limiter runs before the access check, so a caller cannot spam rank lookups; a failed rank
lookup is retried once and never cached. `addTime` is refused in the showcase (`wrong_phase`).
`setRenovate`, `fast` and `clear` are logged with the player name. When the last permitted
player leaves, the overrides reset on their own.

Server code (tests) calls `RoundService.debug(action, arg, who)`: the same parse and effects, no limiter or access check.

Changes apply server wide and clients see them through the normal round state. A lobby waiting
for a human refuses skip and addTime with `wrong_phase`.

Studio passes by agents: call the same remote from the Studio MCP in a play session, from a
client script, for example:
`game.ReplicatedStorage.Remotes.Debug:InvokeServer("skip")` or `("setRenovate", 120)`.
The Workspace attributes `RoundFast` and `RenovateSeconds` still work in Studio; the menu wins
once used. The server clears both on start (so a saved place never ships fast rounds) unless it
runs in Studio with the Workspace attribute `KeepDebugAttributes = true`; set that too when a
Studio session needs the attributes to stay.
