# Round autotest task 5: first Studio AutoPlay run

Verdict: **AUTOPLAY PASS**. Branch `claude/project-thread-kiiuc5` at 05c33f4, Studio 1 client, Rojo 7.7.1.

Wall time: about 1.5 minutes from Play start to `AUTOPLAY PASS` (about 10:11:40 to 10:13:10 PM local, estimated from tool timing; no stopwatch was run).

## Setup notes

- Studio already had `RoModel.rbxlx` open. `rojo serve` started fine on port 34872.
- The Rojo plugin first showed an old `WebSocket error: 400` dialog. I dismissed it and clicked Connect by sending mouse input to the plugin widget (the MCP cannot press the Rojo Connect button any other way). It connected and synced; `StarterPlayerScripts.Client.dev.AutoPlay` then existed.
- `AutoPlay` attribute set true in Edit, then set back to false after Play stopped. The place was not saved.

## AUTOPLAY lines (complete output log)

```
RoundService: started
RoundService: debug fast true by BIgred914
AUTOPLAY start player=Bigred slot=0 phase=lobby
AUTOPLAY debug fast true -> ok
ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type
ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type
ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type
AUTOPLAY lobby names=Bigred,RubyRoofs09,sage_lane,TheoTT full=true
RoundService: debug skip by BIgred914
RoundService: round 1 brief
AUTOPLAY debug skip nil -> ok
AUTOPLAY brief zone=kitchen budget=7500
RoundService: debug skip by BIgred914
RoundService: round 1 renovate
AUTOPLAY debug skip nil -> ok
RoundService: debug addTime by BIgred914
AUTOPLAY debug addTime 60 -> ok
AUTOPLAY renovate zone=kitchen budget=7500 steps=11
AUTOPLAY step 1 door (editWall) -> ok
AUTOPLAY step 2 ceilingLight (place) -> ok
AUTOPLAY step 3 wallRemove (editWall) -> ok
AUTOPLAY step 4 paint (renovate) -> ok
AUTOPLAY step 5 refinishFloor (renovate) -> ok
AUTOPLAY step 6 ceiling (renovate) -> ok
AUTOPLAY step 7 itemTier (renovate) -> ok
AUTOPLAY step 8 place (place) -> ok
AUTOPLAY step 9 undo (undo) -> ok
AUTOPLAY step 10 redo (redo) -> ok
AUTOPLAY step 11 remove (remove) -> ok
AUTOPLAY renovate done steps=11/11
RoundService: debug skip by BIgred914
RoundService: round 1 showcase
AUTOPLAY debug skip nil -> ok
AUTOPLAY showcase houses=4
AUTOPLAY vote slot=1 stars=5 -> ok
AUTOPLAY vote slot=3 stars=3 -> ok
AUTOPLAY vote slot=2 stars=3 -> ok
AUTOPLAY vote slot=0 (own house) -> own_house (refusal expected)
RoundService: round 1 results
AUTOPLAY results rows=4 houses=4
AUTOPLAY row rank=1 slot=2 name=sage_lane stars=3.7 votes=3 final=766
AUTOPLAY row rank=2 slot=1 name=RubyRoofs09 stars=4 votes=3 final=756
AUTOPLAY row rank=3 slot=0 name=Bigred stars=3.5 votes=3 final=439
AUTOPLAY row rank=4 slot=3 name=TheoTT stars=3.2 votes=3 final=397
AUTOPLAY PASS
```

## Warnings and errors

Only one kind, printed three times, early in the run (during the lobby/brief phase):

```
ContentId: rbxassetid://203785492 failed due to: Asset type does not match requested type
```

No script errors, no AUTOPLAY problem lines. The asset id 203785492 is some asset used as the wrong type (probably a Sound or Decal id used as a mesh or image); worth tracing separately.

## Screenshots

Saved in `docs/plans/reports/round-autotest-5/`. The run moves faster than I could screenshot (the autopilot skips phases through the debug menu), so **I missed 01-lobby, 02-brief, the second-house walk, and a standalone voting shot**. I did not fake any of them. What I have:

- `03-renovate-early.jpg`: dollhouse view during renovate, caught right after `renovate` started (before the 11 steps finished), so it is not the finished house. Shows the cutaway house from above, a top-right budget bar ($0 / $7,500, +40) and a +336 score panel with Door, Countertop, Floor, Stain rows, timer 11:00, undo/redo buttons and the dots menu top-left. Nothing overlapping; looks clean.
- `04-walk-a.jpg`: showcase, eye-level camera inside a kitchen. Dark wood sink cabinet in front, wood door and white fridge on the right, striped wallpaper. The star bar (B button and stars 1 to 5, page dots above) is visible at the bottom. The camera is at eye level, not a dollhouse view.
- `05-walk-a-later-voting.jpg`: a few seconds later, still eye level in the same kitchen, camera turned: floral wallpaper wall, stove, fridge, wood counter with a plant, wall cabinet, window. Star bar visible again, so this doubles as the voting screenshot (the first vote logged just before it, `vote slot=1 stars=5`). All four page dots shown with the first lit.
- `07-results.jpg`: results screen: ranked rows sage_lane 3.7 stars +766, RubyRoofs09 4.0 +756, Bigred 3.5 +439 (own row, outlined), TheoTT 3.2 +397. The background is dim and dark, a house roof from above. The own row is present as required.

Odd things worth a look:

- The tour appears to stay in the first house for both shots; I cannot confirm from screenshots that the camera visits the other houses.
- The results screenshot background is very dark (night-like), which may be intended dimming.
- The 4th row (TheoTT) is drawn smaller than the other three; looks like the design, not a bug.

## Suggestions for the next run

- To catch lobby and brief shots, the autopilot would need to hold a phase for a few seconds in a screenshot mode (or take its own screenshots).
- The runbook says to poll every 5 to 10 seconds; the whole round lasts about 90 seconds with debug skips, so polling cannot see the early phases.
