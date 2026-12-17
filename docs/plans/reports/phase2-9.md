# Phase 2 task 9: Palette and ladder rules

Status: done.

Files: src/shared/reno/Palette.luau, src/shared/reno/Ladder.luau (new); src/shared/furniture/Recipe.luau
(Plaster, CeramicTiles, Carpet allowed; hasFronts; applyFront); tests/shared/Ladder.spec.luau (new).
tests/shared/Recipe.spec.luau not touched (applyFront and material tests live in Ladder.spec).

All pieces named in the brief exist in Pieces.luau and Catalog.luau.

Decisions where the brief was loose:
- Palette categories are `{ list, byId }`; surfaceReplace is split into `wall` and `floor`.
  clear_coat has no color. Item finishes set wood and paint slots to the same value.
- Ladder.check target: item = `{ itemId, damage, reno }`, surface = `{ kind = "wall"|"floor", cond, reno }`.
  Order: bad target or tier (bad_args), tier not offered (locked), option (bad_args), then locks.
- The locking condition is the piece's current effective condition (broken for repaint and refinish).
  For a clean lock (no worn piece) it is the worst effective condition among covered pieces, "good" if none.
- Item `replace` and `remove` pass check with option nil (they go through their own remotes).
- Ladder.effective returns the start flaw only while the piece is not good (painted-over keeps it).
- applyFront returns a frozen copy sharing the item's swatches; nil for unknown front or no fronts.

Checks: bash scripts/check.sh --fix, ALL CHECKS PASSED.
