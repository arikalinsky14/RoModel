# Store layouts (B on PC, C on touch) and game icon

Branch: `claude/project-thread-khqeb7`, based on `claude/project-thread-88zi52` (PR 13). The PR targets that branch.
Checks in cloud: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`.
Source: Ari's picks on the UI research page (https://claude.ai/artifact/JmCSep3JAMhKpnRnziUWry), mockups in the
project files `ui-research/store/layout-B.html` and `layout-C.html`.

## Goal

Replace the left catalog drawer with a bottom dock in two layouts:
- **B, "grid"** (mouse and keyboard, gamepad): category icon rail on the left, a two-row grid of picture and price
  tiles that scrolls sideways, a detail pane on the right with the item name, colour dots, price and Buy.
- **C, "cards"** (touch): one row of large cards, a header with a back chevron and the category name, colour dots
  of the selected card in the header. Back opens the category picker: one row of large category cards.

Hud's public API stays the same, so `Main.client.luau` does not change. The drawer code moves out of `Hud.luau`
into `src/client/ui/catalog/`, which keeps this work's footprint in `Hud.luau` small (Phase 5 and 6 also edit it).

## Decisions (amend by number)

1. Layout follows `InputActions.preferred()`: `"Touch"` gets C, anything else gets B. It switches live on
   `InputActions.onPreferredChanged`; an open dock rebuilds in the new layout on the same tab, keeping the chosen
   colours. A touch laptop therefore shows C after a touch, so B's rail never needs 44 px targets (Ari's open
   point: "B rail icons must be touch-size on hybrid devices").
2. Both layouts sit on the bottom edge: left at `SafeEdges.beltLeft(edges)` (right of the catalog button), bottom at
   `SafeEdges.beltBottom(edges)`, right at `edges.bottomRight.x` from the right edge. The commit cluster is hidden
   whenever the dock is open (Hud closes the dock in every pending mode), so the space is free.
3. The selection belt (React `ToolBelt`) hides while the dock is open: `BeltLayout.beltVisible(mode, drawerOpen)`
   gains the second argument, the same pattern as `wallToolVisible`. Replace still works: it opens the dock, the
   belt hides, a pick places the replacement.
4. Width is the free span, capped (B 820, C 900). Height is fixed per layout and size class (numbers in task 1),
   and never more than 45% of the screen height: tiles and cards shrink to fit, never under 44 px.
5. Tap rule, both layouts: a tap on an unselected tile or card selects it; a tap on the selected one picks it
   (same as Buy in B). B opens with the first item of the tab selected so the detail pane is never empty. C opens
   with nothing selected; the header dots show only once a card is selected.
6. C opens straight on the items of the default tab (`CatalogTabs.defaultTab`: room in view, then last tab), saving
   a tap. Back shows the picker. Picking a category shows its items. Opening with no tabs shows the picker.
7. The selected C card is 1.3 times as wide as the others and has an accent border ("expands"). The selected B tile
   has an accent border.
8. Category names shown in C's header and picker cards: Kitchen, Dining, Living, Bath, Lighting, Decor, Structure.
   These are labels, not explanations (hard rule 3). B shows no category names, only rail icons (`Icons[tab]`).
9. The Wall card (structure tab) has the wall-tool icon as its picture, name "Wall", no price and no colours. Picking
   it fires `onWallPick` as now.
10. Thumbnails stay per-item `ViewportFrame`s rendered with `Assembler.build`, built lazily the first time a tab is
    shown, re-rendered when a colour changes. One thumbnail per item, shared by the views (re-parented on a layout
    switch, not rebuilt).
11. Counter tops: items with `topSwatches` show a second, smaller dot group (B: under the main dots in the detail
    pane; C: after the main dots in the header, a 12 px gap between groups). Hit areas stay 44 px in C.
12. Scrolling: `ScrollingFrame` with the bar hidden on C (touch drag) and a thin bar on B. Roblox does not fire
    `Activated` on a button when the touch became a scroll drag, which keeps swipe and tap apart; the Studio pass
    checks this.
13. Price text is `Money.format(Budget.itemPrice(id))` as now. B's Buy button says "Buy".

## Shared contract (task 1, pure, `src/shared/ui/StoreModel.luau`)

```lua
export type Variant = "grid" | "cards"
export type Rect = { x: number, bottom: number, w: number, h: number } -- x from left, bottom from screen bottom
export type GridMetrics = { pad: number, gap: number, rail: number, railButton: number, tile: number,
	priceH: number, detail: number, rows: number }
export type CardMetrics = { pad: number, gap: number, header: number, cardW: number, cardH: number,
	selectedW: number, footer: number }
export type DockIn = { w: number, h: number, left: number, right: number, bottom: number, small: boolean }
export type Screen = "picker" | "items"
export type CardsState = { screen: Screen, tab: string?, selected: string? }
export type TapResult = "select" | "pick"

StoreModel.variant(preferred: string): Variant            -- "Touch" -> "cards", else "grid"
StoreModel.CATEGORY_NAME: { [string]: string }            -- decision 8, includes "structure"
StoreModel.gridMetrics(small: boolean, maxH: number): GridMetrics
StoreModel.cardMetrics(small: boolean, maxH: number): CardMetrics
StoreModel.gridHeight(m: GridMetrics): number             -- 2 * pad + rows * tile + (rows - 1) * gap
StoreModel.cardsHeight(m: CardMetrics): number            -- 2 * pad + header + gap + cardH
StoreModel.dockRect(input: DockIn, variant: Variant): Rect -- decisions 2 and 4
StoreModel.tap(selected: string?, id: string): TapResult  -- decision 5
StoreModel.openCards(tabs: { string }, defaultTab: string?): CardsState -- decision 6
StoreModel.back(s: CardsState): CardsState                 -- picker, selection cleared, tab kept
StoreModel.chooseTab(s: CardsState, tab: string): CardsState -- items of tab, selection cleared
StoreModel.tapCard(s: CardsState, id: string): (CardsState, TapResult)
```

Base sizes (Big / Small), before the 45% clamp: grid pad 8, gap 6, railButton 40 / 36, rail = railButton,
tile 76 / 60 (the tile includes a price strip priceH 18 / 16), detail 180 / 150, rows 2.
Cards pad 8, gap 8, header 44, cardW 140 / 112, cardH 112 / 88, footer (name and price strip) 26 / 22,
selectedW = floor(cardW * 1.3). The clamp: when the height exceeds `maxH` (= 0.45 * screen h), shrink tile or
cardH (cardW keeps its ratio) to fit, floored at 44.

## Tasks

### 1. StoreModel (pure)
- Owner: luau-implementer. Review: sonnet-review.
- Files: create `src/shared/ui/StoreModel.luau`, `tests/shared/StoreModel.spec.luau`.
- Done when: `lune run tests/run` passes with the new spec; checks pass.
- Tests must cover: variant for all three inputs; heights equal the formula for Big and Small; the 45% clamp
  (a 300 px tall screen) and the 44 px floor (a 120 px screen); dockRect width capped (wide screen) and equal to the
  free span (phone 844 wide, left 66, right 8); tap select then pick, and tapping another id selects it;
  openCards with a default tab, with nil (picker), back keeps tab and clears selection, chooseTab clears
  selection, tapCard twice picks; CATEGORY_NAME has every `CatalogTabs.ORDER` entry.
- Report: `docs/plans/reports/store-1.md`.

### 2. Dock shell, shared parts and layout B
- Owner: luau-implementer. Review: sonnet-review.
- Files: create `src/client/ui/catalog/Parts.luau`, `src/client/ui/catalog/CatalogDock.luau`,
  `src/client/ui/catalog/GridView.luau`; edit `src/client/ui/Hud.luau` (drawer block and relayout lines only),
  `src/shared/ui/BeltLayout.luau` and its spec, `src/client/ui/react/ToolBelt.luau` (the one `beltVisible` call).
- Parts: `thumb(itemId)` (one ViewportFrame per item, decision 10, `render(itemId, swatch, top)`), `dots(...)`
  (a colour dot row with selection ring and a callback, the code now in Hud), `bind` is passed in from Hud.
- CatalogDock API (Hud is the only user):
  `new({ gui: ScreenGui, bind: (fn: () -> ()) -> (), onPick: (itemId, swatch, top?) -> (), onWallPick: () -> (),
  onOpened: () -> (), onClosed: () -> () })` returning `{ setOpen(open: boolean), isOpen(): boolean,
  setFocusCategory(fn), relayout(edges: SafeEdges.Edges), destroy() }`. It owns open state, last tab, chosen
  swatches, the variant (decision 1) and the dock frame; a view is `{ root: GuiObject, show(tab: string?),
  layout(rect, metrics), destroy() }`. Task 2 ships CardsView as a stub that requires nothing and shows GridView
  until task 3, so the game keeps working between tasks.
- Hud: keep every public method and signal; `openCatalog`, `closeCatalog`, `setLocked`, `setVisible`, `setMode`
  and the catalog button call the dock. `isOver` keeps working because the dock lives in the Hud ScreenGui.
- GridView per decisions 4, 5, 7, 9, 11, 13 and the mockup: rail scrolls vertically if the tabs do not fit.
- Done when: checks pass; BeltLayout spec covers `beltVisible(mode, true) == false`.
- Report: `docs/plans/reports/store-2.md`.

### 3. Layout C with the category picker
- Owner: luau-implementer. Review: sonnet-review.
- Files: create `src/client/ui/catalog/CardsView.luau` (replace the stub); edit `CatalogDock.luau` only to wire it.
- Per decisions 5 to 9, 11, 12 and the mockup: header (back chevron button 44 px, category name, colour dots on
  the right), one row of cards (picture fills the card above a footer with name and price). Picker: same row of
  cards, each with `Icons[tab]` large and the category name in the footer, no back chevron. State from
  `StoreModel.openCards / back / chooseTab / tapCard`.
- Done when: checks pass.
- Report: `docs/plans/reports/store-3.md`.

### 4. Game icon (main)
- Finalize the dollhouse cutaway (`ui-research/icons/icon-5b.svg`): thicker walls and floors, larger furniture,
  fewer pieces, key shapes inside the central 80%. Export 512 x 512 PNG to `art/icon/` with its SVG source and a
  64, 100 and 150 px preview sheet. Pass when the house, two rooms and the sofa still read at 64 px.

### 5. Studio pass (Sonnet, Remote Control on Ari's PC) `needs-coordinator`
- Ask the coordinator for the single Studio slot first. Sonnet runs Play, opens the dock in both layouts
  (Studio device emulator for touch), screenshots each, checks: tap selects then picks; Buy places; Back and the
  picker; layout switch while open; swipe in C does not pick; belt hides while open; Replace flow; phone
  emulator (iPhone landscape) fits under the top row. Report `docs/plans/reports/store-5.md`.

### 6. Taste check (needs-ari)
- Ari looks at both docks on PC and phone and says what to change.
