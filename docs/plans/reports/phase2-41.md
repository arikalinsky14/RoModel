# Task 41 report: disarm after confirm, catalog disarms, PC cancel keys

## Changes
- `src/client/ui/react/ToolBelt.luau`: `onTier` checks "tapping the armed tier" first, before the
  locked branches, so a confirmed Clean (target now good, Clean locked) still disarms on tap. The
  armed highlight no longer requires `not b.locked`, so the button shows accent while armed.
  The lock shake and card only run when the tier is not armed.
- `src/client/Main.client.luau`: opening the drawer sets `armed = CLEAR`. New `cancelAction` (placing
  cancels, previewing cancels, else an armed tool in selected mode is put down). A "disarm" key
  binding (Escape, Backspace) covers selected mode only. A right press and release that never
  moves past `Gestures.defaults.tapMaxDistance` (10 px) calls `cancelAction`. The camera orbits on
  right drag (`DollhouseCamera` rightDown + MouseMovement), so a drag never cancels; presses over
  the HUD are ignored.
- `src/client/renovate/RenovateController.luau`: `preview_cancel` binds Escape and Backspace;
  new `cancelPreview()` for the right click.
- `src/client/placement/PlacementController.luau`: `place_cancel` binds Escape and Backspace.
- `src/client/ui/Hud.luau`: the X key cap reads "Bksp".
- `docs/plans/phase2.md`: modes table rows list Backspace and still right click.

## Checks
`SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.

## Studio checks (not run)
1. Clean a dirty item and confirm: Clean stays accent; tap it: disarms, no shake or lock card.
2. Arm a tier, open the catalog drawer: tier disarmed.
3. PC: Backspace cancels a preview, a placement, and puts down an armed tool in selected mode.
4. PC: still right click does the same; right drag still orbits and does not cancel.
5. Right click on a HUD button does nothing extra. Touch unchanged.
6. X key cap shows Bksp on PC.

## Concerns
Backspace and right click bindings are plain `InputBegan`/`InputEnded`; the right click is not
cancelled by a camera pan with keys. A right press that starts on a GUI (processed) is ignored.
