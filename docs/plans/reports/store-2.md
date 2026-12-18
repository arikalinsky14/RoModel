# Store task 2: dock shell, shared parts and layout B

Status: done (client code is untested in Studio; checks pass).

## What changed
- `src/client/ui/catalog/Parts.luau`: `binder()` (per-view theme repaints, cleared when a view dies), `newChoice/initChoice` (chosen swatch and top per item, kept by the dock), `thumbs()` (one ViewportFrame per item, `thumb/ensure/render/destroy`, same Assembler render code as before), `dots(opts)` (colour dot row with selection ring and callback, used for main and top swatches), `swatchColor/topColor`, `corner`, and the `ViewDeps` and `View` types.
- `src/client/ui/catalog/CatalogDock.luau`: `new({gui, bind, onPick, onWallPick, onOpened, onClosed})` returning `setOpen, isOpen, setFocusCategory, relayout(edges), destroy`. Owns open state, last tab, choices, thumbs, variant (`StoreModel.variant(InputActions.preferred())`, live switch via `onPreferredChanged` destroys and rebuilds the view on the same tab) and the frame (AnchorPoint (0,1) at `UDim2.new(0, rect.x, 1, -rect.bottom)`, panel colour plus a stroke). `pick` fires onPick then closes; `pickWall` likewise.
- `src/client/ui/catalog/GridView.luau`: layout B per the mockup: vertical icon rail (scrolls), two-row sideways tile grid (UIGridLayout, thin bar), detail pane (item name, price, colour dots, top dots, Buy). Tap rule via `StoreModel.tap`; first item selected on show; selected tile has an accent stroke; Wall tile on the structure tab (wall icon, "Wall", no price, no dots, Buy fires onWallPick). Tabs build lazily; thumbnails are reparented into tiles and released (Parent nil) before the view is destroyed.
- `src/client/ui/catalog/CardsView.luau`: stub that requires only Parts and errors if called; the dock does not use it. A comment in `CatalogDock.buildView` marks where task 3 wires it (both variants show GridView for now).
- `src/client/ui/Hud.luau`: drawer block replaced by a `CatalogDock.new` call and a `setDrawerOpen` wrapper; relayout calls `dock.relayout(edges)`; toggle uses `dock.isOpen()`; `setFocusCategory` forwards. Public API unchanged. Dead imports removed (Assembler, Budget, Catalog, CatalogTabs, Money). Header comment updated.
- `src/shared/ui/BeltLayout.luau`: `beltVisible(mode, drawerOpen: boolean?)`, hidden when true. Spec covers `beltVisible(mode, true) == false`. `ToolBelt.luau` passes `ui.drawerOpen`.

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass (stylua, selene, luau-lsp, rojo, Lune unit tests).

## Concerns
- Detail pane shows the item name (`item.name`, as in the mockup) instead of the per-swatch name the old drawer card showed. The swatch name is no longer displayed.
- Rail buttons are 40/36 px (StoreModel), dots in the detail pane have 24 px hit areas; both are below 44 px by design (decision 1: touch gets C).
- On a very short screen the 45% clamp can make the grid 94 px tall, where the detail pane content (name, price, two dot rows, Buy) may overflow. Studio pass should check a phone.
- The horizontal scroll bar (3 px) overlaps the bottom tile row slightly.
- Opening on the structure tab selects the Wall tile first (first item of the tab).
- The old drawer shrank to the area under the undo row (`SafeEdges.drawerTop`); the dock now ignores that. `SafeEdges.drawerTop` is no longer called from Hud (still defined and tested).
- Theme repaint: the dock registers one `bind` with Hud that forwards to the live view's binder.
- Not exercised in Studio: tap versus swipe (decision 12), live variant switch.

## Round 2
- Fix: `Parts.Binder.bind` now returns a remover. `Parts.dots` collects the removers of its ring repaints and `Dots.destroy` calls them, so selecting items no longer grows the view's binder or repaints destroyed rings.
- `ViewDeps.bind` and `DotsOpts.bind` types changed to return `() -> ()`. GridView ignores the return value (its own binds live as long as the view).
