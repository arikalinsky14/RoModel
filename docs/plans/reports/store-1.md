# Store task 1: StoreModel (pure)

Status: done.

Files: src/shared/ui/StoreModel.luau, tests/shared/StoreModel.spec.luau, this report.

Implements the shared contract as written. Clamp: grid shrinks tile to floor((maxH - 2*pad - gap) / 2), cards shrink
cardH to floor(maxH - (2*pad + header + gap)), both floored at 44; cardW = floor(baseW * cardH / baseH);
selectedW = floor(cardW * 1.3). dockRect uses maxH = 0.45 * input.h and caps width 820 (grid) / 900 (cards).
tapCard on the picker returns the state unchanged with "select". openCards falls back to the picker when the
default tab is nil or not in tabs. back keeps tab, chooseTab and back clear the selection.

Tests: 13 cases in the new spec; `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes.

Note: with the 44 floor the height can exceed 45% on very short screens (by design).
Commit trailer uses the Sonnet attribution from the session reminder rather than the Opus line in the brief.
