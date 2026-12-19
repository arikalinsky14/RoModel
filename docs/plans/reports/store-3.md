# Store task 3: layout C with the category picker

Status: done (client code is untested in Studio; checks pass).

## What changed
- `src/client/ui/catalog/CardsView.luau` (replaces the stub): header row (44 px back chevron button using `Icons.arrowLeft`, accent category pill from `StoreModel.CATEGORY_NAME`, right-aligned colour dots of the selected card, top-swatch dots as a second group after a 12 px gap, all hit areas 44 px with smaller discs for tops) above one horizontal `ScrollingFrame` (bar 0) of cards. Each card has the picture above a footer strip (name left, price right; picker and Wall cards centre the name). The selected card is `selectedW` wide with an accent `UIStroke`.
- State comes from `StoreModel.openCards / back / chooseTab / tapCard`. `show(tab)` calls `openCards(deps.tabs, tab)` (picker when no tab). Picker cards (one per tab, `Icons[tab]` large, category name footer, no chevron and no dots) call `chooseTab`. Item taps use `tapCard`; "pick" calls `deps.pick` (or `deps.pickWall` for the Wall card), pick first, dock closes after.
- Wall card on the structure tab: wall-tool icon, name "Wall", no price, no dots.
- Dot taps set `deps.choice` and re-render the thumbnail (`deps.thumbs.render`), same as GridView. Header dots are rebuilt on each selection or screen change.
- Item cards build lazily per tab, hidden when not current. Scroll resets to the start when the screen or tab changes. All connections are disconnected and thumbnails released on destroy.
- `CatalogDock.buildView`: the "cards" variant now builds `CardsView.new`.

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.

## Concerns (Studio only)
- Never run in Studio: header width on a small phone (name pill plus 4 main dots plus top dots at 44 px each, about 340 px) may overlap the pill; nothing truncates it.
- Footer is one line (name 58 percent, price 42 percent), not the mockup's stacked two lines, because `StoreModel.footer` is 22 to 26 px. Long names truncate.
- The selected card widens without scrolling itself into view.
- Tap versus swipe (decision 12) and the live variant switch are unverified.
- On a card tap the opened "items" screen has nothing selected, so the dots are hidden until a card is tapped (decision 5).
