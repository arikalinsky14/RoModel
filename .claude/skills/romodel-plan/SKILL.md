---
name: romodel-plan
description: Use when turning a RoModel roadmap phase or feature into task briefs before building. Writes docs/plans/<phase>.md with small, tiered tasks. Adapted from Superpowers writing-plans.
---

# Plan a RoModel phase

Run this in the main Opus session. The plan is what lets cheaper models succeed, so spend effort here.

## Before writing

1. Read `CLAUDE.md`, the phase's lines from the roadmap, and the design doc sections it touches.
2. List the open design questions. If any would change what gets built, ask Ari before writing tasks. Small ones: pick an answer and note it in the plan.
3. Write the small decisions you made as a numbered list in the plan, so reviewers can check code against them and you can amend one by number.
4. Define the shared contracts first: types in `src/shared/`, remote event names and payloads, data store keys. These go in task 1 so later tasks build on fixed interfaces. Fix the require convention too: Rojo puts `src/server`, `src/client` and `src/shared` in different services, so pure (Lune-testable) modules go in `src/shared` and use relative string requires, while server and client scripts reach shared modules by instance path.
5. Every brief that takes values from a remote says "reject wrong types, NaN and inf; test it".
6. Any brief that turns on or relies on streaming lists which instances must be persistent for whom.
7. Client contracts name the ray call: `Camera:ScreenPointToRay` for `InputObject` positions.
8. If the phase adds a HUD or controller mode, write one table of every transition between modes and have each brief that touches a mode keep it.

## Each task brief

Write tasks small enough for one implementer session (roughly under 200 lines of change). Each brief has:

- **Number and title**
- **Owner agent:** `luau-implementer`, `asset-builder`, or `main` (Opus does it itself only for cross-system wiring or a hard bug).
- **Review tier:** `reviewer` (Opus) for anything touching server authority, remotes, saving, or scoring. `sonnet-review` for UI layout, data entry and isolated client code.
- **Goal:** one or two sentences.
- **Files:** exact paths to create or edit.
- **Interfaces it must use:** types and remotes from earlier tasks, quoted.
- **Done when:** concrete checks. A test command (pure modules: `lune run tests/<Module>.spec.luau`), an expected output, or "Ari confirms in Studio" for feel. Always also `bash scripts/check.sh` passes.
- **Tests must cover:** the cases to pin, including any worked example from the design doc, edge values at every threshold, and each decision the plan made.
- **Report path:** `docs/plans/reports/<phase>-<n>.md`.

## Ordering

- Contracts first, then server logic with tests, then client and UI, then art.
- Mark any task that needs Ari (Studio import, device test) as `needs-ari` so the build loop pauses there.
- Put a playtest checkpoint at the end of the phase with the gate question from the roadmap.

## Output

Save to `docs/plans/<phase>.md`, then summarize for Ari in five lines or fewer: task count, which need Ari, which are Opus-reviewed, and any assumptions you made.
