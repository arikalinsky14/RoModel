# Phase 5 task 16g: review fixes for 16b to 16e

Must-fix
1. HouseState: `missed` is filled only when the house is locked after having been unlocked (`unlockedOnce` and `finished` flags). A fresh locked, never-unlocked house has missed == nil. The shown test also compares baseId(target) with the surprise id. Spec updated in tests/shared/FloorChoices.spec.luau.
2. RenovateController: after a successful confirm, if a new snapshot already arrived (snapSeq changed) the ids are painted from it; otherwise the ids are kept in `awaitingSnapshot` and repainted from the snapshot's reno in setSnapshot.
3. Cutaway.isPartCut(part) added; SelectionController.pick uses it per Full part.

Should-fix
- WallEdit.freeCell: a freed floor host now also needs its decor to pass Grid.check against the host in its new state, else the edit is refused as occupied. No new spec (fixture for decor on a floor host in WallEdit.spec was not cheap); not covered by a test.
- WallToolController: cutDoor refusal reads a.door (both action and actOnSelection).
- MAX_MANY: HouseState.MAX_MANY now reads ArgCheck.MAX_MANY (HouseState requires ArgCheck).

Not done
- Unsubscribing syncIdle in WallToolController.stop(): Main calls stop() at phase changes and start() only once, so unsubscribing there would end idle wall actions for good. start() already unsubscribes before resubscribing, so nothing leaks today. Left as is.

Checks: SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh passes.
