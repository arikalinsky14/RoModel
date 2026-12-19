# Plot streaming Studio check

Branch `claude/perf-audit-1797647177`, built with `rojo build` into a separate place file and run
as a normal playtest (one client; the MCP offers no Local Server). The server held 4 plots
(Plot_0 own, Plot_1 to Plot_3 bots). Round sped up with the debug menu (`fast` on).

| Step | Result |
|---|---|
| 1. Renovate: client holds only its own plot | PASS. Server `workspace.Plots` had 4 children, client had 1 (Plot_0). |
| 2. Last 25 s of renovate: other plots appear | PASS. Client at 1 plot with 25 s left, all 4 by 22 s left (next 3 s sample). Descendant count in Plots stayed at 4349 from then on. |
| 3. Showcase tour visits every house, no long pause | PASS with a caveat. Sampled every 1.5 s from 16 s left: camera stayed nearest Plot_3, then Plot_1, then Plot_2, each about 4 to 5 s, no gap, no part-count change, no empty frames. The sampling began after the first step, so I did not see the own-house step itself. Screenshot: `perf-audit-studio/results.jpg` (results screen over the tour). |
| 4. Next renovate drops other plots | PASS. Client went from 4 plots to 1 as soon as the lobby began (round 2) and stayed at 1 through renovate. |
| 5. Own plot, camera, placing in renovate | PASS. House rendered fully, dollhouse camera and HUD normal (`perf-audit-studio/renovate-round2.jpg`). A `Place` of a kitchen cabinet through the remote succeeded and the plot gained 6 descendants. |

Not covered: real second human client (bots only), mobile memory numbers, and a visual check of
the tour's first step. Nothing failed. No code was changed.

## Recheck (commit 0df11e1)

**Result: FAIL on steps 1 and 4. Do not merge as is.** Same setup as above (one human client,
bots, debug menu `fast` on, `rojo build` place), over two rounds.

| Step | Result |
|---|---|
| 1. Renovate: client holds only its own plot | FAIL. Round 1 (30 s) and round 2 (45 s, sampled from 43 s to 4 s left): the client held Plot_0 to Plot_3 the whole time. |
| 2. Last 25 s of renovate: other plots arrive | Cannot be judged, they never left. |
| 3. Tour visits every house from the first step | PASS. Sampled from the start of showcase: Plot_3 (t=0), Plot_0 (t=6), Plot_2 (t=12), Plot_1 (t=18). In a second run the stars were dimmed only for the first second or two of a house (before unlock); no house stayed inactive. |
| 4. Next renovate drops other plots | FAIL. Round 2 renovate still held all 4. |
| 5. Own plot placing and camera | PASS. A kitchen cabinet `Place` succeeded (+6 descendants), dollhouse camera and HUD normal. |
| 6. PlotService warnings | PASS. No "streaming plot failed" warning. Only asset content load errors, unrelated to PlotService. |

### Cause and a tested fix

`workspace.StreamOutBehavior` is `Default`, which only streams out under low memory. Once a plot
has reached a client it stays, even after it is no longer persistent for that player.

As a test I set `StreamOutBehavior = Opportunistic` in my throwaway Studio window only (no file
changed) and played again: round 2 renovate held only Plot_0 (43 s left), all 4 were back by 25 s
left, and the tour visited all four houses. Suggested change: set `StreamOutBehavior` to
`Opportunistic` on Workspace in `default.project.json`, then recheck.

### Correction to the first check above

Its step 4 PASS was wrong evidence. The plot count fell to 1 in the lobby because the bot plots
were removed there, not because anything streamed out. Its step 1 sample was from round 1, before
the other plots had ever reached the client. Neither showed that stream-out works.

## Recheck 2 (commit 9b00134)

**Result: PASS on all six.** Built from a separate worktree; one human client plus bots (4 houses),
debug menu `fast` on. `workspace.StreamOutBehavior` read `Opportunistic` in the running client.

| Step | Result |
|---|---|
| 1. Renovate: client holds only its own plot | PASS. Round 2, bots present: only Plot_0 at every sample from 44 s to 26 s left. Round 1 (30 s renovate) showed only Plot_0 at 27 s left. |
| 2. Last 25 s: other plots arrive | PASS. Round 1: all 4 at the 25 s sample. Round 2: all 4 by about 21 s left. |
| 3. Tour visits every house from the first step | PASS. Round 1: Plot_3, 1, 2, 0. Round 2: Plot_2, 0, 1, 3. Stars were dimmed only for about a second at the start of a house (before unlock); no house stayed inactive. |
| 4. Next renovate drops other plots again | PASS. Round 2 as in step 1, and round 4 also held only Plot_0 with 4 houses in the round. |
| 5. Own plot placing and camera | PASS. Round 4 kitchen cabinet `Place` succeeded (+6 descendants), dollhouse camera and HUD normal. |
| 6. PlotService warnings | PASS. None in Output; only unrelated asset content load errors. |

Not covered: a second real human client, and memory numbers on a phone.
