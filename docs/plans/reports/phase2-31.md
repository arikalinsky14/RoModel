# Task 31: Theme tokens, light and dark

Status: done. Check: `SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix` passes (stylua, selene, rojo, luau-lsp, unit tests incl. new ThemeTokens spec).

## Changed
- New `src/shared/ui/ThemeTokens.luau`: pure hex and number data, `light` and `dark`, identical keys (Lune-tested in `tests/shared/ThemeTokens.spec.luau`: same keys and types, accent identical, hex and 0..1 ranges).
- `src/client/ui/Theme.luau` rewritten: `Theme.mode()`, `set(mode)`, `tokens()`, `changed(fn)` (returns disconnect), `world = { blueprint, brick, outline }`, `fontBold` (Montserrat Bold), `fontMedium` (Builder Sans Medium), kept `cornerRadius`, `iconStroke`, `minTouch`. Default dark. `tokens()` adds a computed `muted` Color3 (ink lerped to panel by `mutedTransparency`).
- New `src/client/ui/react/useTheme.luau`.
- Colour and font swaps (no layout changes): Hud, Icons, TopBar, ToolBelt, RoomChips, InspectorReport, OptionPicker, InfoCard, and the three controllers (Placement, Selection, Renovate read `Theme.world.*`).
- Hud (plain Instances) registers paint closures via `bind` and reruns them on `Theme.changed`; button icons and key cap glyphs are rebuilt on change; pulse ring strokes are recoloured. Listener is disconnected in `destroy`. `ButtonOpts.bg` became `accent: boolean` (confirm button).

## Mapping decisions
- plaster -> panel (+ panelTransparency), plasterDark -> track (+ trackTransparency), charcoal -> ink, orange -> accent, sage -> under, amber -> points, brick -> over (UI) or `world.brick` (3D), blueprint -> secondaryIcon (UI) or `world.blueprint` (3D ghost).
- Muted: used the computed `muted` colour (ink lerped toward panel) rather than TextTransparency, since many sites take only a Color3 (icons, frames). Borders that were muted/charcoal now use `stroke` with `strokeTransparency`.
- Condition colours (InfoCard): good under, worn points, damaged accent, broken over. Budget bar: Under under, Near points, Over over.
- Belt ladder ramp now blends panel toward secondaryIcon (text flips at the midpoint) so contrast holds in both modes; in light mode it is slightly less white than before.
- Active room chip and open clipboard button use secondaryIcon fill with panel text.
- Fonts: Bold for timer, money, budget figures, points and the star count; Medium for rows, prices, key caps, state word, small labels.
- Panels now use `panelTransparency` (0.14 dark, 0 light) instead of the old per-panel 0.05 to 0.15 values.

## Not done / notes
- No Studio debug hook added; `Theme.set` is only callable from code until Task 32.
- Remaining `Color3.from*` in `src/client/ui`: item swatch and paint data colours (Hud disc, OptionPicker hex) and the thumbnail viewport lighting. These are content, not UI chrome. RevealEffect mold colours untouched (they never read Theme).
- Not checked in Studio (no access here); visual contrast in light mode of the cabinet front thumb and ramp is worth a look.
