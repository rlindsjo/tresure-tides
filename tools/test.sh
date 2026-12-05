#!/usr/bin/env bash
# Runs every check: layer check (plus its self-test), re-import, script
# parse-check of src/ and presentation/, then all GUT tests headless.
# Env: GODOT=/path/to/godot overrides the Godot binary.
set -euo pipefail

cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"

if ! command -v "$GODOT" >/dev/null 2>&1; then
    echo "ERROR: Godot binary '$GODOT' not found. Install Godot 4 or set GODOT=/path/to/godot." >&2
    exit 1
fi

step=""
fail() {
    echo "FAILED: $step" >&2
    exit 1
}

step="layer check (tools/check_layers.sh)"
echo "== $step"
if [ -f tools/test_check_layers.sh ]; then
    bash tools/test_check_layers.sh || fail
fi
bash tools/check_layers.sh || fail

step="import (godot --import)"
echo "== $step"
import_dir="$(mktemp -d "${TMPDIR:-/tmp}/import.XXXXXX")"
if ! "$GODOT" --headless --path . --import >"$import_dir/import.log" 2>&1; then
    tail -n 40 "$import_dir/import.log" >&2
    rm -rf "$import_dir"
    fail
fi
rm -rf "$import_dir"

step="script parse check (tools/check_scripts.gd)"
echo "== $step"
check_log="$(mktemp "${TMPDIR:-/tmp}/scripts.XXXXXX")"
status=0
"$GODOT" --headless --path . --script tools/check_scripts.gd >"$check_log" 2>&1 || status=$?
cat "$check_log"
if [ "$status" -ne 0 ] || grep -qE "SCRIPT ERROR|Parse Error|Failed to load script|Failed to compile" "$check_log"; then
    rm -f "$check_log"
    fail
fi
rm -f "$check_log"

step="GUT unit tests"
echo "== $step"
log="$(mktemp "${TMPDIR:-/tmp}/gut.XXXXXX")"
trap 'rm -f "$log"' EXIT
status=0
"$GODOT" --headless --path . -s addons/gut/gut_cmdln.gd -gexit 2>&1 | tee "$log" || status=$?
[ "$status" -eq 0 ] || fail
# Parse errors can make GUT skip a file without failing; treat them as failures.
if grep -qE "SCRIPT ERROR|Parse Error|Failed to load script|Failed to compile" "$log"; then
    echo "Script errors detected in test output." >&2
    fail
fi
# Leaks (reference cycles, orphaned objects) show up only at engine exit.
if grep -E "resources still in use at exit|ObjectDB instances (were )?leaked" "$log"; then
    echo "Leak detected at exit (see lines above)." >&2
    fail
fi
# Guard against zero tests running.
if ! grep -qE "Passing Tests +[1-9]" "$log"; then
    echo "No passing tests reported." >&2
    fail
fi

echo "ALL CHECKS PASSED"
