# Phase 5 task 15b: Studio in-game pass

Branch `claude/project-thread-88zi52` at 56356c2. No game code changed. Run on the PC in Studio (MCP, Play mode, Rojo
connected, `RoundFast = true`, `RenovateSeconds = 600`). Screenshots are in `phase5-15b/`.

Setup notes
- Studio was not running at the start. I opened `RoModel.rbxlx`, connected the Rojo plugin (Connect, then Accept on the
  sync prompt). All 129 scripts under Shared, Server and Client then matched disk (length compared after CRLF to LF
  normalisation, every one equal). Before the sync the place held old phase 4 scripts.
- Rounds seen: kitchen, living, bath (random draws). Phone check used Studio's Device Simulator (iPhone 6 Plus, 736x414,
  landscape; I did not pick iPhone 7 667x375). Mouse checks were on the default 1920 style viewport.
- Input tip for later passes: `user_mouse_input` takes GUI space coordinates (screen y minus the 58 px top inset, so use
  `AbsolutePosition + AbsoluteSize / 2` straight from Luau). Screen coordinates miss by 58 px. The first click after a
  UI change sometimes needs a hover first (moveTo, wait, click).

## Failures and findings (worst first)

1. **Structure tab crashes when its door cards are built (check 6, partial fail).**
   `Hud.luau:754` `attempt to index nil with 'color'` in `buildCategory`, reached from `selectTab` (Hud.luau:851).
   Door swatches are made by `chestSwatch` (`Catalog.luau:1121`), which only sets `finishes.wood` and `finishes.metal`,
   but the card code reads `swatch.finishes.paint.color`. Result: the Structure tab shows the Wall card only, no door
   items at all (`door_sixpanel_075` and `door_sixpanel_09` are not dated, so they should be there). The crash is
   after the Wall card was parented, so the first tap on the Structure tab also left the Kitchen tab highlighted with the
   Wall card sitting on top of the kitchen cabinet list (`selectTab` aborted before hiding the other cards). A second tap
   worked. Fix idea: give `doorSwatches` a `paint` finish (or let the card code fall back to `wood`). Screenshot:
   `06-structure-tab-wall-only.jpg`. Door placement from the catalog is therefore untested here.

2. **Scope outline is not visible in Play (check 2, fail).** In a living round (scope living plus entry),
   `workspace.RoomMarks` holds 4 `Edge_n` parts (orange, Transparency 0.15, Y 0.0196, thickness 0.018). They form one
   rectangle, about 27.3 x 15 studs, centred near x 29.7, z 7.5. No orange outline appears in the screenshot
   (`02-living-round-no-scope-outline.jpg`). Likely under the floor or z fighting (a part 0.018 thick at Y 0.02 sits
   inside the floor slab), or too thin to see. Fix idea: raise it above the floor surface and thicken, in
   `src/client/camera/RoomMarks.luau`. I could not tell whether the rectangle is the right shape (living plus entry
   only) because it never shows.

3. **Server warns "shell update failed" three times in the living round.**
   `HouseService: shell update failed: HouseBuilder:1459: HouseBuilder.update: model was not built by HouseBuilder.build`
   (`HouseBuilder.luau:1459` assert on `states[model]`, caught at `HouseService.luau:321`). Logged between
   "round 1 renovate" and "round 1 showcase". My own wall remove and undo both rendered correctly, so these may be the
   bots' wall edits (bot plans open plans at the end of renovate) or a house whose `Room` model was rebuilt after
   `setZone`/`rebuildGreybox` without a `HouseBuilder.build`. If it is the bots, their opened walls would not show in the
   showcase shell. Needs a look at which slot logged it (the warning does not name the slot).

4. **Stray orange outlines on furniture and walls in rooms outside the scope (visual, needs a decision).**
   Whenever a floor tier or replace is armed/confirmed (kitchen and living rounds), orange outlines trace furniture and
   wall faces in other rooms (dresser, sofa, bathtub, a wall section, the whole bath and bedroom floors). They look like
   leftover `ArmedOutline` highlights. Not a continuous scope outline, and not what check 2 describes. Screenshots:
   `09-armed-tier-preview-stray-outlines.jpg`, `10-living-wood-replace-no-reveal.jpg`,
   `phone-iphone6plus-living-round.jpg`.

5. **Asset load noise in the Output (not game logic, but loud).** About 100 lines per round of
   `ContentId: rbxassetid://... failed due to: No asset content representation found while do_not_fallback_to_baseline
   is set to true` (ids 83075219012959, 78235890396789, 106543167266145, 109246389893326, 108391691934683,
   100417551333885, 73203455030514, 133638012897387, 99492423363117, 124746129017480) and
   `rbxassetid://203785492 ... Asset type does not match requested type`. Meshes still rendered. Probably the 16f
   re-uploaded pieces or materials that are still processing, or textures wired as the wrong asset type (203785492 looks
   like a Decal id used as an Image). Worth checking `Materials.luau` and `PieceAssets.luau` ids.

6. **Not verified: before view roof (basics).** Voting lasts only a short while with `RoundFast`, and each of my tool
   calls costs 10 to 20 s, so both attempts to press and hold the compare button landed after the next round had begun.
   Roof hidden on the toured house: pass (below).

7. **Not verified: server timings.** `execute_luau` on the Server DataModel gets its own module copies: `require` of
   `HouseService` returned no sessions (`HouseService.state(0..15)` was nil), so I could not time `EditWall`, bot planning
   or `applyPlans` on the live server (and a monkey patch of `Zones.available` had no effect: the living round was a
   random draw). The Lune numbers in `phase5-15.md` still stand. A timing pass needs a temporary Studio only script or
   `os.clock` logging in the services.

8. **Check 1 (long back wall) is not conclusive.** In the living round the south exterior wall in front of the living room
   shows at half height while the stretch beside the bedroom stays tall (`02-living-round-no-scope-outline.jpg`), which
   fits "only the stretch in front of the room in view drops". I did not rotate the camera to a back wall to confirm it
   on the longest wall.

9. **Check 10 (hidden hardwood) not observed.** I replaced a kitchen floor (oak style $828) and a living floor (wood
   pick) and neither round had hidden hardwood: no notice, price the full $828 and $1,134, standard wood look. The round
   draw is random and I could not force it (see 7). Still to do: force a hardwood surprise through a script on a server
   session, then re-run.

## Passes

- **Check 3, fix list header folds on tap:** pass (`03-fix-list-folded.jpg`; second tap unfolds).
- **Check 4, mouse hover names belt buttons:** pass ("Clean", "Replace", "Remove" tags; `04-hover-belt-name.jpg`).
- **Check 5, living/entry wall row:** pass. Tapping the living/entry wall shows paint tiers ($22, $54, $216) plus remove
  ($504), door ($450), move (`05-living-entry-wall-row.jpg`). Remove with the armoire beside it: wall removed, armoire
  stays (`05-wall-removed-armoire-stays.jpg`). Undo restores the wall and $0 (`05-wall-remove-undone.jpg`). The wall row
  hides remove/door/move when two walls are selected (`08-two-walls-selected.jpg`).
- **Check 6, Wall card:** the Wall card is there (see failure 1 for the doors).
- **Check 7, paint twice:** pass for floors. Kitchen floor Clean $51, then $255 tier, each worked on the first
  confirm (spend $51 then $306, tier switches the preview and replaces the first)
  (`07-paint-twice-floor.jpg`). Walls: the wall belt painted-tier prices appeared, but I did not paint a wall twice.
- **Check 8, multi-select:** partly. Walls: a second tap added a second wall to the selection (outline on both, belt
  showed the shared paint tiers, wall actions hidden). I did not confirm a multi paint or see the summed cost on
  screen, and the "tap again drops one" case was not tried.
- **Check 9, floor Replace:** pass. Nine choices with prices: $374, $601, $488, $715, $828, $1,395, $1,055, $1,735,
  $374 (the last, matching the first price, is presumably "match"). I did not compare its look to the original floor
  (`09-floor-replace-choices.jpg`).
- **Check 11, arc lamp:** pole rises from the base, slightly off centre toward the +x end of the base (about 0.5 stud),
  arcing right; not at the corner. Built with `Assembler.build` in a ViewportFrame
  (`11-12-pieces-back-view.jpg`, `12-sofa-recliner-arc-lamp-front.jpg`).
- **Check 12, recliner and sofa arms:** arms meet the back and base with no seams or gaps in the front view; a flat dark
  wedge shows on the far arm of `sofa_floral` (shading only). Not checked from every angle.
- **Phase 5 basics:**
  - Scopes: kitchen, living, bath all drew and ran. A kitchen round let me tap the dining and living floors (belt shows
    "Damaged" and tiers for living); I did not test whether out-of-scope taps are refused server side.
  - Undo/redo: wall remove undone and redo button lit; floor replace undone ($306 restored)
    (`undo-after-floor-replace.jpg`).
  - Round reset: after results and lobby the next round started clean (budget $0, timer, new scope) in two later rounds
    (`phase5-round-reset-bath-round-phone.jpg`).
  - Roof hidden during renovate in all rounds, and hidden on the toured house in the showcase (living and bath rounds,
    `phase5-roof-hidden-on-toured-house.jpg`, `phase5-roof-hidden-on-toured-house-bath.jpg`).
  - Bots open plans: not confirmed (see failure 3).
  - Door items: not testable (failure 1).
  - Phone: iPhone 6 Plus landscape, belt (5 buttons plus tag), HUD, fix list and top bar all fit with no overlap
    (`phone-iphone6plus-living-round.jpg`, `phase5-round-reset-bath-round-phone.jpg`). Remaining hover only checks need a
    mouse, so they were not repeated on the phone.
