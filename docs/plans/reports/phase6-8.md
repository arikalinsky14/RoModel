# Phase 6 task 8: TourPath

Files: `src/shared/round/TourPath.luau`, `tests/shared/TourPath.spec.luau`, this report. No other file touched.

API
- `TourPath.build(geo, scopeRooms, seed, opts?) -> Path?` (nil when no scope room exists). `geo` is a `HouseGeo.Geo` (edited house). `seed` is a number or string (round id plus slot). `opts.focus` (metres) is the spot to end facing; `opts.obstacles` is a list of item footprint rects in metres.
- `Path = { samples, waypoints, length, rooms, doors, skipped }`. Samples are every 0.1 m: `x, z, dx, dz, s` (unit look direction, arc length). Camera height (1.6 m) is the caller's.
- `TourPath.at(path, t, duration)` plays the path in any duration (ease in and out over 8 percent each end); `TourPath.cruiseSpeed(path, duration)`.

Method: cell map clearance grid, 8 neighbour Dijkstra with a clearance penalty below 0.35 m (item footprints cost 30x, never hard blocked), line of sight simplification that never loses clearance the raw route had, doorway crossings forced through the doorway centre (approach points both sides), seeded entry doorway from outside the scope, nearest unvisited scope room by doorway hops (focus room last), centripetal Catmull-Rom with per segment straight fallback if the curve would leave floor or lose clearance.

Specs (12, all pass): inside floor cells and visits every room for the three scopes, 0.35 m clearance away from doorways, doorway centres hit within 6 cm, starts outside scope, determinism per seed, time scaling fits any duration, focus facing, wall removed, wall added, item footprints avoided, degenerate inputs (one room, duplicates, empty, unknown, whole house, tiny rooms).

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` all passed.

Notes
- Rooms no route reaches are listed in `skipped` rather than teleported to.
- If the only doorway into the scope leads into the focus room, the walk goes round and returns to it (focus room is last).
- The clearance spec exempts samples within 1 m of a doorway centre (door cells are narrow).
- Not measured: build time in engine (brute force clearance grid, ~RADIUS 6 window per floor cell; fine under Lune).
