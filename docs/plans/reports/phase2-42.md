# Task 42: Readable room names

Changed: `src/client/camera/RoomMarks.luau` (name now a SurfaceGui on the server-built `Floor_<roomId>`, the separate Name_ part is gone, outlines unchanged; `start` takes the Room model), `src/shared/camera/FloorLabel.luau` (new pure maths), `tests/shared/FloorLabel.spec.luau`, `src/client/ui/Theme.luau` (markText now #1E2832, markStroke removed), `src/client/Main.client.luau` (passes roomModel).

Details: SurfaceGui Adornee floor, Face Top, PixelsPerStud 40, LightInfluence 0, text #1E2832 at 0.35 transparency, no stroke, label width one third of the room width. The floor part is found with `WaitForChild(name, 10)`; if missing or the marks were restarted, it returns silently. The label is positioned at the room centre via `FloorLabel.scalePos` from the floor's centre and size (in origin space, so the floor running under walls and to the interior centre line is accounted for; origin rotation cancels because floors are axis-aligned with the origin).

## Orientation reasoning
- Top face: gui x (right) = part +X, gui y (down) = part +Z, so the gui's "up" is part -Z. Scale coordinates are therefore the plain offset from the floor's min x / min z corner. This is from memory of Roblox's SurfaceGui face conventions; not verified in Studio.
- Seen from above, so the text is not mirrored (Top face is viewed from outside, +Y).
- But the default camera has yaw 45 (forward = (sin, cos) on x,z; right = (-cos, sin)). Unrotated text would run along +X, which on screen points left and up, so it would read rotated 135 degrees. I added `label.Rotation = 180 - yaw` (= 135 at the default yaw), derived from atan2(right.z, right.x) in gui space. It reads upright at the default camera. If the player orbits yaw, the name rotates with the floor (no live update). 

## Checks
`SELENE_CONFIG=/tmp/sel/selene.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass, including new FloorLabel spec.

## Studio check (for task 43)
Names are upright, dark, solid, not speckled, centred in each room at 667x375 and 1920x1080 at the default camera. If mirrored or sideways, adjust `rotationForYaw` (try 90 - yaw or yaw - 45 offsets).

Concern: the Theme.world markStroke key was removed (no other users found by grep).
