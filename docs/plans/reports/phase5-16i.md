# Phase 5 task 16i report

Fixes for the "Still failing or new" list in phase5-15c.md.

1. Scope outline: RoomMarks lines are now 0.12 m wide, Transparency 0, Material Neon, Theme.world.outline (accent orange), CanQuery off. The cell math moved into pure `CellOutline.scopeCells` (scope rooms plus walls between them, never other rooms) which RoomMarks calls. New Lune spec on the living scope (living + entry) checks the room cells are inside, other rooms are not, and every loop vertex lies on the true boundary.
2. Multi-select scope: `armedTap` (Main.client.luau) ignores out-of-scope items and surfaces (no preview, no add); `SelectionController.toggle` refuses out-of-scope surfaces via Scope.hasSurface(ZoneClient.get()). The Confirm path already shakes on any refused or failed reply (RenovateController.confirm).
3. Hardwood notice amount: NOT changed. The notice shows the Budget.revealed refund (2/3 of the oak price, 1,134 in the report). The budget then moved by 567 only versus the preview, because the player was charged the oak price (1,701) up front, not the laminate price (1,134) shown in the preview. Both numbers are right for their own meaning; making the notice read 567 needs the picked option price, which is not stored (surface keeps only found_oak). Needs a decision: either store the picked option, or reprice the preview of a wood pick over hidden hardwood.
4. Arc lamp: catalog footprint is now 1.18 x 0.36 m and the base sits at x -0.4175 (`at`), so the origin is the centre of the lamp span (pole, arm, dome) and the hitbox covers it all. The pole is still on the base. House1994 lamps bed2_3 and bm_3 moved +0.45 m in x so the base stays where it was.
5. Debug buttons are at least 44 x 44 (debugH and debugW floor at 44, sheet width follows).

Checks: all pass except luau-lsp, which flags a DeprecatedApi warning in src/server/round/DebugService.luau (GetRankInGroupAsync). That file is untouched here; the failure is pre-existing.

## Follow-up: hardwood notice amount (item 3) and lint

- The wood pick over hidden hardwood is now stored with the reveal. The look stays `found_oak` (`reno.replaced`); the picked option id goes in the new server-only `Reno.pick` (set in `HouseState.planRenovate`, kept by `Ladder.apply` until another replace, compared by `renoEqual`, and stripped from every snapshot, so clients never see it and still cannot send `found_oak`, which the replace check refuses).
- `Budget.surfaceCost` charges the picked option's price (the same as its preview). `Budget.revealed` refunds `area * (picked rate - oak rate / 3)` (never below 0), so the net is one third of the oak price for the area and the notice equals the preview price minus the net, the real saving. An oak pick behaves as before (refund two thirds of oak). Before, a laminate pick was charged oak and the notice showed 1,134 while the bar moved 567.
- Specs in `FloorChoices.spec`: laminate and plank picks (net near a third of oak, notice near preview minus net, stored look found_oak, `pick` absent from the snapshot) and undo, redo and a repeat pick restoring the charge.
- Lint: `DebugService` reads the rank with `GroupService:GetRolesInGroupAsync(userId, groupId)` (the highest Rank among the returned roles, 0 for a non-member or a failed lookup after the existing retry), since `Player:GetRankInGroupAsync` is deprecated in the current type definitions. The roles value is typed `any` there, so the code accepts a list of roles or a single role table. Not exercised against the live API.
- luau-lsp also flagged `RoomMarks` passing `{ RoomRect }` to `CellOutline.scopeCells`; its parameters are now typed `{ Types.RoomRect }`.
