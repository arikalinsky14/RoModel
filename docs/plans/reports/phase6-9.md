# Phase 6 task 9: walk-through showcase

Changed: `src/shared/round/TourShot.luau` (new, pure: shot timeline, seed, obstacle rect, focus point, look low pass), `tests/shared/TourShot.spec.luau` (new), `src/client/round/TourCamera.luau` (beginWalk, setPath, isWalking), `src/client/round/ShowcaseTour.luau`.

How it works
- Each slot opens with the 2 s overhead orbit (existing cutaway), then the eye walk (1.6 m) runs to the slot's endsAt. Short slots shorten the establishing shot (fast rounds: 2 s then 4 s).
- Paths are built lazily per slot and cached in ShowcaseTour (cleared when the slot changes): the edited-house path 0.4 s into the overhead shot, the before path on first need. Seed = round * 100 + slot. Geo from the plot Room's WallEdits attribute via HouseGeo.shared. Obstacles from the plot's Furniture models (ItemId attribute, pivot, footprint; floor mount items only, doorway items skipped). Before path uses start geo and start items. Focus = largest scope room (change size is not cheaply known).
- Walk: Cutaway stops, DollhouseCamera stops, TourCamera drives a Scriptable camera on RenderStepped with the look direction low passed (rate 7 per s). Ceilings shown through CeilingGuard.setShown on the toured plot, or on the before clone while the before view is up. LightController.setViewed unchanged. Roof stays hidden by RoofGuard.setToured.
- Before view during the walk: the clone plays the start-geo path on the same clock (cut on swap, no turn blend). Compare hold still toggles it.
- If no path can be built (pcall failure, no scope rooms) the overhead orbit simply continues.

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes (TourShot spec included).

Not verified in Studio (no pass done): visual smoothness, ceiling/light look, clone ceilings (BeforeView template may have none), Cutaway/other pose listeners while DollhouseCamera is stopped during the walk (getPose reads zero; Cutaway is stopped, others untested), path build time on a phone.

## Round 2

Changed: `src/client/round/ShowcaseTour.luau`, `src/shared/round/TourShot.luau` (walkClock), `src/client/Main.client.luau` (one guard).
- Other path prebuild: the before or after path that is not wanted yet gets built once, 1.0 s into the slot (main path stays at 0.4 s), so the before to after switch finds it cached.
- Eye lights: `LightController.setEye(true)` when the walk starts, `setEye(false)` in clearTour. Main's eye listener already skipped the guard while the tour is active; it now skips `LightController.setEye` too, so a late eye leave cannot dim the tour. setEye is an idempotent flag, so repeats are harmless.
- Allocation: the RenderStepped clock uses `TourShot.walkClock` (two numbers, no table); `TourShot.at` is only called until the walk starts, not per frame while walking.
- Data wait: the after path waits (up to 1.0 s from slot change) for the Room WallEdits attribute and a non-empty Furniture folder, then builds with whatever exists. The before path does not wait (start data only).
- Note: after the tour ends, light eye is false even if the player was in eye mode on their own house before; it follows the next eye change.

Checks: see commit (check.sh run with the cloud selene config).
