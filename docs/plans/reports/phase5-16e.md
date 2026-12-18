# Phase 5 task 16e report: paint needs two tries, multi-select, engine fail

## 1. First paint or floor action did nothing (root causes)

Read-only analysis (no Studio here), three real defects found; the first two match Ari's words exactly.

1. **A floor tap with anything selected deselected instead of selecting.**
   `SelectionController.handleGesture` (old lines ~228-233, "decision 22: a floor tap with something
   selected deselects"). With a wall or item selected, the first tap on a floor only cleared the
   selection and the second one selected it: "floors, I have to do it twice". Floor pieces are real
   selectable surfaces, so now a floor tap selects the floor (or adds it when a floor is selected).
   Deselect is a tap on nothing, X, Esc, Backspace or right click. Decision 22 amended in the mode table.
2. **The belt tap on the armed tier disarmed it after a confirm.**
   `ToolBelt.luau` onTier, `if ui.armed == b.tier then ... armed = CLEAR; return`. A confirm leaves the
   tier armed (sticky, decision F8) with no preview up, so the next tap on Repaint to paint again only
   put the tier down (nothing visible), and the second tap previewed: "works on the 2nd try". Now the
   toggle applies only while previewing or when the armed tier is locked
   (`LadderModel.armedTierTap`, spec'd). Also in `Main.client.luau` armedTap: with a tier armed in
   selected mode, a floor tap the tier does not fit was swallowed silently; it now disarms and selects.
3. **Stale restore after Confirm** (`RenovateController` restore, painted the snapshot's look). The
   Renovate reply and the PlacementsChanged push are not ordered. If the reply landed first, `restore`
   repainted the old look from the stale snapshot over the surface's own Color and nothing repainted it
   later (server replication had already come). Now a successful confirm restores to the confirmed
   look (`finish("selected", true)`, `paintSurfaces("settled")`), which equals what the server applied.
   Ladder.apply is idempotent, so it is also right when the snapshot is already new.

I could not reproduce in Studio; 3 is a robustness fix for a race I inferred, 1 and 2 are deterministic.

## 2. Multi-select surfaces

- Server: `HouseState.renovateMany(targets, tier, option)` (all or nothing, one undo step; each target
  goes through the same `planRenovate` as `renovate`, which was refactored to share it; no-op targets
  are skipped; duplicates, non-strings, 0 or more than 32 targets are bad_args), `ArgCheck.renovateMany`
  (plain array of 1 to 32 distinct valid ids; rejects dictionaries, holes, NaN, inf, non-strings,
  duplicates), remote `RenovateMany` (Remotes.luau, HouseService.luau, same limiter bucket as Renovate,
  one token per call). Items are also accepted by the server with the same rules; the client only
  sends surfaces.
- Client: `SelectionController.toggle` / `selectedAll`, outlines for all (cap 24 highlights total),
  `UiStore.targets` (set only when more than one), Main armedTap and the normal tap both add or remove
  surfaces of the selected kind, `LadderModel.buildMany` / `optionCostMany` / `commonKind` / `fitsAll`
  (tiers every target offers, locked when any is locked, cost summed with the floor free rule counted
  together), ToolBelt and OptionPicker use them, `RenovateController` previews and confirms all
  (RenovateMany when more than one, Renovate otherwise). A wall's own actions (remove, cut door, move)
  hide when more than one is selected. Mouse plain click adds, same as touch.
- Mode table in `docs/plans/phase5.md` decision 16 updated.
- Specs: `tests/shared/RenovateMany.spec.luau` (9: one undo step and redo, all or nothing, batch of one
  equals Renovate, no-op records nothing, scope refusal, bad shapes, 32 cap, locked house, ArgCheck),
  new LadderModel specs (commonKind, sum cost, buildMany, armedTierTap).

## 3. Engine test (part count 553 vs 557)

`HouseBuilder.update` did not re-split exterior walls. State now keeps `extSig` (the room edge cuts
from `roomCuts`) and `extInst` per exterior wall; `update` rebuilds a wall whose cuts changed and lists
`wall_<id>` in the returned touched set so HouseService repaints it. `build` fills the same state.
Exterior wall models carry no `Rooms` attribute (only interior runs do), so there was nothing to
refresh there. Not run on Roblox (needs Open Cloud); the controller re-runs `engine_test.py`.

## Checks

`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.

## Files

src/shared/house/HouseState.luau, ArgCheck.luau; src/shared/Remotes.luau; src/server/house/HouseService.luau;
src/server/plots/HouseBuilder.luau; src/shared/ui/LadderModel.luau; src/client/ui/UiStore.luau;
src/client/selection/SelectionController.luau; src/client/Main.client.luau;
src/client/ui/react/ToolBelt.luau, OptionPicker.luau; src/client/renovate/RenovateController.luau;
docs/plans/phase5.md; tests/shared/RenovateMany.spec.luau, LadderModel.spec.luau.

## Concerns

- Multi-select UI is untested in Studio. Review the preview over many walls (marks per surface, cap of
  24 outlines means big selections of walls with many slabs are only partly outlined).
- A tap on the lone previewed surface in a sticky preview stays a no-op; outside a preview a tap on the
  lone selected surface now deselects it (as asked).
- The InfoCard shows the primary target's text while previewing many.
