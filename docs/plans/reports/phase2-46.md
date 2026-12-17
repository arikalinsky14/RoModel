# Phase 2 task 46: room names stay in view

## Changed
- `src/shared/camera/FloorLabel.luau`: added `textWidth(roomWidth, distance)` and `nearPos(roomCenter, roomSize, yaw, textW, rotation)`.
- `src/client/camera/RoomMarks.luau`: label position is now computed per label (not fixed at the room centre) and rewritten with the rotation in the existing yaw watch (change of 1 degree or more). Width comes from `textWidth` using the default camera distance for the zone.
- `tests/shared/FloorLabel.spec.luau`: specs for both new functions.

## Rules as built
- Position: room centre moved toward the camera by 25 percent of the room extent along the camera floor direction (extent = w*|sin yaw| + d*|cos yaw|), clamped per axis so the rotated text box stays inside the room.
- Width: half the room width (was a third), at least the width that gives 18 px text on 667x375, capped at 90 percent of the room width. TextScaled kept.

## Size estimate (18 px minimum)
Vertical FOV 70 gives 375 / (2 tan 35) = 268 px per meter at 1 m. Glyphs fill about 0.7 of the box height and the floor is foreshortened by sin 50 = 0.77, so text px = box height (m) * 144 / distance. Min box height = 18 * distance / 144 = 0.125 * distance, width = 4x that. The default distance (`CameraMath.default(zone).distance`) is used; zooming out past it can go below 18 px. This is an estimate, not measured.

## Tests
`SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix`: all checks passed.

## Studio check (not run here)
Phone default view: "Dining" and "Kitchen" visible, not behind the doorway wall, Kitchen at least about 18 px. Orbit on PC: text stays upright and inside its room.
