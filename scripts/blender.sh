#!/usr/bin/env bash
# Same interface as: blender --background --python X -- args
# Uses real Blender when it is on PATH, otherwise the bpy module from scripts/setup_blender.sh.
# Scripts read their own args after "--" in sys.argv, which is identical in both modes.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$HOME/.local/bin:$PATH"

if command -v blender >/dev/null 2>&1; then
	exec blender "$@"
fi

# Drop Blender-only flags; keep the script path and everything after it.
script=""
while [ $# -gt 0 ]; do
	case "$1" in
	--background | -b) shift ;;
	--python | -P)
		script=$2
		shift 2
		break
		;;
	*) shift ;;
	esac
done
if [ -z "$script" ]; then
	echo "usage: blender.sh --background --python script.py -- args" >&2
	exit 2
fi
py="$root/.cache/bpyenv/bin/python"
if [ ! -x "$py" ]; then
	py="$root/.cache/bpyenv/Scripts/python.exe"
fi
if [ ! -x "$py" ]; then
	echo "no blender and no bpy env: run bash scripts/setup_blender.sh" >&2
	exit 1
fi
exec "$py" "$script" "$@"
