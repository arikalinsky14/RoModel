# Alpha roadmap: Phase 2, renovation layer (weeks 5 to 6)

Copied from the alpha roadmap (Claude Doc "RoModel alpha roadmap",
https://claude.ai/artifact/AQtf3Td4UggVHt7eMukQuG) and the design doc (Claude Doc
"Renovation game design doc", id 91108e72-b6c6-46b4-b406-d210cd2e490c), read with the Docs
connector on 2026-12-16. The plan (`docs/plans/phase2.md`) and Ari's answers in it win where
they differ from these excerpts.

- Keep to Remove action ladder, driven by worn, damaged and broken condition.
- Inspector report with required fixes; one hidden surprise behind a wall.
- Live budget bar and the 8-minute renovate timer.

No gate follows this phase on the roadmap (Gate B follows the round loop). Gate A
(placing and rotating furniture feels good on an iPhone) was deferred from phase 1 and is
asked at the end of this phase.

Notes on reading the excerpts:

- "Beside it, -80 points if you stop now" and "the budget bar and its live multiplier" are
  shown as an expected-points chip with no words or multipliers (plan decision 13, hard
  rules 2 and 3).
- Costs in the tables are the design doc's rough shares; the plan's decision 12 sets the
  placeholder prices actually used.
- "An apply to toggle" and "bulk apply" are out of phase 2 (plan decision 27).

## Design doc excerpts used to build phase 2

### Budget and scoring

Final score = adjusted star rating × budget multiplier, minus a flat cost for each required fix left undone. Voters rate looks blind; the multipliers land during the results reveal.

**Adjusted stars.** A shrunk average so a few votes can't swing it: (3 × 3.0 + sum of stars) ÷ (3 + number of votes). A voter who gives every house the same rating is ignored for that round.

**Overrun.** r = (spent − budget) ÷ budget.

**Required fixes.** Each required fix left undone costs a flat 10% of the score after the budget step (not compounding), so every fix is worth the same points and the to-do panel's rows never shift. Decided by Ari 2026-12-17.

The curve is smooth on purpose: a stepped penalty would teach players to stop at 9.9% over. The two strategies stay close: a 4.8-star house 10% over scores about 4.43, and a 4.2-star house 20% under scores about 4.41.

#### Rules

Overspending is always allowed. The budget never blocks a purchase; it only costs score.

A live budget bar shows spent against budget: sage below 90%, amber from 90% to 105%, brick above 105%. Beside it, "−80 points if you stop now".

Every action previews its cost and the bar's new position before the player confirms.

The 0.85 rate and the 5% grace are starting values, to be tuned with A/B tests once real players arrive.

#### What players see: points, never multipliers

The multipliers stay under the hood. Players only see whole points gained or lost, which a 9-year-old reads as easily as an adult.

Stars become design points: 200 per star, so a perfect 5.0 is 1,000.

Each adjustment shows as the points it moved, applied in a fixed order (budget, then required fixes), so the lines always add up to the final score.

| Receipt line | Points |
|---|---|
| Design, 4.6 stars | 920 |
| Over budget by 20% | −199 |
| Leak left unfixed | −72 |
| Final | 649 |

Coming in under budget shows as a plus line instead: 20% under on a 920 design is +46.

### Renovation actions: fix or replace

Every object offers the same ladder of actions, cheapest to most expensive. Each step up costs more, changes more and fixes worse damage, so the cheap options have a ceiling and the choice always matters.

| Action | What it changes | Damage it fixes | Style range | Cost (share of replacing) |
|---|---|---|---|---|
| Keep | Nothing | None | As is | Free |
| Clean and repair | Grime, scuffs, loose parts; form and colour stay | Worn | None | About 5% |
| Repaint | Colour only; shape, hardware and texture stay | Worn (hides stains, not damage) | Swatch set | About 10% |
| Refinish | Surface material and finish: wood stain, regrout, reglaze, matte or gloss | Worn, damaged surface | Finishes for that material | About 25% |
| Reface | New fronts on the same frame: cabinet doors, counter overlay, new upholstery, new hardware | Worn, damaged | Styles that fit the existing footprint | About 45% |
| Replace | A whole new catalog item, any style, any spot | Everything | Full catalog, budget to premium lines | 100% |
| Remove | The object is gone and the space is free | Not applicable | Not applicable | Demolition fee, about 5% |

Example, a kitchen's dated oak cabinets: repaint $1,200, refinish $2,500, reface $6,000, replace $14,000 (mid-range line). All costs are placeholders to tune in playtests.

**Condition gives the ladder its teeth.** Every object has a condition: Good, Worn, Damaged or Broken. Clean or repaint fixes Worn. Damaged needs refinish or reface; paint over damage shows as a visible "painted-over" flaw that voters can see. Broken (a cracked door, a leaking tap) needs reface or replace, and is often a required fix.

#### Fixes that feel like renovating, not clicking for cash

**Damage looks real, never flagged.** A water stain on the ceiling, a sagging cabinet door, a cracked tile, a flickering light. No exclamation marks, sparkles or glowing "fix me" outlines.

**Required fixes arrive as an inspector's report:** a short checklist with small icons, opened from the top bar. It reads as grown-up to older players and works as a picture checklist for younger ones.

**Every fix is a choice.** The cheap repair works but stays visible (a patched tile, a painted-over stain); the proper fix costs more and disappears. Voters notice the difference.

**Looking pays.** A stain under a window hints at a leak behind the wall, so careful players find problems before demolition reveals them the expensive way.

**Calm feedback.** Real tool sounds and a short settle animation. No coin bursts, floating "+$" numbers, combo counters or screen shake.

#### Depth for older players, a ramp for younger ones

**Brief difficulty: Starter, Standard, Pro.** Starter highlights damage, gives generous budgets and has few hidden problems. Pro has no highlights, tight budgets, hidden problems and clients with must-haves ("needs a home office").

**Servers match by level band,** so veterans aren't stuck in Starter rounds and new players aren't crushed.

**Assists fade out.** Damage highlighting is on for new players and switches off around level 5, with a settings toggle for anyone who wants it back.

#### How players tell the options apart at a glance

**Same order, same icons, everywhere.** The tool belt always runs left to right from Keep to Replace, with Remove set apart at the end. Icons: sponge, roller, sander, cabinet door, crate, sledgehammer.

**A cost ramp in one hue.** Tier buttons step from light to dark blueprint blue as cost rises, plus $ to $$$$ chips, so order reads without relying on colour alone. Remove is brick red because it is destructive.

**Price and consequence on every button.** Each shows its exact cost, and the budget bar previews where it lands, including the points it would cost.

**Locked options show why, without words.**** The greyed button carries the damage icon; tapping it gives a small shake and lights up the tiers that would work. Players learn the rules by trying.

**Preview before paying.** Choosing an option shows the result on the object as a ghost. Holding the compare button flips to the before state. Confirm or cancel.

**Different results look different.** Repainted cabinets keep their dated knobs and raised panels; refaced ones get new doors and hardware. The visual gap between tiers is what tempts players to spend.

**Each tier has its own feedback.** A roller swipe, sander dust, doors swapping out, a crate drop, a sledgehammer smash. Distinct sound and motion make the tiers feel different, not just cost different.

**Bulk apply.** "Apply to all matching cabinets" and "paint the whole room" turn twelve taps into one, which matters most on a phone.

Surfaces use the same ladder. Walls: repaint, wallpaper (refinish), replace drywall. Floors: clean, refinish hardwood, replace with tile, plank or carpet. Fixtures: reglaze a tub (refinish) or replace it.

### Houses, eras, required fixes and surprises

Launch with 3 houses, each split into 2 to 3 zones, each dated in a recognisable era so the "before" is funny and the "after" is satisfying.

| House | Era signature | Zones |
|---|---|---|
| Ranch house | 1970s: wood paneling, shag carpet, avocado appliances, harvest gold tile | Kitchen and dining; living room and den; bathroom and bedroom |
| Builder-grade colonial | 1990s: honey oak cabinets, polished brass, beige carpet, popcorn ceiling | Kitchen and family room; primary suite |
| Faux-Tuscan townhouse | 2000s: sponge-painted walls, dark cherry cabinets, speckled granite, wrought iron | Kitchen and living room; bathroom and bedroom |

A 1950s cottage (pink bathroom tile, linoleum) is the first post-launch house.

**Client briefs** pair a client with a style and a budget, and voters see the brief. Examples: "First-time buyers, warm and modern, $25k"; "Retired couple, cozy and accessible, $40k"; "Investor flip, broad appeal, $60k". Budgets come from the zone's reference cost (below).

**Budget variety.** Everyone in a round shares one budget, so variety is between rounds, not between players. Each zone has a hand-set reference cost: what a sensible mid-range reno of it costs. Each round draws a tier, then a small jitter, rounded to the nearest $500:

| Tier | Share of reference cost | Chance |
|---|---|---|
| Tight | 80% | 30% |
| Standard | 100% | 50% |
| Generous | 125% | 20% |

Jitter is ±5%. The tier name appears on the brief, so players know what kind of round they're in. Pro briefs draw Tight more often.

**Required fixes.** Each round has 2 to 4, listed in the inspector's report and shown through real damage, never red tags: a leak under the sink, a broken window, exposed wiring, a rotted floorboard. Each one left undone costs a flat 10% at results.

**Surprises.** Demolishing or opening certain spots reveals something, like on a reno show. Most cost money (mold behind a wall, old wiring); some help (hardwood under the carpet, cheap to refinish). Surprises are fixed per zone, not random, so every player faces the same hidden conditions. Fair rounds, and experienced players learn where they hide, which is mastery rather than luck.

### Controls and cross-platform

One input model for every device: tap or click to select, then act from a fixed tool belt. Dragging is a shortcut, never a requirement, so nothing depends on precise finger movement. PC gets the same flow plus hotkeys and hover.

#### Camera: build in a dollhouse, not on foot

During Renovate, the avatar steps aside and the camera switches to a 3/4 "dollhouse" view of the zone. As in The Sims' build mode, walls between the camera and the room drop to knee-high stubs and anything mounted on them (cabinets, shelves, art) goes with them; tall furniture blocking the view turns see-through. Everything returns as the camera moves on, with a quick fade rather than a pop.

Touch: one finger on empty floor pans, pinch zooms, two-finger drag orbits all the way around the room, and quarter-turn buttons snap the view 90 degrees at a time. Mouse: right-drag orbits, middle-drag or WASD pans, scroll zooms.

Room chips along the top jump the camera to each room in one tap. Under the hood, each wall segment knows which way it faces; the client cuts any wall that faces the camera and sits between it and the room's centre, using LocalTransparencyModifier and a stub swap, so the cutaway costs no network traffic.

#### Selecting and acting

Tap an object or surface to select it; it gets an outline and the tool belt fills with its actions. The belt sits in a fixed spot, never at the object, so a thumb never covers what it is changing.

Long-press (touch) or hover (mouse) shows an object's condition and the reason for any locked option. No information is hover-only.

Undo and redo are always on screen. Mis-taps happen on phones, and one-tap undo makes them harmless.

#### Placing furniture

Tap an item in the catalog. A ghost appears in the middle of the view, already snapped to the floor grid.

Move it by dragging, or by tapping the spot where it should go. Arrow buttons nudge it one grid step.

Rotate with a button: tap for 90 degrees, hold for 15-degree steps. PC: R and Q/E.

Confirm with a large check button, or cancel with X. Placement happens on confirm, not on finger release, so a slipped finger never places anything. PC: click to place, Esc to cancel.

Smart snapping does the fine work: sofas back against walls, wall items attach to walls, rugs centre under tables, and a red ghost plus a short reason shows when a spot is blocked.

#### Surfaces

Tapping a wall selects the whole wall. An "apply to" toggle switches between this wall, this room and every wall in the zone. Floors work the same way.

#### Layout rules

Touch targets at least 44 points square (Apple's guideline) with space between them.

Primary actions in the bottom-right thumb zone (confirm, rotate, undo); the catalog drawer on the left. Nothing important in the top corners, where Roblox's own buttons sit.

Respect the notch and home indicator: ScreenGuis use ScreenInsets = CoreUISafeInsets.

Size and position UI with Scale, not pixels, plus text size limits so labels stay readable on an iPhone SE and don't balloon on a monitor.

Switch layouts by GuiService.ViewportDisplaySize (Small, Medium, Large), not by guessing the device. iPad and phone share the touch flow; iPad gets a roomier layout.

Show key hints only when UserInputService.PreferredInput reports keyboard and mouse, and swap them live when the player changes device. Bind actions once through the Input Action System so touch buttons, keys and later a gamepad trigger the same action.

Landscape only for the first release (StarterGui.ScreenOrientation).

Light haptics on confirm and on reaching the red zone of the budget bar (HapticEffect).

**Performance on phones.** Low-poly models, a small shared set of textures, and a cap on objects per zone. Target a steady frame rate on a mid-range iPhone, and test weekly on a real phone, not only in Studio's device emulator. A gamepad layout for console comes later; building on the Input Action System now keeps that cheap.

### UI layout

One layout scales from phone to monitor. The view stays in the middle, the catalog on the left, the tool belt along the bottom and commit controls on the right, where a thumb rests.

The top-left corner stays empty for Roblox's own buttons. The budget bar and its live multiplier sit top right, always visible. Other phases reuse the same frame: the lobby swaps the catalog for builds to rate, and voting swaps the tool belt for the star row and the before/after toggle.
