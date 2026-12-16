# Task 26: belt press handlers use the React event signature

Status: code done, Studio recheck still needed.

## Cause
React event handlers receive `(rbx, input)`. The belt handlers took `(input)`, so `input` was the
TextButton and every press threw on `UserInputType`.

## Changes
`src/client/ui/react/ToolBelt.luau` only:
- `onInputBegan`, `onInputEnded`, `onInputChanged` prop types are now `(_rbx, input)`.
- The Rotate and tier (including Remove) handlers, and `onLockMove`, take `(_rbx, input)`.
- No other `React.Event.Input*` handler exists in `src/client/ui/react/`. `Activated`,
  `MouseEnter` and `MouseLeave` handlers ignore their arguments, so they were already fine.

No new test: the code needs Roblox UI objects, so Lune cannot cover it.

## Long-press path (read, not run)
1. Touch `InputBegan` calls `onLockPress`, which starts the 0.4 s timer for a locked button.
2. A move of more than 10 px cancels it.
3. The timer calls `showLockInfo`, which sets `UiStore.info = { kind = "lock", tier, cond }`.
4. `InfoCard.Card` (mounted in `Main.client`) renders the `lock` kind.
5. Release clears it, and the `lockHeld` flag swallows the tap that follows.

Nothing on the touch path clears the card early: the belt press is `processed`, so the world
input router ignores it, and hover polling only runs for keyboard and mouse.

## Checks
`bash scripts/check.sh --fix`: all passed.

## Not verified / noticed
- Studio recheck: no errors on tap or hold, and holding a locked button shows its card. Also
  check that press and hold on Rotate repeats (it never ran before this fix).
- Possible mouse-only issue, not changed (`Main.client.luau` is outside this task): if a world
  hover card is up (`infoSource == "hover"`) and the cursor reaches a locked belt button within
  0.3 s, the hover timeout can clear the lock card that was just shown.
