# Phase 5 task 16b report: Ari's Studio notes, client

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes (stylua, selene, luau-lsp, rojo, Lune, engine place build). Mode table in phase5.md untouched.

## 1. Cutaway per room span
- Pure math in `src/shared/camera/CutawayMath.luau`: `rangesOf(rooms, id, alongX)`, `inRanges(u, ranges)`, `cutSpans(spans, runCut, ranges)`.
- `src/client/camera/Cutaway.luau` now fades per part (an Item per Full, Full_n, Stub, Stub_n, skin, trim part, and per mounted part) instead of per wall. A part is cut when its run is cut (unchanged cutSet) and its position along the run lies in front of the focused room (decision F13 focus). No focused room cuts the whole run as before. Mounted items follow the stretch their pivot hangs on. `isCut(wallId)` now reports the Full part's goal.
- Interior runs already split per face piece (`wall_<run>_<side>@<room>`), so they split at room boundaries with no builder change.
- Exterior walls did not split, so `src/server/plots/HouseBuilder.luau` now splits Full, Stub and skin pieces at the edges of rooms that touch the wall (`roomCuts`), through new `Openings.split` in `src/shared/zones/Openings.luau`. Cost: a few extra parts on walls bordering several rooms.
- Specs: `CutawayMath.spec` ("cutSpans: a long run is cut only in front of the focused room", "rangesOf: an L shaped room ..."), `Openings.spec` ("split: ..." x2).

## 2. One scope outline
- New pure `src/shared/camera/CellOutline.luau` (cells to loops, collinear merged, `close` fills 1 cell gaps such as walls and doorways between scope rooms). `RoomMarks.luau` draws one part per merged segment around the whole scope. Pulse untouched.
- Spec: `tests/shared/CellOutline.spec.luau` (single rect, two rooms with wall and door give one loop, gap wider than one cell stays two, L shape, hole gives two loops, stepped rooms).

## 3. Fix list collapses
- `src/client/ui/react/TodoPanel.luau`: the header is a button; tap or click folds the rows away and back. Header with the count stays. State is module level, so it lasts the session only.

## 4. Hover name tags
- Mouse only (`PreferredInput` via InputActions.preferred). MouseEnter shows the same tag the press shows and holds it until MouseLeave: `ToolBelt.luau` (move, rotate, tiers, remove), `WallBelt.luau` (wall tool and actions), `Hud.luau` (catalog button). No new text.
- The top bar has no name-tag buttons today, so nothing changed there.

## Not done or unsure
- No Lune spec for the Cutaway/RoomMarks/UI wiring (Roblox globals); needs a Studio look. Engine spec `HouseBuilder.engine` was not run (no cloud run); it only asserts Full, Stub and SkinFull exist, which still hold.
- Exterior splits use the rooms at build time, so a room boundary created later by a player wall does not split the exterior wall; the cut then covers the whole exterior piece there.
- Cut range is by the focused room's extent along the wall axis, so a camera yawed far off axis can leave a sliver of wall standing beside the room.
- Collapsed panel: fixes finishing while folded fade when unfolded.
