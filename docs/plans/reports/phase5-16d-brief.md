# Phase 5 task 16d brief: floor choices and hidden hardwood (2026-12-18)

Owner: luau-implementer. Review: reviewer (Opus; budget and surprises). Report: docs/plans/reports/phase5-16d.md.
Never use em dashes. Run after 16c (same branch).

Ari: "On floor edits I couldn't get them to match... allow texture selection for replace (different
materials, different prices) so we always have options... refinishing/replacing carpet may reveal
hardwood... if we select a wood it won't build it, just the notice (we found hardwood under carpet!)".

1. **Floor replace options** (`Palette.surfaceReplace.floor`, Ladder.options, Budget, OptionPicker
   swatches): about 8 options in families with prices per m2 in today's bands (carpet 30 now):
   budget carpet, plush carpet, sheet vinyl, vinyl plank, laminate, oak hardwood, ceramic tile, stone
   tile, using existing MaterialVariants (src/materials, MaterialAssets) and colours; no new uploads
   unless one is truly missing (then reuse the closest). Plus a "match" option: the original start
   finish of the patch being replaced (so a strip or half room can blend), priced at the cheapest
   option. Server validates every option id (bad ids refused). Existing specs updated.
2. **Hidden hardwood**: the existing good surprise `hardwood` (src/server/zones/ZoneSurprises.luau,
   random per round, same for every player) changes behaviour: it is revealed only when the player
   replaces that floor with a WOOD option (laminate, oak, or new family flag `wood = true`); then the
   floor shows refinished original hardwood (plank_oak look) instead of the chosen wood, the cost is
   about a third of the oak price for that area (replace the refund maths in Budget.revealed for this
   surprise accordingly), and the existing surprise notice fires ("Good news: Hardwood found under
   carpet!" style, existing toast). Choosing carpet, vinyl or tile builds as normal and never reveals.
   Results screen: if a round had hidden hardwood and the player never revealed it, show one row
   "Missed: hardwood" (no paragraph; same row style as other results rows), only to that player.
   Bots: may pick wood options and reveal too (keep BotPlanner valid).
3. Specs: each option prices; match option equals start finish; hardwood reveal only on wood picks,
   same for all players in a round, cost one third; non-wood never reveals; bad option ids refused.

Done when checks pass (`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`),
commit on claude/project-thread-88zi52, do not push.
