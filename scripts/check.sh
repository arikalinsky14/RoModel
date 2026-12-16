#!/usr/bin/env bash
# RoModel mechanical checks. Run from anywhere: bash scripts/check.sh
# Works in Git Bash on Windows and in Linux or macOS shells.
# Prints one PASS or FAIL line per check, with the first 20 lines of any failure.
# Exit code is the number of failed checks (0 means all passed).
#
# Optional env vars:
#   SELENE_CONFIG  path to another selene config (for machines that cannot
#                  download the Roblox std, use one with std = "luau")
#   SKIP_ART=1     skip the triangle count check

set -u
cd "$(dirname "$0")/.." || exit 1

failed=0
out="$(mktemp)"

run() {
	local name="$1"
	shift
	if "$@" >"$out" 2>&1; then
		echo "PASS  $name"
	else
		echo "FAIL  $name"
		head -n 20 "$out" | sed 's/^/      /'
		failed=$((failed + 1))
	fi
}

# luau-lsp needs Roblox type definitions. They are gitignored and fetched once per machine.
if [ ! -f globalTypes.d.luau ]; then
	echo "Fetching globalTypes.d.luau"
	curl -sSfL -o globalTypes.d.luau \
		https://raw.githubusercontent.com/JohnnyMorganz/luau-lsp/main/scripts/globalTypes.d.luau ||
		echo "WARN  could not fetch globalTypes.d.luau; type check will fail"
fi

paths=(src)
[ -d tests ] && paths+=(tests)

run "stylua" stylua --check "${paths[@]}"
if [ -n "${SELENE_CONFIG:-}" ]; then
	run "selene" selene --config "$SELENE_CONFIG" "${paths[@]}"
else
	run "selene" selene "${paths[@]}"
fi
run "luau-lsp" luau-lsp analyze --definitions=globalTypes.d.luau "${paths[@]}"
run "rojo build" rojo build -o "${TMPDIR:-/tmp}/romodel-check.rbxl"

shopt -s nullglob
specs=(tests/*.spec.luau)
if [ ${#specs[@]} -eq 0 ]; then
	echo "SKIP  tests (none found)"
fi
for spec in "${specs[@]}"; do
	run "test $spec" lune run "$spec"
done

if [ "${SKIP_ART:-0}" != "1" ] && [ -f art/tools/tricount.py ] && [ -d art/out ]; then
	run "triangle count" blender --background --python art/tools/tricount.py -- art/out
fi

rm -f "$out"
exit "$failed"
