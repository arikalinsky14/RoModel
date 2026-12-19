# Round autotest task 4: Studio AutoPlay and runbook

Base acbacec. Files: `src/client/dev/AutoPlay.luau` (new), `docs/studio-autoplay.md` (new),
`src/client/Main.client.luau` (require plus one `AutoPlay.start()` at the end).

## What it does
`AutoPlay.start()` returns unless `RunService:IsStudio()`; then it runs once when Workspace attribute
`AutoPlay` is true (now, or later through GetAttributeChangedSignal). One task plays: lobby (Debug fast,
skip at 4 names or 15 s), brief (skip after 1 s), renovate (addTime 60, wait for a PlacementsChanged
snapshot with locked == false, 1 s settle, `RoundProbe.plan(brief.zone, brief.budget, round)` through the
remotes, skip), showcase (never skipped; Vote 5 to the first other house, 3 to the rest once
`GetServerTimeNow() >= unlockAt`; own house vote printed, refusal expected), results (row count equals
house count, own row by DisplayName). Prints `AUTOPLAY PASS` or `AUTOPLAY FAIL <reasons>`; no second round.

## Choices
- Op to remote: place, renovate, renovateMany, remove, undo, redo, editWall, replace, move map to the
  same name with a capital letter. EditWall is called with exactly `#args` arguments (the server refuses
  extra ones); the others unpack 10 so nil holes keep their place.
- Gaps: Debug 0.6 s, house 0.15 s, EditWall 0.6 s. `rate_limited` waits 1.2 s and retries once.
- A step refused, or any remote error, is recorded as a reason and the run goes on.
- Own slot from the player attribute `PlotSlot` (as Main does); round state from RoundState plus GetRound.

## Not run
Client code cannot run here. check.sh passes (stylua, selene, luau-lsp analyze, build, unit, engine
analyze). First real run is task 5.

## Concerns
1. The unlock wait trusts `snapshot.locked == false` from PlacementsChanged; if the server does not push
   a snapshot at unlock, the run records "own house never unlocked" after 20 s and tries the plan anyway.
2. In the lobby the human is counted for the 4 names, so with one client the bots fill 3; `full=false`
   in the lobby line means the 15 s cap was hit.
3. The Studio player needs Debug access (DebugAccess); otherwise `forbidden` fails the run.
