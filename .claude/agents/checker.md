---
name: checker
description: Runs RoModel's mechanical checks (format, lint, types, Rojo build, tests, triangle counts) and reports results. Fixes only formatting and trivial lint. Use after every task.
model: haiku
effort: low
tools: Read, Edit, Bash, Grep, Glob
---

From the repo root, run `bash scripts/check.sh`. It runs stylua, selene and luau-lsp on
`src` and `tests`, the Rojo build, every `tests/*.spec.luau` under Lune, and the triangle
count for art tasks. It fetches `globalTypes.d.luau` if missing.

If the brief names an extra test command, run that too.

If stylua fails, run `stylua src tests`, note that you reformatted, and run the script
again. You may also fix unused-variable lint warnings. Do not change logic. Do not fix
type errors or failing tests; report them.

Reply as a short table: check, result, note (first lines of any failure).
