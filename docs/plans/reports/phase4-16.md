# Phase 4 task 16: Catalog categories UI

Status: done. check.sh (with SELENE_CONFIG=.cache/selene-cloud.toml) passes.

## Changes
- src/shared/ui/CatalogTabs.luau (new, pure): ORDER, tabs(items) (categories with a sold, non-dated item, fixed order), roomCategory(rooms, id), defaultTab(tabs, roomCategory, last) (room category if it has a tab, else last tab, else first).
- tests/shared/CatalogTabs.spec.luau (new): order, dated and empty skipped, room default, keep last, fresh session.
- src/client/ui/Hud.luau: horizontally scrolling icon-only tab row at the top of the drawer (44 px squares, selected tab uses accent/accentInk, others track/ink, repainted on theme change). Cards are built per category on first selection and kept; other categories are hidden with Visible. Opening the drawer selects the tab from a provider (Hud:setFocusCategory). Switching tabs resets the scroll. The tab row scrolls rather than wraps so six 44 px targets fit the ~184 px phone drawer without eating card height.
- src/client/ui/Icons.luau: new dining, living, bath, light, decor icons drawn from frames (kitchen reuses Icons.counter); added to the story list.
- src/client/camera/Cutaway.luau: Cutaway.focusedRoomId() exposes the room holding the camera focus.
- src/client/Main.client.luau: wires the provider (focused room id to RoomRect.category).

## Phase 2 leftover (Ctrl Z / Ctrl Y labels)
Already handled in the code: SafeEdges.drawerTop adds KEYCAP_ROOM when preferred input is KeyboardAndMouse, and Hud.relayout reruns on preferred input change. I made no change for it. Not verified visually in Studio.

## Unsure
- Not tested in Studio at 667x375 or PC; layout is by construction (tab row 44 px, scroll below at TAB_ROW + 6).
- "Selected room" is not used; only the camera-focused room, as the brief says to look at Cutaway.
