#!/usr/bin/env bash
# Makes Blender scripts runnable: nothing to do when `blender` is on PATH, otherwise installs the
# bpy module (Blender 5.0.1) into .cache/bpyenv with uv. Safe to run again.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.local/bin:$PATH"

if command -v blender >/dev/null 2>&1; then
	echo "blender found on PATH, nothing to set up"
	exit 0
fi
if [ -x .cache/bpyenv/bin/python ] && .cache/bpyenv/bin/python -c "import bpy" >/dev/null 2>&1; then
	echo "bpy already installed in .cache/bpyenv"
	exit 0
fi
uv venv -p 3.11 .cache/bpyenv
uv pip install --python .cache/bpyenv/bin/python bpy==5.0.1
# Workbench renders (art/cabinet/preview.py) also need libegl1 on Linux; Cycles does not.
