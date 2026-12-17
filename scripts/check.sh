#!/usr/bin/env bash
# RoModel mechanical checks: format, lint, types, Rojo build, unit tests (incl. part caps), engine test build, triangle counts.
# Usage: bash scripts/check.sh            (everything; art counts run when art/out has FBX files)
#        bash scripts/check.sh --fix      (reformat with StyLua first)
# Exit code is non-zero if any check fails. Works in Git Bash on Windows and in Linux or macOS shells.
#
# Optional env vars:
#   SELENE_CONFIG  path to another selene config (for machines that cannot
#                  download the Roblox std, use one with std = "luau")
#   SKIP_ART=1     skip the triangle count check
set -uo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.rokit/bin:$HOME/.local/bin:$PATH"

fail=0
step() {
	local name=$1
	shift
	local out code
	out=$("$@" 2>&1)
	code=$?
	if [ $code -eq 0 ]; then
		echo "PASS  $name"
	else
		echo "FAIL  $name"
		echo "$out" | head -30 | sed 's/^/      /'
		fail=1
	fi
}

mkdir -p .cache
defs=.cache/globalTypes.d.luau
if [ ! -s "$defs" ]; then
	curl -sSfL -o "$defs" https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/1.71.0/scripts/globalTypes.d.luau
fi

lua_dirs=(src tests scripts/engine)
[ -d art/tools ] && ls art/tools/*.luau >/dev/null 2>&1 && lua_dirs+=(art/tools)

if [ "${1:-}" = "--fix" ]; then
	stylua "${lua_dirs[@]}"
fi

step "stylua" stylua --check "${lua_dirs[@]}"
if [ -n "${SELENE_CONFIG:-}" ]; then
	step "selene" selene --config "$SELENE_CONFIG" "${lua_dirs[@]}"
else
	step "selene" selene "${lua_dirs[@]}"
fi
step "rojo sourcemap" rojo sourcemap default.project.json -o sourcemap.json
# Packages/ is vendored (wally install only to upgrade). It stays in the sourcemap so React types
# resolve, but is excluded from diagnostics.
step "luau-lsp analyze" luau-lsp analyze --platform=roblox --definitions="$defs" --sourcemap=sourcemap.json --ignore="Packages/**" --ignore="**/Packages/**" src
step "rojo build" rojo build default.project.json -o .cache/romodel.rbxl
step "unit tests" lune run tests/run

# In-engine specs (tests/engine) only run on Roblox servers: python3 scripts/engine_test.py.
# Here they are only built and type-checked, which needs no network or API key.
py=$(command -v python3 || command -v python || true)
# The Windows Store "python" stub exists but cannot run scripts; skip when Python is missing.
[ -n "$py" ] && ! "$py" -c "import sys; sys.exit(sys.version_info < (3, 9))" 2>/dev/null && py=""
if [ -n "$py" ] && [ -d tests/engine ]; then
	step "engine place build" "$py" scripts/engine_test.py --dry-run
	step "engine specs analyze" luau-lsp analyze --platform=roblox --definitions="$defs" --sourcemap=.cache/engine.sourcemap.json tests/engine scripts/engine/task.luau
fi

if [ "${SKIP_ART:-0}" != "1" ] && ls art/out/*/*.fbx >/dev/null 2>&1; then
	# Real Blender if on PATH, else the bpy module (bash scripts/setup_blender.sh)
	step "triangle counts" bash scripts/blender.sh --background --python art/tools/tricount.py -- art/out
fi

if [ $fail -eq 0 ]; then
	echo "ALL CHECKS PASSED"
else
	echo "CHECKS FAILED"
fi
exit $fail
