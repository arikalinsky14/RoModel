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
