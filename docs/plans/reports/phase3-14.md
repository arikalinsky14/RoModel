# Phase 3 task 14: Phase 2 leftovers

## Changes
- HudLayout: `beltBottom` is now the margin only (8 on Small, 12 on Big), so the catalog button and belt buttons sit on the bottom safe edge. `LABEL_H` is 14 and is the cost label height, drawn above the button face inside the belt column (column bottom aligned). New `KEYCAP_ROOM` (22) and `drawerTop`.
- SafeEdges (not in the brief list): `beltBottom` drops LABEL_H; `topRowBottom` adds KEYCAP_ROOM, so the Hud drawer starts below the Ctrl Z / Ctrl Y labels at every layout size. The undo cluster itself did not move.
- ToolBelt: cost label LayoutOrder 0 (above the face), column aligned bottom.
- Metrics (not in the brief list): info card bottom adds LABEL_H so it clears the cost labels.
- Specs: HudLayout pins belt bottom 8 at 667x375 and 12 at 1920x1080, drawerTop 80 and 100; SafeEdges spec beltBottom updated.
- Hud.luau needed no edit (it reads SafeEdges).

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.

## Studio checks for task 15 (not run here)
1. 667x375 touch: catalog button and belt button bottoms are 8 px above the screen bottom (safe edge); cost labels show above the buttons, not clipped; button size still 44.
2. 1920x1080 KB+M: same at 12 px.
3. 1920x1080: open the catalog; Ctrl Z and Ctrl Y labels fully visible above the drawer, no overlap. Repeat at 667x375 with KB+M preferred.
4. Info card for a locked belt button sits above the cost labels, not over them.
5. Both themes.
