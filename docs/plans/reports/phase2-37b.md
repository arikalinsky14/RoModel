# Phase 2 task 37b: review fixes

1. Main.client.luau dispatch: a hold with UiStore armed ~= nil and mode "previewing" now calls new
   SelectionController.holdInfoOnly (picks target, fires onHold for the card, no select) and skips
   forceRestore. Other holds unchanged.
2. Hud.luau: catalog name tag now right of the button, vertically centred (AnchorPoint 0,0.5; Position 1,6,0.5,0).
3. SettingsSheet: closes when UiStore.drawerOpen turns true; new optional onOpen prop, wired in Main to the new
   Hud:closeCatalog(), called when the gear opens the sheet. DisplayOrder left unchanged: the ReactHud holds the
   belt, picker and info card, which must stay under or beside the Hud panels in the same corners; raising it
   could not be checked on device, and the two-way close removes the overlap anyway.
4. Belt tag ZIndex 5 -> 10 (above top bar and to-do panel, which use 5 or default).
5. TodoPanel: at most 4 rows drawn (MAX_ROWS); header still uses the full model sum.
6. ToolBelt tag x: subtract Metrics.PAD (scroll frame sits at beltLeft - PAD and button x already includes PAD).
7. Theme.world.markText and markStroke added; RoomMarks uses them.

Checks: scripts/check.sh all pass. Not verified on device.
