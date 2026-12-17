# Task 37: Reface chips show the real colour

Changed
- `src/shared/reno/Look.luau`: new `Look.frontColors(itemId, swatch, reno, frontId)` returns `{ door, handle }` hex (clean, no flaw shading) via Look.item on the fronted recipe; only reno.paint and reno.finish are applied. Nil for unknown item, front or an item without fronts.
- `tests/shared/Look.spec.luau`: test for cab_base60_oak swatch 1 (raised_oak door and shaker_bar door #C98E4B, handle is the swatch metal for every front, paint recolours the door, unknown ids give nil).
- `src/client/ui/react/OptionPicker.luau`: finds the target placement in props.snapshot (item kind) and passes door and handle colours to FrontThumb. Panel and frame line is the door colour darkened 25 percent, or lightened 30 percent on dark doors. Falls back to theme colours without a placement.
- `src/client/ui/Hud.luau`: catalog button shows a "Catalog" tag (LadderModel.toolName, tagBg/tagInk, fontBold, 1 s) on press.

Folded item (b): `RenovateController.setSnapshot` already ends the preview and deselects when the target is gone (`finish("idle")` calls selection.clear and setMode idle), and Main runs it before SelectionController.setSnapshot. No change made; verify in Studio.

Checks: full check.sh passed (stylua, selene, luau-lsp, rojo, Lune).

Studio checks
- s3 (cab_base60_oak, Honey oak): Reface chips show honey oak doors with brass knob (raised) and brass pull (shaker); Dark oak swatch shows dark doors with a visible lighter panel line.
- Repaint then reface: chips take the new paint colour.
- Press the catalog button: "Catalog" tag for about 1 s, drawer still toggles; both themes, touch and mouse.
- Remove the previewed target via undo while previewing: preview ends and selection clears.
- New doors are clean, so they look brighter than grimy neighbours until those are cleaned (note for Ari).
