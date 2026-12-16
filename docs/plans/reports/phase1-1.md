# Phase 1, task 1: Shared contracts

Status: done.

Files: src/shared/Units.luau, src/shared/Types.luau, src/shared/Remotes.luau, tests/shared/Units.spec.luau.

- Units: constants and toStuds/toMeters exactly as quoted.
- Types: all contract types verbatim, `return {}` at the end.
- Remotes: exports `Remotes` type (5 RemoteFunctions, 2 RemoteEvents). `setupServer` reuses existing folder and instances, so a second call returns the same ones. `get` uses WaitForChild with a 10 s timeout and errors with a clear message naming the missing folder or remote.
- Tests: Units spec covers toStuds(0.28) == 1 and round trips. Remotes is not unit-tested (Roblox globals).
- scripts/check.sh --fix: ALL CHECKS PASSED.

Concerns: none. Remotes.get/setupServer are untested outside Studio.

## Review fixes

- Remotes.get uses one 10 s deadline for the whole call.
- Types.luau has the contract comments back; added "no_plot" to Reason.
- Remotes checks instance classes; setupServer builds its table from the instances without WaitForChild.
- Units spec asserts toStuds(0.28) == 1 exactly.
