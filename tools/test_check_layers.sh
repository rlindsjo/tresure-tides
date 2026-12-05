#!/usr/bin/env bash
# Self-test for tools/check_layers.sh.
#  1. Fixture roots in tests/layer_check/<name>/ each have expected_exit (exit code) and,
#     when the run prints violations or "passed", expected_output (exact, diffed).
#  2. A generated test builds a tiny root for every (from,to) pair of areas and checks the
#     dependency rule against the table below.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
CHECK="$HERE/check_layers.sh"
FIX="$HERE/../tests/layer_check"
WORK="$(mktemp -d "${TMPDIR:-/tmp}/checklayers_selftest.XXXXXX")"
trap 'rm -rf "$WORK"' EXIT
fails=0

# exact_case NAME: exit code and full output must equal the fixture's expected files.
exact_case() {
  local name="$1" rc=0 want ok=1
  "$CHECK" "$FIX/$name" > "$WORK/out" 2>&1 || rc=$?
  want="$(tr -d ' \n' < "$FIX/$name/expected_exit")"
  [ "$rc" = "$want" ] || { ok=0; echo "    exit code $rc, wanted $want"; }
  if [ -f "$FIX/$name/expected_output" ]; then
    diff "$FIX/$name/expected_output" "$WORK/out" > "$WORK/diff" || { ok=0; sed 's/^/    diff: /' "$WORK/diff"; }
  fi
  if [ $ok -eq 1 ]; then echo "PASS $name"; else echo "FAIL $name"; fails=$((fails + 1)); fi
}

# error_case NAME_OR_PATH WANT_EXIT PATTERN: missing src/ or bad ROOT.
error_case() {
  local label="$1" path="$2" rc=0 ok=1
  "$CHECK" "$path" > "$WORK/out" 2>&1 || rc=$?
  [ "$rc" -eq 2 ] || { ok=0; echo "    exit code $rc, wanted 2"; }
  grep -q '^error: ' "$WORK/out" || { ok=0; echo "    missing 'error:' message"; }
  if [ $ok -eq 1 ]; then echo "PASS $label"; else echo "FAIL $label"; fails=$((fails + 1)); fi
}

for d in "$FIX"/*/; do
  name="$(basename "$d")"
  [ "$name" = no_src ] && continue
  exact_case "$name"
done
# .DS_Store files under src/ must not count as foreign files (gitignored, so built here).
cp -R "$FIX/clean" "$WORK/clean_ds"
touch "$WORK/clean_ds/src/core/.DS_Store"
rc=0
"$CHECK" "$WORK/clean_ds" > "$WORK/out" 2>&1 || rc=$?
if [ "$rc" -eq 0 ]; then echo "PASS ds_store_ignored"; else echo "FAIL ds_store_ignored"; cat "$WORK/out"; fails=$((fails + 1)); fi
error_case no_src "$FIX/no_src"
error_case nonexistent_root "$FIX/nonexistent_root"

# --- generated pair-by-pair dependency test ---------------------------------
# Owner's rules (independent copy of the table in check_layers.sh):
pair_allowed() { # from to -> 0 if allowed
  case "$1>$2" in
    map\>core|sim\>core|sim\>map|ai\>core|ai\>map|ai\>sim) return 0 ;;
    harbour\>core|harbour\>sim) return 0 ;;
    persistence\>core|persistence\>sim|persistence\>harbour) return 0 ;;
    *) return 1 ;;
  esac
}
AREAS="core map sim ai harbour persistence"
pair_fails=0
pairs=0
for from in $AREAS; do
  for to in $AREAS; do
    [ "$from" = "$to" ] && continue
    pairs=$((pairs + 1))
    for mode in class path; do
      root="$WORK/pair_${from}_${to}_$mode"
      mkdir -p "$root/src/$from" "$root/src/$to"
      printf 'class_name PairTarget\nextends RefCounted\n' > "$root/src/$to/target.gd"
      if [ $mode = class ]; then
        printf 'extends RefCounted\nvar t: PairTarget\n' > "$root/src/$from/user.gd"
      else
        printf 'extends RefCounted\nconst T = preload("res://src/%s/target.gd")\n' "$to" > "$root/src/$from/user.gd"
      fi
      rc=0
      "$CHECK" "$root" > "$WORK/out" 2>&1 || rc=$?
      if pair_allowed "$from" "$to"; then want=0; else want=1; fi
      if [ "$rc" -ne "$want" ]; then
        echo "FAIL pair $from -> $to ($mode): exit $rc, wanted $want"
        pair_fails=$((pair_fails + 1))
      fi
    done
  done
done
if [ $pair_fails -eq 0 ]; then echo "PASS all $pairs area pairs (class and path references)"; else fails=$((fails + pair_fails)); fi

if [ $fails -gt 0 ]; then echo "$fails case(s) FAILED"; exit 1; fi
echo "All layer-check self-tests passed"
