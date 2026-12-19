# Icons task 7: tier colours and tile belt

Status: done. Checks: `SELENE_CONFIG=.cache/selene-cloud.toml SKIP_ART=1 bash scripts/check.sh --fix` all pass.

## Changed
- `src/shared/ui/ThemeTokens.luau`, `src/client/ui/Theme.luau`: tokens tierCare, tierRefresh, tierCostly, tileInk (same hex in both themes).
- `src/shared/ui/TierStyle.luau` (new, pure) and `tests/shared/TierStyle.spec.luau`: colorKey(tier), plus a check that tier tokens match across themes.
- `src/client/ui/react/ToolButton.luau`: new optional props `tile`, `ring`, `scale`. Tile: tier-colour face, no stroke unless ringed, locked glyph blends 50% toward the tile colour (the Icon host is not a transparency group). Ring is a 3 px stroke. The pulse stroke still wins over the ring. The pulse tween now scales from the base scale.
- `src/client/ui/react/ToolBelt.luau`: ladder tiers and Remove are tiles with cream glyphs. Armed tier keeps its colour with an accent ring and 1.08 scale. Header comment updated (F8 amended). Move, Rotate and wall actions unchanged. Sizes, cost labels, tags and hold behaviour untouched.

## Notes
- Remove is a tile now, in tierCostly (it was panel with an over-coloured glyph), since the plan lists it as a tier colour. Its armed state also gets the ring.
- Locked tile background transparency 0.55 is the existing ToolButton behaviour, kept.
- Not checked in Studio.
- Not pushed.

## Round 2 (amended decision 3)
- Tier colours now tierCare #2F5A8C, tierRefresh #3C4D5E, tierCostly #B0443A, new tierLocked #4A5560 (ThemeTokens, Theme.Tokens). Spec checks the hex values and that all five tile tokens match across themes.
- Locked tiles: ToolBelt passes `tierLocked` as the face (Remove too); ToolButton draws tile faces opaque (the old 0.55 face transparency now only applies to non-tile buttons). The glyph keeps `tileInk` and uses real transparency 0.62: `Icon` takes a new `transparency` prop and, when set, hosts the glyph in a CanvasGroup with `GroupTransparency`. No colour blend any more.
- Every tile gets a 1.5 px `tileInk` UIStroke at 0.78 transparency on an inset child frame (face minus 3 px, same corner), so the stroke sits inside the face. The armed ring and pulse stroke are unchanged on the face itself.
- Not checked in Studio. Not pushed.
