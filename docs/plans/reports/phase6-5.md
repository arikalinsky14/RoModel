# Phase 6 task 5: Lights runtime

Status: done. Checks pass (`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh`), with the other implementer's in-progress files in the tree.

## Changed
- `src/shared/lighting/LightPick.luau` (new, pure): `pick(candidates, focus, cap)` lights at most 8 (CAP), focus-room items first, then nearest, ties by id, non finite positions skipped. `focusPoint` meets the camera look ray with the floor plane (camera position when looking level or up).
- `tests/shared/LightPick.spec.luau` (new): cap, ties and order independence, focus room, NaN/inf, focus point.
- `src/client/lighting/LightController.luau` (new): `setViewed(plotOrClone or nil)`, `setEye(bool)` (brightness x1.5, hook for task 6), `viewed()`, `count()`. Scans every 0.25 s for Models with an ItemId attribute whose Catalog row has `light`; adds an Attachment (top of the model, bottom for ceiling mount) with PointLight or SpotLight (Face Bottom, Angle 100), Shadows false, Range = LightDef.range in studs, under the model's primary or first part. Lights are removed when the view changes, the root leaves the tree, or an item drops out of the nearest 8.
- `src/shared/furniture/Catalog.luau`: `light` rows on floor_lamp_brass, floor_lamp_arc, table_lamp. Wall sconce and light bar have none (brief named floor and table lamps only).
- `src/client/Main.client.luau`: require, own plot viewed at start, restored after tour finish and in the setHome callback.
- `src/client/round/ShowcaseTour.luau` (small hook, outside the parallel list but camera adjacent): sets the toured plot, the before clone while shown, the plot again on hide, nil in clearTour.

## Notes
- Not verified in Studio (no engine pass run). Range assumed in studs, as in task 3.
- Focus uses the camera look ray on the floor plane, not a room id (the controller has no room per item; LightPick supports `room` when a caller has it).
- Own plot stays lit in results and lobby too.

## Round 2
- `LightController.add`: the Attachment is parented before `WorldPosition` is set (world space needs the part).
- `BeforeView`: clone models now carry the `ItemId` attribute, so the before view gets lights.
- Candidate cache: `known` is filled once from the viewed root and kept current by `DescendantAdded` and
  `DescendantRemoving`; the 0.25 s timer only re-ranks (no `GetDescendants` walk per tick). Connections are dropped in
  `stopLoop`.
- Hysteresis: `LightPick.pick(candidates, focus, cap, lit, margin)`; a lit light counts `margin` closer
  (`LightPick.MARGIN` = 0.5 m). Spec "a lit light stays unless beaten by the margin".
- Checks: check.sh (selene cloud config, SKIP_ART) all pass. Not run in Studio. Concern: a model whose `ItemId`
  attribute arrives after it is parented would not be cached until re-viewed (HouseService sets it before parenting).
