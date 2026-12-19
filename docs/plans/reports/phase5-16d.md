# Phase 5 task 16d report: floor replace choices and hidden hardwood

## Floor options
`Palette.surfaceReplace.floor`: carpet 30, carpet_plush 40, vinyl_sheet 35, vinyl_plank 45, laminate 50 (wood),
plank = oak hardwood 75 (wood), tile 60, stone 90, match 30 (price of the cheapest option, spec'd), plus a
server-only `found_oak` (hidden, never offered, refused from clients by Ladder.optionOk and not listed by
Ladder.options). Rates are per m2. Materials all reuse existing MaterialVariants (carpet_oatmeal, carpet_berber,
vinyl_sheet, plank_grey, laminate_wood, plank_oak, tile_ceramic, tile_mosaic); no uploads. Old ids tile, plank,
carpet kept (plank is the oak). The budget carpet stays 30 so the existing "cheapest reveal covers the refund"
spec for the bath surprise still holds.
SurfaceOption gained flags `wood`, `match`, `hidden`.

`match`: Look.surface leaves the patch's own start colour and material (so each target of a RenovateMany keeps its
own start finish); condition still becomes good. Shown in the picker as a neutral swatch.

## Hidden hardwood
- Server only. In `HouseState.planRenovate`, a floor replace with a wood option over a floor whose base id has the
  drawn `hardwood` surprise stores `found_oak` instead of the chosen option. Both Renovate and RenovateMany go
  through planRenovate, so both behave the same; undo and redo restore the stored value.
- `found_oak` looks like plank_oak and is charged the oak price; `Budget.revealed` for surprise id `hardwood`
  ignores the drawn cost and refunds two thirds of that oak price of the found pieces (net cost one third, area
  based, floored). Reveal appears only when a piece is `found_oak` (wood picks), so carpet, vinyl, tile, stone,
  match never reveal, and a later non-wood pick on the piece hides it again. The existing notice fires through the
  same revealed list. Same draw for every player (round surprises are shared).
- The client never learns the hidden surprise before the reveal (the stored id only reaches clients on the
  surface after the pick).
- Results: `Snapshot.missed` (new optional list of surprise ids) is filled only when the house is locked, for
  hardwood never revealed. ResultsScreen shows a "Missed: hardwood" row (same panel row style) to the owner only,
  below the result rows. Bots were left alone: BotPlanner picks from `Ladder.options`, which now includes wood
  options, so they can reveal too.

## Specs
tests/shared/FloorChoices.spec.luau (new, 11): every option prices, match price and look, bad and hidden ids
refused through Renovate and RenovateMany, reveal only on wood picks, no hidden hardwood builds as chosen, cost
about a third of oak, same in every house, undo, RenovateMany with match and wood, missed list. Updated
Ladder.spec (option list) and ZoneSurprises.spec (hardwood needs a wood pick).

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.

## Files
src/shared/reno/Palette.luau, Ladder.luau, Look.luau, Budget.luau; src/shared/house/HouseState.luau;
src/shared/Types.luau; src/client/ui/react/ResultsScreen.luau; tests/shared/FloorChoices.spec.luau,
Ladder.spec.luau, ZoneSurprises.spec.luau.

## Concerns
- ResultsScreen row and the swatch colours are untested in Studio.
- The preview price in the picker for a wood pick is the chosen option's price; the refund appears after confirm
  (by design, the client must not know).
- A bad surprise (not hardwood) still reveals on any replace, including match.
- The kitchen "Hardwood under the vinyl" label is unchanged.
- `missed` only lists the surprise id; the row text is "Missed: hardwood" because the id is the word.
