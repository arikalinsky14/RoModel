# Phase 3 end-of-phase review fixes

Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` passes (377 unit tests).

## Must-fix

1. Avatars hidden outside renovate. New `src/client/round/AvatarHider.luau`, called from `applyPhase` in `Main.client.luau` (`setHidden(not renovating)`, so also before the first phase arrives). Every other player's character: BaseParts (accessory handles included) get `LocalTransparencyModifier = 1`, Decals (face) get `Transparency = 1` with the original saved and restored, and `Humanoid.DisplayDistanceType = None` with the original restored. New and respawning characters are caught through PlayerAdded, CharacterAdded and DescendantAdded while hidden. Own character is untouched.
2. Owner mapping removed from the wire. `RoundPublic.houses` is replaced by `houseCount: number?` (set in brief and renovate only, omitted in showcase and results). `HouseRef` is gone from `Types`; it is now `PlotService.HouseRef` (server only). BriefCard reads `houseCount`. PlotService attributes PlotSlot and PlotOrigin stay.

## Should-fix

3. BotService.applyPlans calls `state:unlock()` before `BotPlanner.run` (lockAll locks right after). Chose this over skipping lockIfExpired.
4. Lobby names: one list ordered by join time. RoundService keeps a shared join counter for humans (`humanJoin`, set at start and PlayerAdded) and bots (`botJoin`, set when a bot joins), and `build` sorts on it.
5. BOT_NAMES: `sage.lane` is now `sage_lane`. RoundTuning spec asserts `^[%w_]+$` for every name.
6. SettingsSheet: catcher ZIndex 28, sheet frame 30, More button 31, above LobbyScreen and ResultsScreen (20). While the sheet is open the catcher now sits above the full-screen screens, so a tap elsewhere closes it first.
7. VoteBar compare: on press it listens to the press input's `UserInputState` change and to `UserInputService.InputEnded`, and releases on either, so sliding off the button no longer sticks the hold. Also released on unmount. Not covered by a unit test (Roblox input objects).
8. BriefCard: the held brief lives in a ref and the fade effect depends only on `inBrief`, so a RoundState push mid-fade does not restart it.
9. ResultsScreen: `RoundPublic.startsAt` added (server time the phase began, set by RoundService in `onPhase` and at start). Length and elapsed come from `startsAt` and `endsAt`; the RoundFast and RoundTuning guess is deleted. Lobby `startsAt` is the time the lobby phase began, not the countdown start (nothing reads it there).
10. One drawer top formula: `SafeEdges.drawerTop(edges, keyboard)`. `HudLayout.drawerTop` and `HudLayout.topRowBottom` are deleted, as is `SafeEdges.topRowBottom`. Hud calls it with `InputActions.preferred() == "KeyboardAndMouse"` and relayouts when the preferred input changes. Key label room is added only for keyboard and mouse; touch keeps the full drawer height. Pinned in `SafeEdges.spec`, old HudLayout drawer tests removed.
11. ShowcaseTour with a gone plot: the target becomes the next slot in the tour whose plot exists (no before view for a skipped-to slot, compare still works); if none, the before-view clone and tour camera are cleared and a home callback (set from Main with `ShowcaseTour.setHome`) puts the orbiting camera and cutaway back on the player's own house, once per stretch. `ShowcaseTour.isGone(slot)` feeds a new optional `gone` argument of `VoteBarModel.build`, which makes the house inactive (spec added).

## Nits

- `buildTree(phase)` in Main.client replaces the positional booleans.
- `RoundTuning.slotX(slot)` (pure, specced) is used by PlotService and ShowcaseTour for the slot origin.
- Metrics comment now says cost labels sit above the belt button face.
- Unused `phase = changed` assignment removed from RoundService.
- UiStore comment updated for house count.

## Notes

- Particle emitters or other effects parented to a character are not hidden (default avatars have none).
- Not exercised in Studio; client input and camera changes (7, 11, AvatarHider) are only type checked.
