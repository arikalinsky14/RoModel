# Phase 2, task 29: paint flaw marks follow the cutaway

## What changed

- `Cutaway.luau`: every `Flaw` child of a wall's `Full` now gets that wall's cutaway alpha.
  - `apply` writes it on each fade step and snap.
  - A `ChildAdded` hook on `Full` covers marks created or recreated by a repaint or undo.
  - `stop` resets the marks along with the walls.
- `RenovateController.luau`: its preview hiding writes the same property, so it now also sets a
  client-only `PreviewHidden` attribute on each mark it hides, and clears it on unhide. Cutaway
  keeps a mark with that attribute hidden, and reapplies the wall's current alpha when it is
  cleared (the saved previous value can be stale if the camera turned during the preview).

## Test results

`bash scripts/check.sh --fix`: all checks passed (stylua, selene, sourcemap, luau-lsp, rojo
build, unit tests, triangle counts). No new spec: the change only touches Roblox instances and
the brief lists no testable pure behavior.

## Not verified

- The Studio recheck (no mark above a cut wall, mark visible when the wall is up) was not run.
- The preview's own marks (the `RenovateMarks` folder under the camera) are not children of
  `Full` and do not follow the cutaway. Previewing a paint change on a cut wall should therefore
  still show a floating mark until cancel or confirm. This is from reading the code and is
  outside this task's change.

## Round 2

- `Cutaway.luau`: each mark's attribute connection is now kept per wall and disconnected when the
  mark leaves its `Full` (`ChildRemoved`), as well as on `stop`.
- `RenovateController.luau`: the preview marks under the camera now copy their wall's `Full`
  cutaway alpha every frame, from creation until the marks are cleared. This closes the preview
  gap listed under "Not verified" above.
- `bash scripts/check.sh --fix`: all checks passed.
- The Studio recheck is still not run, including a paint preview on a cut wall.
