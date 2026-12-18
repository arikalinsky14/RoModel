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
