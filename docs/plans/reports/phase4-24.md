# Phase 4 task 24: Surprise notice

Status: done. All checks pass (`SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh`).

## Changes
- Label fixes (ZoneSurprises): bath tile "Solid subfloor under the tile", living stain "Water stain behind the wall", living trim "Solid oak framing behind the wall"; `take` lost its `r` param; the lobby comment moved onto `newState` in HouseService; ZoneContent spec now `spent >= 0`.
- Server: snapshots are already per player (`PlacementsChanged:FireClient` to the owner), so no new remote. `HouseService.publish` adds `label` and `good` to each entry of `revealed` in the owner's push only (via `ZoneSurprises.entry`). `Types.Revealed` and `Report.Revealed` gained optional `label`, `good`. Unrevealed surprises never leave the server; `HouseService.snapshot(slot)` (bots, round service) stays unenriched.
- Pure: `src/shared/ui/NoticeModel.luau` (headline, amount "+$500"/"-$900" via Money, drain fraction, dedupe feed with seed/reset/take, queue enqueue/dismiss) with `tests/shared/NoticeModel.spec.luau`.
- Client: `src/client/ui/react/SurpriseNotice.luau` (under the timer, one line, green `under` / red `over` tint, X button 44 px, 5 s auto close with draining bar, queue shows first). `UiStore.notices` holds the queue. Main.client mounts it while renovating and feeds it from snapshots.
- `RevealEffect.play(roomModel, surfaceId, good?)`: floors (`Floor_<roomId>`, matched by SurfaceId) get a warm shimmer (good) or dark stain pulse (bad); walls unchanged.

## Notes and concerns
- Undo that un-reveals shows nothing; re-reveal in the same round is deduped. Dedupe state (both the notice feed and the existing `seenReveals`) now clears when the round phase becomes "brief", because surprise ids (e.g. "mold") repeat across rounds and previously the effect would never replay in a later round. Old queued notices are dropped then too.
- The first snapshot only seeds (rejoin does not replay), as the existing effect did.
- Floor effect and card visuals are untested in Studio (no Studio run in this session).
- Floor overlay uses a Neon slab for the good shimmer.
