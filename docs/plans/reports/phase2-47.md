# Task 47: Interior walls always cut away

Decision F12 applied. `CutawayMath.cutSet(walls, eyeX, eyeZ)` now always cuts interior walls
(any finite wall, any eye, including a non-finite eye). Exterior walls keep the outward-normal
facing rule. The focus parameters are gone; `Cutaway.luau` no longer reads the camera focus.
Wall flaw marks and selection still follow `isCut`, unchanged.

Files: `src/shared/camera/CutawayMath.luau`, `src/client/camera/Cutaway.luau`,
`tests/shared/CutawayMath.spec.luau` (focus tests replaced by always-cut tests).

Checks: `SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh` passes.
Not checked in Studio.
