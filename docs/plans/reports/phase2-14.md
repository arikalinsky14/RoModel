# Task 14: Icons and UI store

Status: done. check.sh: ALL CHECKS PASSED.

## Changes
- `src/shared/ui/Store.luau` (new, pure): `Store.new(initial)` with get, set(patch), subscribe; `Store.shallowEqual`; `Store.CLEAR` sentinel to unset an optional field (a nil patch value is ignored).
- `tests/shared/Store.spec.luau` (new): get/set merge, subscribe/unsubscribe, no-op set, CLEAR, shallowEqual.
- `src/client/ui/UiStore.luau` (new): the single instance, `UiState` type per the brief.
- `src/client/ui/react/useUi.luau` (new): selector hook, shallow compare, no React.Element types.
- `src/client/ui/Icons.luau`: added sponge, roller, sander, cabinetDoor, crate, sledgehammer, revert, clipboard, clock, good, worn, damaged, broken, door, counter, floor, room (same Frame and UIStroke style, Theme.iconStroke). `Icons.story(parent)` draws all icons in a grid; returns nil unless RunService:IsStudio() and Workspace attribute `IconStory` is true (off by default).
- `src/client/Main.client.luau`: keeps the Mount handle (`_reactHandle`), wraps `hud.setMode` to mirror mode into the store, feeds snapshots (locked snapshot sets mode locked and clears target, preview, ghostCost; unlock returns to idle), reads `RenovateEndsAt` into `endsAt` and follows its change signal, calls `Icons.story`.

## Notes
- Store logic lives in src/shared/ui so Lune can test it; UiStore.luau only instantiates it.
- `previewing` mode and target/preview/ghostCost/reportOpen/info are in the type but nothing sets them yet; later tasks do. Hud.Mode still lacks previewing/locked, so those go straight to the store.
- Studio icon screenshot not taken (no Studio MCP); collect for task 22 by setting Workspace attribute IconStory = true.
- useUi untested under Lune (needs React); only the store is.

## Round 1
- Store.get() state is now frozen (shallow) at new and on every set; spec added that writing to get() errors.
