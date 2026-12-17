# Alpha roadmap: Phase 3, round loop (weeks 7 to 8)

Copied from the alpha roadmap (Claude Doc "RoModel alpha roadmap",
https://claude.ai/artifact/AQtf3Td4UggVHt7eMukQuG, phase chart) and the design doc (Claude Doc
"Renovation game design doc", id 91108e72-b6c6-46b4-b406-d210cd2e490c), read with the Docs
connector on 2026-12-17. The plan (`docs/plans/phase3.md`) and Ari's answers in it win where
they differ from these excerpts.

- Lobby, brief reveal, renovate, showcase tour with a before and after toggle.
- Bots fill empty slots; blind star voting with fair averaging.
- Live rating reveal, then the points receipt from last place up.

Gate B follows this phase: friends ask for a second round without being prompted.

## Design doc excerpts

### Core loop and round structure

A round runs about 12 to 14 minutes for a server of up to 8 players. Each player renovates a private copy of the same house zone, so nobody can interfere with anyone else.
- Lobby (about 60 s). Players wait in a show-set lobby and rate saved builds from earlier rounds, so the game is playable even before a server fills.
- Brief (15 s). The house, the zone (2 to 3 connected rooms), the client brief and the budget are revealed. Example: "First-time buyers, warm and modern, $30k, kitchen and living room."
- Walkthrough (30 s, skippable). A quick tour of the zone; the inspector's report lists what must be fixed.
- Renovate (8 min). The core of the game: fix, repaint, reface, replace and place furniture against a live budget bar.
- Showcase and voting (about 2 min). Each house gets a 15-second tour with a before/after toggle. Players rate every house except their own, 1 to 5 stars.
- Results (about 45 s). Ratings reveal live first, then the receipt: spend against budget, with every change shown as plus or minus points. Final ranks, rewards and XP follow, then back to the lobby.
One zone per round, not a whole house, keeps the renovate phase finishable on a phone in 8 minutes. Bigger houses come back as multi-room zones in later content.

### Client briefs and budget variety

Client briefs pair a client with a style and a budget, and voters see the brief. Examples: "First-time buyers, warm and modern, $25k"; "Retired couple, cozy and accessible, $40k"; "Investor flip, broad appeal, $60k". Budgets come from the zone's reference cost (below).
Budget variety. Everyone in a round shares one budget, so variety is between rounds, not between players. Each zone has a hand-set reference cost: what a sensible mid-range reno of it costs. Each round draws a tier, then a small jitter, rounded to the nearest $500:

| Tier | Share of reference cost | Chance |
|---|---|---|
| Tight | 80% | 30% |
| Standard | 100% | 50% |
| Generous | 125% | 20% |

Jitter is ±5%. The tier name appears on the brief, so players know what kind of round they're in. Pro briefs draw Tight more often.

### Voting and results

Voters judge the transformation against the brief, without seeing what anyone spent. The budget only bites at the reveal.
- Showcase order is random. Each house gets a 15-second camera tour: the before state for 3 seconds, then the after, with a hold-to-compare button.
- Ratings are 1 to 5 stars. Voting unlocks after 5 seconds on a house, and nobody rates their own.
- Anti-troll. Ratings use the shrunk average from the scoring section; a voter who gives every house the same star count is ignored for that round. Players whose votes track the room's consensus earn a small "good eye" XP bonus, which rewards honest voting.
- Results reveal, in two acts. First the ratings land live: stars tick up as each house's votes are counted and the standings reshuffle in real time. Then the receipts print, one player at a time from the bottom of the standings: design points, then each budget and fix line as plus or minus points, then the final standings settle. Top 3 get a podium moment and a before/after card.
- Rewards. Cash and XP for placing, a participation reward for finishing, and a small bonus for voting on every house.
- Lobby voting. Finished builds are saved and fed into the lobby, where waiting players rate them. This fills empty servers, gives creators more ratings and builds a library of rated builds for tuning.

### Technical architecture (excerpt)

The server owns the truth. A client sends an intent ("refinish these cabinets with walnut stain"); the server checks it against the catalog and the player's ledger, applies it, and replicates the result. The client shows previews instantly using the same shared math, so the game feels fast without trusting anyone's numbers.
The action service and budget ledger, highlighted, are where cheating would happen, so they are written and tested first.
- Language and tooling. Luau, edited as files with Claude Code, synced into Studio by Rojo, versioned in Git. StyLua, selene and luau-lsp check every change; Wally manages packages.
- Studio link. Studio's built-in MCP server lets Claude Code inspect the place and run playtests.
- Interface. React-lua, so layouts can switch cleanly by screen size and Claude can write familiar React patterns.
- Player data. ProfileStore on top of DataStores: unlocks, XP, cash, portfolio. Saved builds store only item id, snapped position and rotation, tier and swatch per object, which keeps them small enough for lobby voting and replays.
- Security. Rate-limited remotes; the server recomputes every cost and checks every placement against the grid and collisions.
- Performance. Player plots sit far apart, with StreamingEnabled so phones only load what is near the camera.
- Assets. Furniture assembled from a modular piece library (see the furniture system section), dressed with MaterialVariants made from Poly Haven and ambientCG textures (CC0). Kenney's kits serve only as greybox placeholders. Roblox's mesh and texture generators fill gaps, and any Toolbox model is stripped of scripts.

### Scoring

Unchanged from phase 2 (see `docs/design/roadmap-phase2.md`): adjusted stars (3 x 3.0 + sum) / (3 + votes), a voter who gives every house the same rating is ignored, budget multiplier, flat 10% per unfixed required fix, shown only as points.
