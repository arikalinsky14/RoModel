# RoModel

Roblox renovation game. Players get a fixer-upper house, a budget and an 8-minute
renovate timer, then vote blind on each other's results. Going over budget is allowed
but costs points. The full design doc is the source of truth:
https://claude.ai/code/artifact/91108e72-b6c6-46b4-b406-d210cd2e490c
(Ari can paste sections into `docs/design/` when a task needs them.)

## Stack

- Luau, strict mode (`--!strict`) in every new file.
- Rojo syncs `src/` into Studio. Toolchain is pinned in `rokit.toml`: rojo, stylua, selene, luau-lsp, lune.
- Tests for pure modules live in `tests/**/*.spec.luau` and run under Lune (`lune run tests/run`). `bash scripts/check.sh` runs every check.
- Tests that need the real engine live in `tests/engine/*.engine.luau` and run on Roblox servers through Open Cloud Luau Execution (`python3 scripts/engine_test.py`), so cloud sessions can run them with no Studio. Setup and limits: `docs/engine-tests.md`.
- Blender (headless, `blender --background --python`) builds furniture pieces in `art/`.
- Studio MCP is connected for reading and testing the open place. Code changes go through files, never by editing scripts inside Studio.

## Layout

```
src/server/    round state, budget, voting, saving (authoritative)
src/client/    camera, input, UI
src/shared/    types, furniture recipes, catalog data, scoring math
art/           Blender scripts per piece family, exports in art/out/
docs/plans/    phase plans written by romodel-plan
scripts/       check.sh (all mechanical checks)
tests/         Lune specs for pure modules; tests/engine/ in-engine specs
```

## Hard rules

1. The server checks every placement, purchase and vote. Never trust the client.
2. Players see points, never multipliers. Multipliers stay inside scoring code.
3. No explanatory text in game UI, no emoji, no tooltips with paragraphs. Teach by pulsing the next control.
4. Every control works by touch first, then mouse and keyboard. Use `UserInputService.PreferredInput`, not device guessing.
5. Furniture is assembled from pieces by recipe (see Load speed 2 for the part cap). Never hand-place a finished model.
6. Each mesh stays under 20,000 triangles; catalog items stay under 3,000 (see Load speed).
7. Nothing for sale helps one player win a vote.
8. No assets that are not ours or CC0. No branded or recognizable real designs.

## Load speed (phones first)

1. Each catalog item exports under 3,000 triangles. The export script fails above that.
2. Few parts per catalog item: at most 6 MeshParts (one per material), all reused from the shared piece set, plus one invisible hitbox. Pieces keep mix and match cheap, and identical meshes are drawn together. `scripts/check.sh` should fail an item above 6 (not yet enforced).
3. Furniture never runs physics, but never overlaps either:
   - Every placed item is `Anchored`, with `CanTouch` off and box or hull collision fidelity.
   - Overlap is blocked by placement, not by physics. The server checks each item's bounding box against what is already placed and rejects overlaps (rule 1 above).
   - Small decor (pots, lamps, books) snaps onto surfaces such as counter tops, shelves and tables, and is checked against other decor on that surface.
   - `CanCollide` is off on all furniture. Avatars never walk inside a house: renovating uses the dollhouse camera and voting uses a camera tour. `CanQuery` stays on so placement raycasts still hit. Revisit if a walk-in feature arrives (personal house, walk-in review).
4. One shared palette of colors and textures for all furniture, downloaded once. Items may later offer a filtered subset of it.
5. A placed house is saved as compact data (item id, position, rotation, color), never as whole models.

## Model tiers

Main session runs on Opus and plans, reviews and handles hard cross-system bugs.
Helpers have fixed models in `.claude/agents/`. Always dispatch through those agents,
never as a generic subagent, so nothing silently runs on Opus.

## Writing style

Never use em dashes in code comments, docs or UI strings.
