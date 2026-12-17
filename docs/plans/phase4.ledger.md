# Phase 4 ledger

Branch: claude/phase4-plan (PR 12). The overnight kickoff builds on the plan branch so Ari sees one PR.
Cloud checks: `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh` (see phase3 ledger header for the std).

| Task | Status | Base | Commit | Notes |
|---|---|---|---|---|
| 0 | done | 2a52c14 | | roadmap excerpt written while planning |
| 1 | done | 6c506cf | 736ccbf | cloud Blender + art checks; 89-line diff, controller read it (no issues). Workbench previews need libegl1 in cloud |
| 2 | done | 736ccbf | a42a855 | contracts; Opus review APPROVE, its gaps became decision 13 and round 2 (controller read round 2 diff) |
| 8 | done | a42a855 | 66f8bab | kitchen family, 12 items, render in /mnt/project-files/phase4-renders/kitchen.png. Follow-ups: task 5 must keep wall items out of floor placement and bot plans; door-pair sink bases take no reface (Recipe.hasFronts), so the sagging sink door fix needs a front mapping for door pairs in task 4 |
| 11 | done | 66f8bab | 85d21a1 | bath family, 13 items, render /mnt/project-files/phase4-renders/bath.png. Follow-ups: porcelain uses paint slot (ladder would repaint toilets; give porcelain its own slot in task 6), vanities take no reface (door pairs, same as sink bases) |
| 10 | done | 85d21a1 | 808b9f4 | living family, 12 items, render /mnt/project-files/phase4-renders/living.png. Follow-ups: new fabric slot; Ladder COVERS has no cushion/arm/leg, so a torn sofa is replace-only until mapped (suggest cushion+arm: reface and clean, leg: refinish and clean); hasFronts/applyFront know only doors and handles |
| 9 | done | 808b9f4 | 586c677 | dining family, 5 items, render /mnt/project-files/phase4-renders/dining.png. Follow-ups: chair seat and back cushions use fabric slot (same ladder mapping as living); base_side and top_side from living reused |
| 12 | done | 24b873a | f0b3773 | decor family, 15 items, render /mnt/project-files/phase4-renders/decor.png. Follow-ups: new slots (shade, bulb, leaf, trim, ink1-3, accent, pages, vase) need Look/Palette awareness if they should be repaintable; arc lamp arm lies outside the root footprint. Follow-ups: arc lamp arm overhangs its footprint by about 0.95 m (server overlap misses it; task 5 should use a full bounding box); new swatch slots (shade, leaf, ink, etc) need Look/Palette decisions in task 6 |
| 7 | done | 8b060de | 758be03 | upload pipeline; Opus review APPROVE, should-fixes done in round 2 (controller read). Group id 558526997. Real upload untested: first run in a fresh session (key is a network secret, new sessions only). Task 15: check mesh orientation, CollisionFidelity |
| 12b | done | 075fcb8 | aa8ea46 | plant leaves attach to soil or branches, with an automated attach check; changed plant pieces need re-upload in a fresh session |
| 3 | done | b96c468 | 62231fa | zone everywhere; Opus review APPROVE; should-fixes (pcall setZone, build-then-swap plots, bot budget, listener order, timeout pose, HouseService zone check) folded into task 4; Studio check of three zones moved to task 4 |
| 4 | done | c26f605 | 5b926d3 | living and bath zones + task 3 should-fixes; Opus review APPROVE, round 2 fixes (controller read). Open follow-ups: windows and door openings in RoomBuilder move to task 13; bath third fix reverts from tile to towel bar in task 5; wall start items (kitchen wall cabinets, print, light bar, mirror, towel bar) land in task 5; floor reveal effect (hardwood good, subfloor bad) missing, RevealEffect only plays on walls; Studio check of three zones moves to task 20 |
| 5 | done | 9dfcf62 | 075fcb8 | wall, surface and rug mounts, host carry, wall start items, bath towel bar fix restored; Opus review APPROVE; decision 7 amended (wall items checked in 3D vs floor items and decor), round 2 (controller read). Open: arc lamp arm bounding box; host replace drops decor silently (phase 5 pulse); Studio check of ghost on walls and tops and pose heights in task 20 |
| 7b | open | | | uploader hashes FBX bytes, and every re-export changes bytes (metadata), so a family rebuild marks all its pieces changed. Fix: hash geometry or export deterministically. Workaround used 2026-12-17: restored byte-identical files for 29 unchanged decor pieces |
| 23 | in progress | ed73b2a | | random surprise pools (Ari 2026-12-17) |
| 24 | in progress | 6127c7a | | surprise notice |
| 16 | in progress | 00d63df | | catalog category tabs |
| 17 | done | b91a4f3 | 8863d32 | countertop colour (second disc row, server-checked topSwatch, refinish keeps palette stone finishes, no price change); Sonnet review PASS. Task 20: check top row fits phone card; fold top colours into Palette later |
| 18 | done | 8863d32 | 8c2f7eb | counters that join (visual, recomputed per change); Opus review APPROVE. Should-fix (Assembler extension only for BasePart templates) and nits folded into task 6. Task 20: check stretched tops with 0.15 and 0.075 m gaps, vanity basin stretch |
| 6 | done | 8c2f7eb | aacb0c4 | materials module (static Rojo MaterialVariants, empty asset table), porcelain slot, fabric reupholster via reface, tiers that cover nothing are locked, task 18 fixes; Opus review CHANGES, round 2 (controller read). Open: Budget prices wood arms for reface (overcharge); lock card has no info for coverage locks; textures not baked yet (task 13) |
| 13a | done | ff50c61 | 08e5427 | window and door openings (wall splitting, trim, door swing and window rules, ZoneCheck); Opus review APPROVE. Should-fix (Cutaway CastShadow on trim) and nits (opening pulse, RoomBuilder assert, frosted bath glass, BathZone comment) folded into task 19. Task 20: check wallpaper seams on split walls |
| 13b | done | 4b0e6ad | 1d41b98 | 16 baked tileable maps + 6 normals (numpy), upload_materials.py (dry run ok), MaterialNormalAssets; render /mnt/project-files/phase4-renders/materials.png. First real upload must confirm Decal vs Image id and normal green channel |
| 19 | done | 7243dcf | 11ceda9 | bots furnish by room category, counter runs, reupholster, materials, budget cap; voter content term (decision 16); 13a fixes; Opus review CHANGES (RoomFit by category), round 2 (controller read). Task 20: check trim Highlight, Cutaway trim shadows |
| 20 | open | | | Studio functional pass (Remote Control on Ari's PC); checklist items collected in rows above |
| 20 | done | aa53381 | eab8ca7 | Studio pass (Sonnet, Ari's PC); report docs/plans/reports/phase4-20.md: 6 fails |
| 21 | in progress | eab8ca7 | | fixes from task 20 |
