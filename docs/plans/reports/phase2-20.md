# Phase 2 task 20: Long-press and hover info

## Built
- `src/shared/ui/InfoRows.luau` (pure, spec `tests/shared/InfoRows.spec.luau`, 8 tests): `build(targetId, snapshot, zone)`
  returns `{ good, rows }`. One row per piece whose effective condition is not good (painted-over damage stays
  listed): part, piece kind (frame, door, handle, top, wall, floor), condition, one word (Worn, Damaged, Broken),
  `paintedOver`, `required` (an undone required fix on that part). Empty rows means a single Good row. Also the
  `Info` type (`target` id, or `lock` tier plus the condition that locks it), `word`, `pieceIcon`.
- `src/client/ui/react/InfoCard.luau`: the card, one fixed spot bottom centre above the belt (and above the option
  picker while a tier with options is previewed). Row: piece glyph, condition glyph, word, roller glyph when
  painted over, clipboard glyph when a required fix. Lock info: tier glyph, locking condition glyph, word.
  Not interactive. Capped at 5 rows.
- `Icons.luau`: new `frame`, `handle`, `wall` glyphs (also in the icon story).
- `UiStore.info` is now `InfoRows.Info?` (was an unused `string?`).
- `SelectionController`: handles `hold` (selects the target, except while the house is locked; reports it through
  the new `onHold` context callback) and exposes `idAt(x, y)` for the hover poll (no selection change).
- `Main.client.luau`: mounts the card; a touch hold shows the card until finger up (any touch end, cancel or window
  focus loss hides it); a mouse hold just selects (hover already shows the card); `hold` now restores a live preview
  first, like a tap. Hover poll on Heartbeat: only while `InputActions.preferred()` is KeyboardAndMouse, one ray
  per 0.1 s at most, mouse position is `GetMouseLocation - GetGuiInset` so `ScreenPointToRay` matches
  `InputObject.Position`; the card hides 0.3 s after the last hit. Hover never overwrites a lock card.
- `ToolBelt.luau`: locked buttons (tiers and Remove) show the lock card on a 0.4 s touch hold (hides on finger up,
  and the release does not shake) and on mouse hover (hides 0.3 s after leaving). Target change or unmount hides it.

## Tests
`bash scripts/check.sh --fix` passes (stylua, selene, luau-lsp, rojo build, unit tests, triangle counts).

## Studio check steps for task 22
1. 667x375 and 1920x1080, mouse: hover item `s3`: rows Worn frame, Broken door with clipboard. Screenshot. Move
   away: card gone after about 0.3 s. Hover `wall_K_W`: one Damaged wall row with clipboard. Screenshot both.
2. Hover s4 and `wall_D_S`: single Good row. Hover `floor_dining`: Damaged floor, clipboard.
3. Paint over `wall_K_W` and confirm: row stays Damaged with the roller mark. Refinish it: Good.
4. Select s3 so the belt shows: hover the locked repaint button: tier glyph plus Broken glyph card; leave: hides.
   Confirm the card sits clear of the belt and, while previewing a tier with an option picker, above the picker.
5. Touch emulator: hold on an item 0.4 s: the item selects, card shows at the fixed spot (not at the finger),
   finger up hides it. Hold a locked belt button: lock card, no shake on release; tap it: shake as before.
6. Switch PreferredInput to Touch live: hover polling stops (no rays) and a left-over hover card is cleared.
7. Locked house (30 s timer): hold shows the card but does not select.

## Concerns
- Unverified in Studio (no MCP in this session): card position, `MouseEnter` firing on the belt, and whether a
  hold held by the mouse-emulating Studio touch emulator reads as Touch.
- The hover ray ignores React panels (belt, report), so hovering over a panel shows the info of the world behind it.
- Hold on a previewing target restores the preview (same as a tap); holding the already selected target also does.
- The card height can reach 5 rows plus padding; on 375 px it sits near mid-screen only when the picker is up.
- Painted-over mark uses the roller glyph, the piece-kind glyphs are placeholder drawings.

## Round 1
- Hover is suppressed over any drawn GUI: new `src/client/ui/GuiHit.luau` (the old `Hud.isOver` logic, now shared; `Hud.isOver` calls it for its own gui, the hover poll calls it for all of PlayerGui). Coordinates are inset-adjusted for both (`GetMouseLocation - GetGuiInset`).
- ToolBelt: the long-press swallow flag only applies to locked buttons and is cleared 0.15 s after any touch release, so a drag off the button cannot swallow the next tap. The 0.4 s timer is cancelled when the finger moves more than 10 px.
- Heights shared in `src/client/ui/react/Metrics.luau` (belt size, label, pad, picker cost row and padding); ToolBelt, OptionPicker and InfoCard use it. `useViewport` is now one hook in `react/useViewport.luau` used by TopBar, ToolBelt and InfoCard.
- Nits: `infoSource` is a literal union, the card uses `InfoRows.word("good")`, comment on hold restoring a preview, new InfoRows spec case for a fully fixed item.
