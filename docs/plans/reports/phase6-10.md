# Phase 6 task 10: bots

Status: done. All checks pass (`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`).

## Changes
- `src/shared/round/BotPlanner.luau`
  - Ceiling items are no longer skipped in `chooseCatalogItem`. `buy` routes a ceiling mount to a new `placeCeiling`: a jittered point near the room middle, `PlaceMath.ceilingTarget` with `Grid.ceilingClearance`, then a normal `place` the scratch house validates.
  - New intent `addCeilingLight` (30% of plans, 50% in living): hangs a catalog ceiling light in a random scope room.
  - Ceiling surface candidates: a repaint (50% of the time offered, wall paint) and, for start popcorn (Pebble material), a "refinish smooth" scrape weighted 2.2x in living rounds, 0.7x elsewhere.
  - Budgets unchanged (same cap and target logic).
- `src/shared/round/BotVoter.luau`: `updatedCeilings` and `litRooms` (non-start lamp or ceiling light per room), added to `content` as up to +0.06 each (full at 2 updated ceilings or 2 lit rooms), before the existing clamp.
- Specs: `tests/shared/BotPlanner.spec.luau` (scrape and ceiling item counts per scope, plans accepted; free-standing check allows ceiling mounts), `tests/shared/BotVoter.spec.luau` (term spec).

## Results over 50 seeds per scope (new ceiling items only, start ones excluded)
- Scrapes: kitchen 13, living 60, bath 23. Ceiling items bought: kitchen 25, living 31, bath 53.
- The existing 50 seeds per scope accepted-plan test still passes.

## Planning time (Lune, per bot, 50 seeds, reference budget)
| scope | before median / max | after median / max |
|---|---|---|
| kitchen | 29.6 / 124.6 ms | 28.9 / 164.0 ms |
| living | 53.0 / 95.1 ms | 47.6 / 103.5 ms |
| bath | 27.1 / 67.8 ms | 28.5 / 100.5 ms |
Medians flat; worst case up a little (ceiling placement retries).

## Notes
- First voter plus was 0.1 each; it saturated every living bot at 5 stars and broke the existing "ratings vary" spec in BotContent, so it is 0.06 each (tune at Gate B).
- Lit rooms ignore start fixtures so the untouched house stays at content 0.
- No files outside the brief touched. No conflicts seen with the other implementer's files.

## Round 2
Status: done. Only ShowcaseTour.luau (other implementer, in progress) fails luau-lsp analyze; all unit tests and selene pass.

- One ceiling item per room. `chooseCatalogItem` now skips `mount == "ceiling"` (so `chooseForRoom` and `buy` never pick one). `addCeilingLight` is the only source: an empty room gets a new light via `placeCeiling`; a room with a start fixture gets it replaced (same kind and size via `chooseReplacement`); a room already holding a bought light, or two fixtures, is left alone.
- Bath rooms (category bath, so hall too) weight `flush_*` and `can_*` lights 4x in `addCeilingLight`.
- Ceiling candidates: repaint is the lightest paint of the bot's family 75% of the time, the wall colour 25%; refinish options exclude popcorn and the current finish.
- Cap check: `buy` and `placeCeiling` return early when spent + `Budget.itemPrice` would pass `ctx.cap`, so no retries are wasted.
- BotVoter: new `ceilingTerm` and `litTerm` (content uses them); header comment now documents the two pluses. Spec asserts exact terms 0, 0.03, 0.06, 0.06 for 0 to 3 updated ceilings (living) and 0, 0.03, 0.06 for 0 to 2 lit rooms (kitchen scope, since living's entry is too narrow for a second ceiling light).
- BotPlanner spec: over 50 seeds per scope no scope room ends with 2+ ceiling items; seeds that buy a ceiling light: kitchen 19, living 6, bath 10 of 50 (bath well under half).
- Living ceiling light purchases fell from 24 to 6 per 50 seeds since replacing start fixtures is no longer counted as a purchase; the BotContent replacement spec still holds.
