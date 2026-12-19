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
