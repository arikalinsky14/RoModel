# Phase 4 task 1: Cloud Blender and art checks

Done. Changes:
- `scripts/setup_blender.sh`: idempotent; no-op if `blender` is on PATH or bpy already imports, else `uv venv -p 3.11 .cache/bpyenv` and `uv pip install bpy==5.0.1` (installed from PyPI through the proxy here).
- `scripts/blender.sh`: execs real `blender "$@"` if present; else strips `--background`, runs `.cache/bpyenv/bin/python` (or `Scripts/python.exe` for Windows) on the `--python` script with the rest of the args. The art scripts already read args after `--`, so only their usage docstrings changed.
- `scripts/check.sh`: triangle step goes through `scripts/blender.sh`.
- `tests/shared/PartCap.spec.luau`: fails with the item id if an item has more than 6 parts. Chosen over a check.sh step because it runs in "unit tests" for free and needs no extra Lune glue. Count is `#item.parts` because Assembler makes exactly one instance per recipe part (flaw Parts are a separate cap of 2).

Results (cloud): pieces.py re-export works; mesh triangle counts identical to the committed FBX; files differ only in metadata (sizes differ by a few bytes), so re-exports were NOT committed (reverted). Item totals: 816, 1260, 704, 1100. `SELENE_CONFIG=.cache/selene-cloud.toml bash scripts/check.sh --fix` passes all steps with art included.

Preview: Workbench (the script's default; its "eevee" arg also falls to Workbench) needs `libegl1` (apt) on Linux; after installing it, renders fine (EGL_BAD_MATCH warnings are harmless). Cycles CPU works with no extra libs. Note for the cloud setup: `apt-get install -y libegl1` if Workbench is wanted.

Untouched: docs/plans/phase4.ledger.md was already modified before this task and is not in the commit.
