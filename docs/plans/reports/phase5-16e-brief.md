# Phase 5 task 16e brief: paint needs two tries, multi-select, engine fail (2026-12-18)

Owner: luau-implementer. Review: reviewer (Opus; new server batch path). Report: docs/plans/reports/phase5-16e.md.
Never use em dashes. Keep decision 16's mode table in docs/plans/phase5.md current.

Ari (Studio, PC, mouse): "painting is finicky. I am painting once and nothing happens and it works on
2nd try. Also no way to select walls simultaneously." "Same issues with floors where I have to do it
twice and no multi select."

1. **First paint/floor action does nothing** (client: src/client/renovate/RenovateController.luau,
   ToolBelt / OptionPicker / UiStore preview, Main.client.luau input routing, SelectionController).
   Find the root cause by reading the flow from "tap a surface" through tier, option, preview and
   Confirm. Suspects: the first click on a tier or swatch only arms or selects and the second
   previews; `pending` or `session` swallowing the first Confirm reply (`if session ~= mine or not
   active then return`), a first call to Renovate failing (lazy server state, limiter, surface not
   yet known to the server snapshot) and shaking quietly; the first tap on a surface consumed by the
   selection/outline; mouse up vs click. Write the root cause in the report with file:line, fix it,
   and add a Lune spec for any pure part (e.g. the state machine in a pure module if one exists).
2. **Multi-select surfaces**: while a surface (wall face or floor piece) is selected, tapping more
   surfaces of the same kind adds them to the selection (touch: tap adds; mouse: plain click adds, as
   on touch; tapping a selected one removes it; tapping empty space or X clears). The ladder shows the
   tiers valid for all of them; the preview paints all; the cost shown is the sum; one Confirm sends
   one new server remote `RenovateMany(targets: {string}, tier, option)` (max 32 targets; ArgCheck:
   reject wrong types, NaN, inf, duplicates, too many; all-or-nothing on the server: validate every
   target with the same rules as Renovate, then apply all in one undo step). Rate limit as one
   Renovate. Specs for HouseState batch apply (all-or-nothing, one undo step, scope refusals).
   Items stay single select (unchanged).
3. **Engine test failure** (`python3 scripts/engine_test.py`, place v10): "HouseBuilder > update:
   remove the load bearing wall, add a short wall with a doorway: part count matches a fresh build:
   expected 553, got 557". Since 16b, exterior Full/Stub/skin parts split at room edges at build time,
   and update() does not re-split exterior runs when rooms change. Make update() rebuild exterior runs
   whose bordering rooms changed (and refresh their `Rooms` attributes used by the cutaway), so update
   equals a fresh build. The controller re-runs the engine tests.

Done when `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes; commit on
claude/project-thread-88zi52, do not push.
