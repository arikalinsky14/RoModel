# Phase 5 task 16h: fixes from the 15b Studio pass

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` all pass. Nothing was run in
Studio or on Open Cloud (no `ROBLOX_API_KEY` in this session), so items 2 to 4 are unverified in game.

## Done

1. **Structure tab crash.** `src/client/ui/Hud.luau`: the dot colour falls back paint, wood, metal, stone, steel, then grey.
   `selectTab` now runs `buildCategory` under `pcall` and warns with the tab name, so a failing card can no longer leave
   the previous tab half shown. Door cards should now build.
2. **Scope outline invisible.** `src/client/camera/RoomMarks.luau`: the lines were 0.018 studs thick at 0.0106 above the
   floor top (the floor top is the plot origin, a HouseBuilder invariant), which z-fights away at dollhouse distance. They
   are now 0.12 studs thick, starting 0.06 studs above the origin. CanQuery stays off.
3. **Shell update warning.** Cause (most likely): `HouseBuilder` kept per-model state in a weak-keyed table
   (`__mode = "k"`) keyed by the Room Model. Nothing else holds a Lua reference to the Room (sessions hold the plot), so the
   engine can collect the wrapper and the entry vanishes, which gives the assert "model was not built by
   HouseBuilder.build" at the next wall edit (the bots' edits at renovate end). Fix in `src/server/plots/HouseBuilder.luau`:
   a strong table, entry removed on `model.Destroying`. `HouseService.syncShell` warning now names the slot.
   Could not reproduce offline; check that the three warnings are gone and bot wall edits show in the showcase.
4. **Stray orange outlines.** `ArmedOutline` outlined every fitting target in the whole house. It now takes a `zone`
   getter (Main passes `ZoneClient.get`) and skips items and surfaces outside the scope rooms (`Scope.hasItem` and
   `Scope.hasSurface`). Files: `src/client/selection/ArmedOutline.luau`, `src/client/Main.client.luau`.

## Not fixed

5. **ContentId noise.** None of the failing ids (83075219012959 etc.) appear anywhere in the repo, including
   `art/out/uploads.json`, `MaterialAssets`, `MaterialNormalAssets` and `PieceAssets`. So they are ids nested inside the
   uploaded piece Model assets (mesh and texture content that `InsertService:LoadAsset` in `PieceLoader` pulls in), not ids
   we pass anywhere. Likely cause: the 16f in-place re-uploads, whose inner mesh ids are still processing or failed.
   `203785492` is not ours: it has shown in every Studio report since phase 2 and is a Studio or engine default asset,
   so ignore it. To settle it, someone with the Open Cloud key should fetch the asset details of the piece assets
   re-uploaded in 16f (stem_arc, cushion_recliner, cushion_sofa2/3, frame_recliner, frame_sofa2/3) and re-run
   `scripts/upload_pieces.py --only <ids>` if their state is not Complete. No key here, so nothing was uploaded.
6. **Arc lamp pole offset.** Not changed. Recipe math: `base_arc.ArcSocket.x` = 0.408 and the stem bbox centre is 0.4125 from
   the pole, so the pole lands at -0.004 m if Roblox's x flip on import (assumed in the 16f comment) is real, or 0.82 m
   off if it is not. The observed 0.5 stud (about 0.14 m) matches neither, so the cause is something I cannot see offline
   (import pivot, or the assumed flip not applying evenly). A blind socket change could make it worse. Needs one Studio
   measurement: world X of `stem_arc` MeshPart centre and a vertex bounding box (`MeshPart.MeshSize`, `PivotOffset`)
   versus the base part. A recipe fix is then a one line change to `ArcSocket` in `src/shared/furniture/Pieces.luau`
   (and the matching `art/decor/pieces.py` socket); no re-export should be needed.
