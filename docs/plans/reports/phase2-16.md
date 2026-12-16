# Task 16: Tool belt and option picker

Status: done (no Studio MCP, so the Studio screenshots are collected for task 22).

## Changed
- `src/shared/ui/LadderModel.luau` (new, pure): `build(targetId, snapshot, zone)` returns
  `{ buttons, move, rotate }`; `optionCost(targetId, snapshot, zone, tier, option)` gives the per-option delta.
- `tests/shared/LadderModel.spec.luau` (new): order per kind, locks and glyphs vs `Ladder.check`,
  task 10 costs, keep absent or negative, fixes and works for s2, s3, s5, wall_K_W, fallback rule.
- `src/client/ui/react/ToolBelt.luau`, `OptionPicker.luau` (new): render the model; tier tap writes
  `UiStore.preview {tier, option, delta}` and mode `previewing`; locked tap shakes and pulses `works` buttons 1 s.
- `src/client/ui/Hud.luau`: selected mode no longer has its own belt; new `previewing` mode shows compare
  (revert icon, hold), cancel, confirm; new `onCompare(down)` signal. `onMove/onRotate/onRemove` unchanged.

## Files outside the brief list (flagged)
- `src/client/ui/Shake.luau` (new): the exported shake (`Shake.play(gui)`), reusable by later tasks.
- `src/client/Main.client.luau`: mounts ToolBelt next to TopBar (otherwise Move/Rotate/Remove vanish),
  sets `UiStore.target` from `SelectionController.selected()` on `selected`, clears target/preview when
  leaving selected/previewing, and moves the Hud into `previewing` when the store does.

## Decisions where the brief was loose
- `target` is an id string ("s3", "wall_K_W", "floor_dining"); `fixes` are part indices.
- `works`: unlocked, not keep/remove/item replace, and its `fixes` cover the needed parts. Needed parts
  are the target's undone required fixes (so s3 needs only the door; reface works, clean does not),
  else every piece that is not good (s2: reface; s1: clean, repaint, refinish).
- Costs are deltas against the current state; `keep` is the negative refund, absent when `Reno` is empty.
  Remove: demolition minus current reno cost (start items), or minus price and reno cost (bought).
  Item replace has `cost = nil` (depends on the later choice) and no band.
- `fixes` is empty for locked tiers, remove and item replace.
- Brief says s3 shows "clean locked", but by decision 9 s3's worn frame makes clean available; the
  belt follows `Ladder.check` (clean unlocked, repaint and refinish locked with the broken glyph).
- Front thumbnails are small drawn frames (raised or shaker door, knob or bar), not rendered models.

## Not done here (later tasks)
- Preview rendering, Renovate call, confirm/cancel/compare handling (task 18). In previewing, Hud
  confirm/cancel fire their existing signals, which PlacementController may still react to; task 18 must gate them.
- Item Replace opens no ghost yet (`onReplace` prop is optional and unwired).
- Rotate on the belt keeps tap and hold repeat; Hud keyboard hints (R) on the old selected belt are gone.

## Tests
`bash scripts/check.sh --fix`: ALL CHECKS PASSED (LadderModel.spec 11 tests). React rendering is untested under Lune.
