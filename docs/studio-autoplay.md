# Studio AutoPlay runbook

For a Sonnet Remote Control session on Ari's Windows PC, with the Roblox Studio MCP and `rojo serve`
connected. It plays one full round with one client and reports what happened. Expected wall time:
about 3 minutes. Ari only checks taste; this run checks that things work.

The autopilot is `src/client/dev/AutoPlay.luau`. It does nothing unless the game runs in Studio and
the Workspace attribute `AutoPlay` is true. It uses only the real remotes, prints lines starting with
`AUTOPLAY `, never touches UI, and ends with `AUTOPLAY PASS` or `AUTOPLAY FAIL <reasons>`.

Tool names differ by MCP version. Below, "the Studio MCP's run code, play, output and screenshot
tools" means whichever tools do those jobs.

## Steps

1. Open `RoModel.rbxlx` at `C:\Users\arika\Documents\GitHub\RoModel`. Confirm `rojo serve` is running
   and Studio is connected and synced (the Rojo plugin shows Connected). If not, start `rojo serve`
   in that folder and connect the plugin. Check that `StarterPlayerScripts` holds the `dev/AutoPlay`
   module (use the run code tool to look for it). Do not edit scripts in Studio.
2. In edit mode, with the MCP's run code tool, set the attributes: `workspace:SetAttribute("AutoPlay", true)`
   and `workspace:SetAttribute("AutoPlayHold", 10)`. The hold makes the autopilot wait 10 seconds (at most 20)
   in the lobby, the brief and on the finished house before it skips, and print `AUTOPLAY hold <phase> 10s`
   when each hold starts: take that phase's screenshot as soon as you see the line.
   Leave `RoundFast` alone: the autopilot turns fast lengths on through the debug menu remote.
3. Start Play (one client, the play tool; not Run, not several clients). Clear the output first so the
   run is easy to read.
4. Poll the output every 5 to 10 seconds for lines starting with `AUTOPLAY `. Take screenshots at
   these points (the screenshot tool, one each, name them as listed):
   - `01-lobby`: on `AUTOPLAY hold lobby`, the lobby list with names.
   - `02-brief`: on `AUTOPLAY hold brief`, the brief card visible.
   - `03-renovate`: on `AUTOPLAY hold renovate`, the finished house in the dollhouse view.
   - `04-walk-a`, `05-walk-b`: during `AUTOPLAY showcase`, the tour is at eye level in each house.
     Take one when the first house is on show and one for the second house.
   - `06-voting`: while a `AUTOPLAY vote` line appears, the star bar visible.
   - `07-results`: on `AUTOPLAY results`, the results screen.
5. Wait for `AUTOPLAY PASS` or `AUTOPLAY FAIL`. The whole run is about 2 to 3 minutes (fast lengths,
   real time showcase). If nothing new prints for 90 seconds, treat it as a failure, note the last line.
6. Stop Play. Then set the attributes back in edit mode: `workspace:SetAttribute("AutoPlay", false)` and
   `workspace:SetAttribute("AutoPlayHold", nil)`.
   Do not save the place with `AutoPlay` on. If you cannot be sure, do not save at all.
7. Write the report (path given by the coordinator): every `AUTOPLAY` line, every warning or error in
   the output (copy them whole, even ones that look unrelated), the screenshots with a one-line note
   each on anything odd (overlapping UI, wrong camera, missing house), and the verdict.

## Reading the lines

- `AUTOPLAY step N <kind> (<op>) -> ok` per probe step. A refused step is a problem.
- `AUTOPLAY vote slot=S (own house) -> <reason> (refusal expected)` is not a failure.
- `AUTOPLAY problem <what>` is printed as it happens; the same reasons repeat in the final FAIL line.
- Results: one row per house, and the own row (your display name) must be there.

## If it does not start

- No `AUTOPLAY start` line: the attribute was not true when play began, or Rojo did not sync the
  module. Set it again in edit mode, or set it during play (the module also starts when the
  attribute turns true later).
- `debug ... forbidden`: the debug menu access rules refuse this player. See `docs/debug-menu.md`.
