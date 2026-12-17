# Task 13: House service and timer

Status: done. Studio check not run (no Studio MCP); collected for task 22.

## Changed
- Renamed `src/server/placement/PlacementService.luau` to `src/server/house/HouseService.luau`; `src/server/Main.server.luau` requires it.
- HouseService: Renovate and Replace wired for real. Order per call: rate limit, `ArgCheck`, plot lookup, lazy expiry lock, HouseState call. Models rebuild when itemId, swatch or reno change (built with damage and reno options), pivot on moves. Surfaces are found by `SurfaceId` attribute on the Room model, merged with the matching `TestZone.startSurfaces` colour and material, and painted through `Look.surface` and `SurfacePainter` (wall normal from the wall model's NormalX/NormalZ) on first sync and whenever a surface reno changes.
- Timer: `RenovateTimer` per session, Player attribute `RenovateEndsAt` (server time), one Heartbeat accumulator checking once per second, plus a lazy check inside each remote so there is no one-second gap. Expiry locks the state and pushes a snapshot. `RenovateSeconds` workspace attribute only under `RunService:IsStudio()`, clamped 30 to 900.
- New pure `src/shared/house/ArgCheck.luau` (id 1 to 64 chars, option nil or string, wall at most 32, seven tier names, swatch integer, cells via `Grid.validArgs`) and `src/shared/house/RenovateTimer.luau` (clock injected, `clampOverride`).
- Folded task 11 review items in `HouseState.luau` (Change before/after typed `Placement | Surface | nil`, `zone.walls` deep copied) and `tests/shared/HouseState.spec.luau` (surfaces looked up by id, case reasons documented: cases 1 to 20 bad_args, case 21 locked, new mixed-entry history cap test with undo and redo consistency).

## Tests
New: `tests/shared/ArgCheck.spec.luau`, `tests/shared/RenovateTimer.spec.luau`; HouseState spec extended. `bash scripts/check.sh --fix`: ALL CHECKS PASSED.

## Notes
- Brief listed `RenovateTimer` under `src/shared/house/`; kept there. Extra files touched beyond the brief list: HouseState.luau and its spec (folded items, as the brief says).
- Studio check for task 22: set `RenovateSeconds = 30` on Workspace, renovate, replace and undo from a test client, after 30 s every remote returns `time_up`, Output clean. Also eyeball that starting surfaces show the TestZone colours and that a surface repaint appears.

## Round 1
- History-cap test now calls item replace (tracking the new id) and item clean on s1 inside the loop, comment lists only called operations, asserts at least one replace succeeded.
- `renoEqual` commented as covering every `Types.Reno` field; one warn per surface with no start entry; lazy expiry check wrapped in pcall.
