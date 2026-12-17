# Task 35: Belt names and sticky tools

## What changed
- `LadderModel`: `band` dropped from `Button`; new `toolName`, `fits(id, snapshot, tier)` and `fitting(snapshot, tier)` (pure, tested). `fits` uses `Ladder.check` ok; remove, item replace and unchanged keep never fit. Spec updated (band asserts removed, tests for names and fits).
- `UiStore.armed: Tier?`.
- `ToolBelt`: no band chip, no ramp. Every button is `panel` with a `secondaryIcon` glyph; armed tier is `accent`/`accentInk`; Remove glyph in `over`. Name tag (tagBg, tagInk, Montserrat Bold) above any pressed button for 1 s, a new press replaces it; it still finishes when Move or Remove close the belt. A tier press arms it and starts the preview; re-tapping the armed tier disarms; Replace on items disarms.
- `Main.client`: `armedTap` handles still taps (only `tap` events) while armed; mode mirror clears `armed` outside selected and previewing; catalog pick, undo, redo and locked snapshot clear it.
- `RenovateController.cancel` (X and Esc) clears `armed`.
- New `src/client/selection/ArmedOutline.luau` (not in the brief's file list): accent `Highlight` (Theme.world.outline, fill 0.88) on every fitting item, wall and floor of the zone, excluding the selected target, cap 24, refreshed on armed, mode, target, snapshot and furniture ChildAdded. Started from Main.
- `SelectionController` needed no change: the armed tap is resolved in Main via `SelectionController.idAt`.

## Decisions to check
- A floor the armed tier fits is a normal target (previews). A floor it does not fit, and ground with no hit, are "empty floor": nothing happens. So with a tier armed, deselecting by tapping the floor needs X or re-tapping the tier first.
- Tapping the target already previewed does nothing.
- A hold while armed restores the preview and selects the target but keeps the tier armed.
- "Catalog" name: the catalog button lives in `Hud.luau`, not on the React belt, so it has no tag (the name is in `LadderModel.toolName`). Not changed because Hud is outside the file list.
- Budget.band and its spec stay (used elsewhere in Budget).

## Plan text: HUD modes table, rows changed or added
```
| selected, tier armed | tap empty floor or ground | selected (selection and armed tier kept) |
| selected, tier armed | tap a target the tier fits | previewing (that target selected, same tier, first option) |
| selected, tier armed | tap a target the tier does not fit | selected (that target, tier disarmed) |
| selected, tier armed | tap the armed tier again, tap another tier | selected, tier disarmed / previewing the other tier |
| previewing | confirm ok | selected (same target, tier stays armed) |
| previewing | cancel (X), Esc | selected (preview restored, tier disarmed) |
| previewing | undo, redo | selected (preview restored, tier disarmed) |
| previewing | tap empty floor, ground, or a target the armed tier does not fit | previewing (nothing happens) |
| previewing | tap another target the armed tier fits | previewing (old preview restored, new target selected, same tier; option kept if it applies to the new kind, else the first) |
| previewing | catalog pick | placing (preview restored, selection cleared, tier disarmed) |
| any | snapshot with locked = true | locked (... tier disarmed) |
```
Already applied to `docs/plans/phase2.md`.

## Tests
`SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass (stylua, selene, rojo, luau-lsp, unit tests).

## Studio checks (not run, no Studio here)
1. Arm Clean on s1, tap s2, then the floor: preview follows to s2, floor does nothing; X disarms and the outline goes.
2. Accent outline on every target Clean fits while armed; refreshes after a confirm (a cleaned item loses it).
3. Confirm ok: back to selected, Clean still accent; tap s3 previews at once; tap a target it does not fit selects it and disarms.
4. Name tag over Move, Rotate, Clean, Remove on press for about 1 s; a second press moves it; at 667x375 and 1920x1080, tag not clipped; scrolled belt puts it over the right button.
5. Touch: drag pans the camera and does nothing to the preview; undo, redo, catalog pick disarm.
6. Light and dark theme: belt buttons, armed state and tag colours.
