# Phase 5 task 15c: Studio follow-up pass at 5dfe6ab

Run by Sonnet in Studio (Rojo synced, 134 of 134 scripts match disk by length), Play mode, four plots with bots.
No game code was changed. A temporary server Script (two, in ServerScriptService, Play session only) wrapped
`ZoneSurprises.draw`, `BotPlanner.plan`, `BotService.applyPlans`, `HouseState.editWall`, `HouseState.renovateMany` and
`HouseBuilder.build/update` to force hardwood and to time them. Both vanished when Play stopped; nothing was saved or committed.
Screenshots: `phase5-15c/`. Pure Debug remote calls (`skip`, `addTime`, `setRenovate`, `fast`) made it possible to run 5 rounds in minutes.

## Failures and findings (most important first)

1. **Scope outline (RoomMarks) is still not visible in a living round.** The 4 `Edge_n` parts now sit at Y 0.12
   (lifted), are 0.214 studs wide, Transparency 0.15, orange (0.91, 0.51, 0.23), SmoothPlastic, `CastShadow` false.
   Screenshot `02` shows no orange anywhere on the house. Recoloring the same parts neon green and opaque (`01`)
   shows the loop plainly, so position and lift are right and the problem is a hairline width plus a
   low-contrast orange on beige floors and walls. It is also a bounding rectangle (27.3 x 15 studs at
   x 16.3 to 43.2) that cuts through the hall, neighbouring rooms and under walls, so only short pieces are ever
   exposed near the sofa. Guess: `RoomMarks.luau` thickness (try 0.4 to 0.6) and material Neon, or draw it as
   a polygon along the real zone cells instead of the bounding box.
2. **Multi-select lets a player add an out-of-scope surface and then fails silently.** Tapping living floor, then a
   second floor (the tap at the hall/bedroom area hit `floor_bed_2`) previews and prices both (carpet $1,071 for the
   pair, plush $1,429) and the Confirm button (click and Enter, 3 tries) does nothing. Server log:
   `renovateMany floor_living,floor_bed_2 replace carpet_plush ok=false reason=out_of_scope`. The client should refuse
   to add out-of-scope surfaces to the selection (like single selection does) or show the refusal pulse.
   Guess: `Main.client.luau:712-728` (the `SelectionController.toggle` branch) needs the same scope check as `select`.
3. **Multi-select preview price differs from the server charge.** Direct `RenovateMany({floor_living, floor_entry},
   replace, carpet_plush)` charged $1,260, the UI preview for a different pair (living + bed_2) said $1,429, so
   not directly comparable. Re-check once item 2 is fixed with two in-scope floors. Not confirmed as a bug.
4. **Hardwood notice amount.** After forcing the hardwood surprise (my wrapper drew cost -500), replacing the living floor
   with laminate ($1,134 option) showed "Good news: Hardwood under the carpet! +$1,134" while the bar dropped only to
   $567 spent (so the real saving was $567, half the option price). The headline number is the full option price, not the
   money actually saved. If the draw cost is meant to drive the figure, it should read about +$567 (or the drawn
   amount). Guess: `NoticeModel.amount` input in `Hud.luau`/`SurpriseNotice.luau` takes the option price instead of
   `Budget.revealed` saving. Note the cost -500 was forced by me, so the real draw range is -350 to -650.
5. **Debug menu buttons are 44 x 26 on the phone simulator** (667 x 375). Under the usual 44 px touch size. Alpha only.
   `SettingsSheet.luau`. Also the menu has no label for the section (fine by the no-text rule).
6. **Compare hold in the showcase is hard to judge.** Holding the compare button while the tour moves did show the
   house, but the roof stays hidden (`LocalTransparencyModifier` 1 on the viewed plot, 0 on the others) both during and after
   the hold, so I cannot tell whether the "before" state drew its roof. Needs Ari's eyes with the tour paused.
   `BeforeView.luau`.
7. **Arc lamp hitbox does not cover the arm.** `floor_lamp_arc` (Plot_0 `bm_3`, rotation 0): base and Hitbox at
   (52.500, y, 29.464); Hitbox size 1.214 x 7.007 x 1.071. `stem_arc_2` MeshPart: position (53.957, 3.593, 29.464),
   Size (3.000, 6.829, 0.086), MeshSize (3.002, 6.827, 0.086), PivotOffset (0, -3.414, 0). Base MeshPart size
   (1.214, 0.179, 1.071), shade (55.446, 6.495, 29.464) size 1.286 x 0.732 x 1.286. The stem spans x 52.457 to
   55.457 from the base center to the shade, so the render is consistent, but the overlap box (1.214 wide) misses the
   arm and shade, which reach 2.9 studs from the base: another item can be placed inside the arm.
   `Catalog.luau:907`, `Pieces.luau:398`.
8. **ContentId noise.** Only two ids appeared in 5 rounds this time (a different set than 15b): `203785492`
   (3 lines at server start, "Asset type does not match requested type") and `118808759926738` (about 24 lines each time a
   showcase starts, "No asset content representation found"). Neither string exists in `src/`, and a property scan of
   Workspace, ReplicatedStorage, ServerStorage, StarterGui, StarterPlayer, Lighting, SoundService,
   MaterialService, Players, PlayerGui and the character (MeshId, TextureID, ColorMap, NormalMap, Image,
   SoundId, AnimationId, ShirtTemplate, etc., plus the applied HumanoidDescription) found zero holders. So I
   could not name an instance path. Likely engine side (avatar or bot character content loaded at showcase). The ten ids from 15b did
   not show this time. Suggest `Hud`/avatar hider work be checked with the dev console's Memory tab instead.

## Passes

- **Sync:** 134 of 134 `LuaSourceContainer`s match disk (LF-normalised lengths).
- **Debug menu (PC and phone):** section shows sun and moon, then Skip, +1 min, Reno 2m, Reno 8m, Fast on, Fast off
  (`09`, `10`). On the phone sim, Skip and +1 min clicks ran (`debug skip` and `debug addTime` in the server log).
  Via the remote: `setRenovate 120` gave a 120 s renovate next round (rem 120 then counting down, with fast off),
  `fast` ok, `setRenovate 5`, `addTime 5` and an unknown action return `bad_args`, 4 calls in a burst return `rate_limited`.
  Workspace attributes `RoundFast` and `RenovateSeconds` do not change (they are inputs, the debug values override
  them in `RoundService`). Reno and Fast buttons were not clicked in the UI (remote only).
- **Structure tab (15b crash fixed):** opens with Wall card and `door_sixpanel_075` / `door_sixpanel_09` cards (Honey oak,
  $290 and $320). No client error (`07`).
- **Doors through EditWall:** close of the existing cased opening `d_living_entry` charged $380; a new door at `at=10`
  on `w_living_entry` charged $450 (`d_cut_1`); closing a cut door refunded $450; undo chain restored $0 exactly.
  `at` values that are not multiples of 5 returned `bad_args`; `at=15, 20` returned `occupied` (armoire `l4`).
  Slide through the UI and the Replace-door UI were not driven (the click path to a door card was not found in time).
  Removing wall `w_living_entry` cost $504 and undo restored $0; `w_living_kitchen` is `out_of_scope`.
- **No "shell update failed" warnings in 5 rounds** (living x3, kitchen x2): zero warnings or errors besides ContentId.
  Bot houses show their wall edits in the showcase tour (`13`, a bot house with a removed wall and new openings).
- **Armed outline scope:** with the Refinish tier armed on the living floor (`04`), orange outlines hug only in-scope
  walls and the living furniture. No outline on out-of-scope furniture or walls.
- **Hardwood:** with a forced hardwood draw, replacing the living floor with laminate showed
  "Good news: Hardwood under the carpet!" (item 4 for the amount), the floor became pale oak and the bar showed $567 (`06`).
  Refinish ($255) of the living floor did not trigger the notice. Replacing with carpet left the hardwood
  unfound and the results screen showed "Missed: hardwood" (`11`).
- **Multi-select (two in-scope floors via the server):** one `RenovateMany` call summed cost ($1,260 for plush over
  living and entry) and undo reverted both. The UI path is item 2.
- **Showcase +1 min:** `addTime 60` accepted in showcase; the tour kept moving, no dead air noticed.

## Timings (server, Studio, 4 plots, 3 bots)

| Step | n | min | median | max |
| --- | --- | --- | --- | --- |
| `BotPlanner.plan` (per bot) | 9 | 25.7 ms | 63.0 ms | 216.0 ms |
| `BotService.applyPlans` (all bots) | 4 | 26.0 ms | 27.7 ms | 38.6 ms |
| `HouseState.editWall` (includes 0.02 ms refusals) | 58 | 0.0 ms | 1.5 ms | 42.2 ms |
| `HouseBuilder.update` | 21 | 1.3 ms | 2.2 ms | 6.5 ms |
| `HouseBuilder.build` (round start, per house) | 9 | 21.0 ms | 23.5 ms | 36.7 ms |

Round trip of one EditWall from the client (remote call, localhost) was 49 to 86 ms. The worst `editWall` values (27 to 42 ms)
were first door and close edits after a fresh build.

## Not done

- Door slide and Replace door through the UI (only the EditWall server path).
- Reno and Fast buttons by click; remote only.
- Before view roof with the tour paused (item 6).
- ContentId holders (item 8).
