# Phase 2 task 19: Inspector report and surprise reveal

## Built
- `src/shared/ui/Report.luau` (pure, Lune spec `tests/shared/Report.spec.luau`): `rows` (fix glyph name,
  one-word label, done flag from `snapshot.fixes`), `doneCount`, `takeNew(seen, revealed)` (returns
  unseen reveal ids and marks them seen).
- `src/client/ui/react/InspectorReport.luau`: `Button` (clipboard, pulses with an orange ring until
  first opened) and `Panel` (one row per fix: glyph, word, tick box that fills with a check when done).
  Not a full-screen layer, so the belt and commit cluster stay tappable. No fly-to (decision 25).
- `TopBar.luau`: clipboard button between the points chip and the timer; panel sits under the chips
  (receipt moved one slot down). `UiStore` gained `reportSeen`.
- `src/client/renovate/RevealEffect.luau`: client-only dark green-grey blotch Parts on both faces of
  every part with the target SurfaceId, held 1.5 s then faded 0.6 s and destroyed.
- `Main.client.luau`: plays reveals from snapshots via `Report.takeNew` with a session `seenReveals`
  table (no replay on undo and redo). Teaching: the initial catalog pulse now waits for the first
  report open (skipped if a catalog pick already happened).

## Tests
`bash scripts/check.sh --fix` passes (stylua, selene, luau-lsp, rojo build, unit tests incl. Report spec).

## Studio check steps for task 22
1. Play at 667x375 and 1920x1080: the clipboard pulses at start, sits left of the timer, top bar not
   crowded. Tap it: panel shows Door, Countertop, Floor, Stain with empty boxes; pulse stops; the
   catalog button starts pulsing. Screenshot open report on both sizes.
2. Open panel with the belt visible and a selection active: belt and commit cluster still tappable.
3. Fix each required item: its box ticks after the snapshot arrives.
4. Replace `wall_K_W`: blotches show on that wall for 1.5 s then fade; mold cost appears. Undo, redo,
   undo, redo: no second reveal.
5. Open the report while the draft receipt is open at 667x375: check nothing runs off the bottom.

## Concerns
- Blotches are plain child Parts; they do not follow Cutaway's `LocalTransparencyModifier`, so when a
  wall is cut down the blotches on the full part may float for the 1.5 s. Unverified in Studio.
- Which face reads as interior is covered by marking both faces; mirrored x on the back face.
- The panel plus the draft receipt could be tall at 375 px (rows are at least 34 px); needs a Studio look.
- Reveal for a surprise already present in the first snapshot plays once on join.

## Round 1
- RevealEffect blots only the part named Full (no Stub z-fight) and mirrors its LocalTransparencyModifier onto the blotches every Heartbeat while they live.
- Blotches go on the interior face only: sign chosen from the wall model's NormalX/NormalZ (interior is at the opposite side of the normal).
- Main seeds `seenReveals` from the first real snapshot without playing, so a rejoin does not replay.
- TopBar: opening the report closes the draft receipt, and tapping the points chip closes the report; the receipt is hidden while the report is open.
- Report labels have a fixed width (6 times text size) so the tick column lines up.
