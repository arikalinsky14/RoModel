# Phase 6 task 7: Ceiling UI

## What changed
- SelectionController: ceiling slabs are picked once CeilingGuard shows them (eye mode, tour); hidden
  ones stay out of rays. Outlines of a hidden ceiling are disabled (refreshVisibility), so a ceiling
  selected in eye mode keeps its selection after zooming out but draws nothing in the dollhouse.
  Multi-select of ceilings works through the existing toggle (same kind, in scope).
- Ladder, OptionPicker, ToolBelt already carried ceiling tiers and texture swatches (task 1); no change needed.
- RenovateController preview: sets MaterialVariant from the look (popcorn and knockdown are variants).
  The stain is a Flaw part tagged Ceiling: the preview hides it with the PreviewHidden attribute,
  CeilingGuard keeps it hidden while that attribute stands, and unhiding goes through
  CeilingGuard.refresh so a stain never shows in the dollhouse after a preview.
- CeilingGuard: PreviewHidden respected; new refresh(part).
- Catalog drawer: CatalogDock does not exist on this branch (the drawer is still in Hud.luau), so the
  Ceiling row is there: in the light tab a divider card with the ceiling icon heads the ceiling
  fixtures, which sort after the lamps (LayoutOrder 1000 plus index). Cards are the existing ones.
- PlacementController: mount ceiling uses PlaceMath.ceilingTarget with Grid.ceilingClearance; rotate is
  a plain quarter step; new setEye(on). In eye mode the pointer ray meets the ceiling plane
  (Camera:ScreenPointToRay, own upward plane intersection since CameraMath.rayToFloor only takes
  downward rays); in the dollhouse the floor point under the pointer is used and the ghost hangs at
  ceiling height (Grid.elevation gives mountHeight). begin() starts under screen centre.
- Main: eye listener now also calls LightController.setEye, PlacementController.setEye and
  SelectionController.refreshVisibility.
- Mode table in phase6.md unchanged (already matches).

## Files
src/client/Main.client.luau, camera/CeilingGuard.luau, placement/PlacementController.luau,
renovate/RenovateController.luau, selection/SelectionController.luau, ui/Hud.luau.

## Checks
stylua, selene, luau-lsp, rojo build, engine analyze pass. Unit tests fail only in the other
implementer's uncommitted Bot* work (BotContent, BotPlanner, BotVoter); none touch my files.
No new Lune spec: all changes are client code using Roblox globals. Not run in Studio.

## Unsure
- Eye-mode ghost drag uses the ceiling plane at item mid height; needs a Studio look.
- ArmedOutline was not changed; check it outlines ceilings only when visible.
