# Task 23: Phone check and Gate A (Ari)

One phone session for phases 1 and 2. Taste only: every functional check runs in task 22
(Studio pass) first, so do this after task 22 is done and its fixes are merged.

## Before you start: publish

1. Open `RoModel.rbxlx` in Studio (with Rojo synced to the phase 2 build), then
   File > Publish to Roblox As > Untitled Bigred Project (place 82250033676337).
   Saving to Roblox is not publishing: the dashboard must stop showing "Your game has not
   been published". Fill in the content rating questionnaire if asked and keep the audience
   private to you.
2. Play on a real phone signed into the same account, in landscape.

## Steps

1. **Phase 1 touch controls.** One-finger pan, pinch zoom, two-finger twist turns the view,
   two fingers sliding sideways turn it too, sliding up or down tilts. Does each feel
   natural, and does a twist ever turn into a zoom or tilt you did not mean?
2. **Placing.** Place, rotate and delete cabinets by touch; snap one back against a wall.
   No nudge arrows should show on the phone.
3. **HUD size.** Does it leave enough room to see the house?
4. **Renovate the kitchen.**
   - Use each ladder tier at least once (clean, repaint, refinish, reface, replace, remove).
   - Open the inspector report (clipboard in the top bar).
   - Long-press an object to see its info card.
   - Jump between rooms with the room chips at the top.
   - Watch the budget bar and the timer as you go.
5. **Points chip.** Does it read as "what I'd lose if voters like it", not as my score?
   Open the draft receipt from it.

Two small taste items from the build, answer if you have a view:
- The top bar shows one word for the budget state (Under, Near, Over). Keep it, or drop it
  and let the bar colour speak?
- The points chip has a dashed frame. Does that framing read right?

## Gate A

Does placing and rotating furniture feel good on a phone? Answer **yes**, or list what feels
wrong. Those items become the first tasks of phase 3.

## Taste question (no gate)

Does fixing versus replacing feel like a real choice?

## Phone notes so far
- `phase2-23/phone-idle.png` (idle HUD on the phone): avatar stands outside the house, blue patches on the floor, points card shows -249 at $0 spent, wall stain is a barely visible sliver. Ari's comments to follow.

## Ari's feedback, round 1 (2026-12-16, more coming, record only)
Screenshots: `phase2-23/phone-belt-report.png`, `phone-ghost-near-wall.png`, `phone-ghost-no-snap.png`.

Verbatim:

> I pressed reface too and the color was difficult to get to match;
>
> I think since others replaced door and on the broken one I needed to replace entirely?
>
> Dragging cabinet did not auto clip to wall of rotation wasn't correct... should auto rotate on proper drag
>
> Back & forth and rotate arrows are confusingly similar also

> For future; no seperate kitchen/dining buttons; rooms in scope should be salient and visible
> No $, $$, $$ text, users can see price, its pobvious. clicking on each button though should say what they each are; as game creator i am even a little ensure which is terrible sign for users
>
> GUI should hug phone edges too, currently weirdly floating in middle opf screen
>
> Before we continue we should also decide onm a branding for the GUI; can we outline some options and I will select?
>
> Idea we should explore: Minor but if i press a clen button/ then press off... can we coinsider this a "check press"... only way to cancel is to press x or switch; what is game design standard here?
>
> For point mey in screen; no need to show 800, lets just show the point effects of the things left to do; then when ratings come in they add to final score
>
> So star screen will just show needed fix & buydget modifiers; any ideas for making that presentation more semless?
>
> BTW eventually furnituren menu will need to be categorized.... also eventually we should edit bc we users shld be able toi pick countertop as well is door color.... for weird gaps the counter should auto-expand (like in bloxburg... and coinnect to nearby
> currently wall between kitchjen and living room is no clip
>
> Correction: snapping is broken entirely, failure isnt just for the aut-rorate
>
> also the timer counting down jitters displays which are dependent to it.. (star and checklist)

Open questions from Ari to answer when told to: GUI branding options; whether tapping away should
confirm a clean; how to present fix and budget point effects; why only the broken cabinet needed
replacing.

## Sorted list (feedback complete, 2026-12-16). Nothing fixed yet.

GUI changes wait on the branding and palette choice (drafted in a separate thread).

### Bugs
1. Wall snapping is broken entirely (Ari's correction). Screenshots: `phone-ghost-near-wall.png`,
   `phone-ghost-no-snap.png`. The task 22 pass only moved a piece along the west wall with the arrow
   keys, so touch drag snapping was never checked there.
2. Dragging does not auto-rotate the cabinet to face out from the wall.
3. Furniture can partly overlap walls when placed, on all walls (confirmed by Ari). Ari's words:
   "true for all walls actually, they there seemed to be a small htibox inside the furntiture, but
   snap didnt work and partial overlap with the wall". So the collision box looks smaller than the
   model.
4. The timer counting down makes the displays beside it (star card, checklist) jitter.

### Design changes, later
- Rooms: no separate Kitchen and Dining buttons; rooms in scope should be visibly salient.
- Prices: drop the $, $$ text under the price.
- Belt: pressing a button should say what it is (even Ari was unsure what they do).
- GUI should hug the phone edges; it currently floats toward the middle.
- Back and forth arrows and the rotate arrow look confusingly similar.
- Reface: matching the existing color was hard.
- Tool selection idea: pressing a tool (for example clean) then tapping away counts as confirming;
  only X or switching tool cancels. Ari asks what the game design standard is.
- Points: do not show the large number; show only the point effect of what is left to do, plus
  budget modifiers. Ratings add to the final score later. Ari asks for ideas to present this more
  seamlessly.
- Furniture menu will need categories.
- Countertop color should be pickable, as well as door color.
- Counters should auto-expand over odd gaps and join neighbours (as in Bloxburg).

### Question from Ari to answer
- Why did only the broken cabinet need replacing entirely when the others allowed replacing the door?
