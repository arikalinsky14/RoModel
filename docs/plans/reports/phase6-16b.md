# Phase 6 task 16b: Clean preview hides the marks it removes

Bug: pressing Clean on mildew left the mark visible until Confirm.

Findings (no Studio here, so the exact case is inferred from data):
- "Mildew" is the bath fix `wall_w_baths_bed3_a@bath` (damaged, water). Clean is locked on
  damaged parts by Ladder, so its mark correctly stays.
- The mildew-looking mark that Clean does remove is the bath ceiling water stain (worn, "stain"):
  a Flaw part carrying a Decal. The preview hid the Flaw part with LocalTransparencyModifier but
  not the Decal on it, which has its own modifier.
- Walls, floors and multi-select (RenovateMany, one loop over targetIds) already hid Flaw parts
  and restored them in unhideFlaws. Item damage marks are covered because the preview rebuilds
  the item model from the cleaned Reno and hides the real one.

Changes:
- src/client/renovate/RenovateController.luau: hiding a Flaw also hides its Decal/Texture
  descendants and restores their previous values with the Flaw (cancel, compare, selection change,
  confirm).
- src/shared/reno/PreviewMarks.luau (new, pure) plus tests/shared/PreviewMarks.spec.luau:
  `removes(start, flaw, reno, tier, option)` says whether a tier takes a surface's mark off.
  Specs cover worn, damaged, no flaw, already cleaned. Not yet called by the controller.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh` passes.
Not verified in Studio. If the mark Ari saw was the tub wall, Clean is locked there by design;
tell me and the tier rules or the preview for locked tiers needs a decision.
