# Phase 4 task 7: Upload pipeline

## Changed
- `scripts/upload_pieces.py` (new, stdlib only): walks `art/out/<family>/*.fbx`, keeps ids listed in `art/out/pieces.json`, sha256 against `art/out/uploads.json`, uploads new or changed pieces (POST create; for changed pieces PATCH `/assets/v1/assets/{id}` with the new file, falling back to re-create on 400/404/405/501), polls `operations/{id}`, 429 backoff by Retry-After, `x-api-key` only when `ROBLOX_API_KEY` is set (cloud proxy adds it otherwise). Saves uploads.json and regenerates PieceAssets.luau after every piece. Flags `--dry-run`, `--only`, `--limit`, `--self-test` (multipart builder).
- `scripts/upload_config.json` (`groupId: null`; the script exits 2 with a clear message when null).
- `art/out/uploads.json` (empty `{}`), `src/shared/furniture/PieceAssets.luau` (generated, empty frozen table for now).
- `src/server/house/PieceLoader.luau` (module, started first in `Main.server.luau`, before remotes): creates `ReplicatedStorage.Assets.Pieces` if missing, loads missing entries with `InsertService:LoadAsset` in pcall, 8 workers in background tasks, takes the first MeshPart (descendant search), renames it to the piece id, anchors it, CanCollide and CanTouch off, parents it. Never blocks start.
- `tests/shared/PieceAssets.spec.luau`: every id is in `Pieces.byId` and a positive integer.

## Results
`SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh --fix`: all checks passed. `--self-test` ok.
`python3 -I scripts/upload_pieces.py --dry-run` lists all 136 pieces on disk (136 entries in pieces.json); head of output:

```
136 pieces on disk, 136 to upload
  new      arm_recliner  art/out/living/arm_recliner.fbx  69a299b3f6
  new      arm_rolled  art/out/living/arm_rolled.fbx  5048fd03e9
  new      arm_slim  art/out/living/arm_slim.fbx  480bd83518
  new      arm_track  art/out/living/arm_track.fbx  8693dc9ef1
  new      back_dchair  art/out/dining/back_dchair.fbx  1244fc7753
  new      back_spindle  art/out/dining/back_spindle.fbx  d0807f05ed
  new      bar_bulbs  art/out/decor/bar_bulbs.fbx  042e6fcbfa
...
```

## Risks and notes
- Assembler (lines ~138-150) clones a BasePart or Model template, overrides `Size` to the recipe size and moves the pivot to the base centre, so import scale does not matter. Axis and front direction depend on the FBX export frame (axis_up Y, axis_forward Z, verified phase 1 task 14); a LoadAsset'd MeshPart should match, but this is unverified in Studio. Task 15 should check one piece visually.
- Because Size is overridden, a piece whose imported mesh has a wrapper Model with a non-identity part offset is still fine, but the loader keeps only the first MeshPart; pieces are one mesh each by design.
- Update (PATCH) semantics for Model assets were not verifiable offline; the request uses `updateMask=` empty with the file part. If the API rejects it with 400/404/405/501 the script re-creates (new asset id, old one orphaned). Other errors are reported as failures.
- Real uploads untested (no key in this session). The API response shape assumed: operation `path` or `operationId`, `done`, `response.assetId`.
- InsertService:LoadAsset only works for assets the game owner (group) can use; the group must own the experience or the assets must be shared with it.
- Phase 4 ledger `docs/plans/phase4.ledger.md` had an uncommitted modification before this task; I left it untouched.

## Round 2
Review fixes applied.
- `scripts/upload_pieces.py`: per-piece `except Exception` reports and continues; 401/403 (create, PATCH or poll) raises AuthError and stops the run with exit 2 and a bad key or scope message. Before polling, `{"pendingOperation", "sha256"}` (plus the old `assetId` for a changed piece) is saved to uploads.json; the next run plans such pieces as `resume` and polls first, creating nothing. A finished-with-error operation clears the record (back to new or changed); timeouts and network errors keep it. uploads.json and PieceAssets.luau are written to `.tmp` then `os.replace`. PATCH falls back to re-create only on 404/405/501; 400 is an error. Unused tuple slot removed from `multipart`, docstrings fixed. `--self-test` now also covers the atomic write and the resume plan.
- `src/server/house/PieceLoader.luau`: loaded MeshParts get `TextureID = ""` and any SurfaceAppearance descendants destroyed; workers spawned directly, no outer spawn or wait loop.
- Results: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh --fix` all passed; `--dry-run` and `--self-test` pass.
- Unsure: a resumed operation for a changed piece records the new sha, so if the file changes again meanwhile it shows as changed next run (intended). Real API untested.
