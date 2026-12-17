# Phase 3 task 10: lobby screen and brief card

## Changed
- `src/shared/ui/BriefLines.luau` (new, pure): display lines for a brief (client, two style words, tier word, `Money.format` budget), `seconds(endsAt, now)` (nil while endsAt is 0), `fade`, `chips` (humans only, capped).
- `tests/shared/BriefLines.spec.luau` (new): lines, seconds, fade, chips.
- `src/client/ui/react/LobbyScreen.luau` (new): full-screen dim panel, big countdown number and one name chip per human. Waiting (endsAt 0) shows three quiet dots, no number. Self-gates on `round.phase == "lobby"`.
- `src/client/ui/react/BriefCard.luau` (new): client line, two style pills, tier and budget pills, countdown, one dot per house (no names). Shown in `brief`, then holds the last brief and fades out over 0.6 s (CanvasGroup) when the phase moves on, then unmounts.
- `src/client/ui/react/useServerNow.luau` (new, not in the brief's file list): small hook returning `workspace:GetServerTimeNow()` refreshed on an interval, shared by both screens.
- `src/client/Main.client.luau`: mounts both in `buildTree` (all phases; each component returns nil outside its phase, which lets the card fade after the phase flips).

## Notes
- Bots never appear: only `round.humans` is read.
- Sizes: 44 pt minimum targets, text sizes by Big/Small layout, card width scale-based with a UISizeConstraint, padding from live safe edges, theme tokens only (both themes).
- Waiting-state dots are static (no animation).
- No headless React render spec exists in this repo, so the components are covered by the pure helper spec and Studio checks only.

## Checks
`SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix`: all pass.

## Studio screenshot checks for task 15
Each at 667x375 and 1920x1080, light and dark theme:
1. Lobby with endsAt 0 (waiting): dots only, no number, no bots as chips.
2. Lobby counting down: number centred, chips wrap, long name truncates.
3. Brief card: client, two style pills, tier and budget, countdown, house dots; no overlap with the More button or safe edges (try a notched device emulation).
4. Brief to renovate: card fades out in about 0.6 s and the top bar and belt appear; lobby to brief swaps cleanly.
5. Late join during brief and during lobby show the right screen.
