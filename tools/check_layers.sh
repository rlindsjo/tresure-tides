#!/usr/bin/env bash
# Layer check for Treasure Tides (see CLAUDE.md, "Code structure (hard rules)").
# Usage: tools/check_layers.sh [ROOT]     (ROOT defaults to the repo root)
# Scans ROOT/src/**. Prints "path:line: rule: text" per violation (sorted), exits 1 on any.
# Exits 2 with an error if ROOT/src or tools/node_classes.txt is missing.
#
# Rules:
#   extends           base class not RefCounted/Resource/Object or a class from src/
#   node-class        any whole-word use of a Node-derived engine class (tools/node_classes.txt,
#                     regenerate with tools/gen_node_classes.gd after a Godot upgrade)
#   forbidden-api     Input, InputMap, Time, OS., Engine., Thread, Mutex, Semaphore, WorkerThreadPool,
#                     Performance, DisplayServer (non-deterministic), scene-tree and node calls ($, get_tree,
#                     get_node, get_viewport, get_parent, add_child, queue_free), PackedScene,
#                     .instantiate, await, and string literals ending in .tscn/.scn
#   global-random     randf/randi/randf_range/randi_range/randfn/randomize (calls or bare; seed only as a call
#                     identifiers not preceded by '.'), @GlobalScope.<same>, shuffle() and pick_random()
#                     with no arguments (Array's versions; a wrapper's shuffle(items) is fine).
#                     Function definitions with these names (func randf(...)) are allowed.
#   relative-path     string literals containing "../" or starting with "./" (use res://)
#   presentation-ref  any reference to res://presentation
#   layer-dependency  an area using another area's res://src/<area>/ path or class_name
#   unknown-area      a .gd file directly in src/ or in a folder that is not a known area
#   foreign-file      anything under src/ that is not .gd, .gd.uid or .gitkeep
#
# Notes: comments (# ...) are ignored; string contents are blanked for API/identifier rules;
# triple-quoted strings are tracked across lines. `await` is banned on purpose: the tick loop
# must be synchronous. Plain `signal` declarations on RefCounted are allowed (no rule bans them).
set -euo pipefail

# ---------------------------------------------------------------------------
# ALLOWED DEPENDENCIES BETWEEN src/ AREAS  (edit here)
# Each line: area) allowed="areas it may use (besides itself)" ;;
# ---------------------------------------------------------------------------
KNOWN_AREAS="core map sim ai harbour persistence"
allowed_areas() {
  case "$1" in
    core)        echo "" ;;
    map)         echo "core" ;;
    sim)         echo "core map" ;;
    ai)          echo "core map sim" ;;
    harbour)     echo "core sim" ;;
    persistence) echo "core sim harbour" ;;       # must save harbour state (see decisions.md)
    *)           echo "$KNOWN_AREAS" ;;           # unknown area: unrestricted
  esac
}
# Base classes a src file may extend besides classes defined in src/.
ALLOWED_BASES="RefCounted Resource Object"

# ---------------------------------------------------------------------------
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
ROOT="${1:-$(cd "$SCRIPT_DIR/.." && pwd)}"
ROOT="${ROOT%/}"
SRC="$ROOT/src"
NODE_LIST="$SCRIPT_DIR/node_classes.txt"

if [ ! -d "$SRC" ]; then
  echo "error: no src/ directory under $ROOT" >&2
  exit 2
fi
if [ ! -s "$NODE_LIST" ]; then
  echo "error: $NODE_LIST missing; run: godot --headless --script tools/gen_node_classes.gd" >&2
  exit 2
fi

TMP="$(mktemp -d "${TMPDIR:-/tmp}/checklayers.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT
VIOL="$TMP/violations"
: > "$VIOL"

# word-boundary helpers (BSD grep has no \b)
pre="(^|[^A-Za-z0-9_])"
post="([^A-Za-z0-9_]|\$)"
NODE_RE="${pre}($(LC_ALL=C sort -u "$NODE_LIST" | paste -sd'|' -))${post}"
RAND_NAMES="randf|randi|randf_range|randi_range|randfn|randomize|rand_from_seed"
# `seed` is only banned as a global call: variables named seed are normal in sim code.
SEED_CALL="seed[[:space:]]*\\("

report() { # file line rule   (text comes from the original source line)
  local rel="${1#"$ROOT"/}" text
  text="$(sed -n "${2}p" "$1" | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//')"
  printf '%s:%s: %s: %s\n' "$rel" "$2" "$3" "$text" >> "$VIOL"
}

# grep_rule COPY REGEX RULE  -> report every matching line (COPY is line-aligned with ORIG)
grep_rule() {
  local l
  { grep -nE "$2" "$1" || true; } | while IFS= read -r l; do
    [ -n "$l" ] && report "$ORIG" "${l%%:*}" "$3"
  done
}

# Produces a comment-free copy of the file, one output line per input line.
# mode=code keeps string contents, mode=blank empties them. Tracks """ and ''' across lines.
STRIP_AWK='
BEGIN { tq = "" }
{ out=""; q=""; n=length($0)
  for (i=1; i<=n; i++) {
    c=substr($0,i,1)
    if (tq != "") {
      if (c == "\\") { if (mode != "blank") out=out c substr($0,i+1,1); i++; continue }
      if (substr($0,i,3) == tq) { out=out tq; i+=2; tq=""; continue }
      if (mode != "blank") out=out c
      continue
    }
    if (q != "") {
      if (c == "\\") { if (mode != "blank") out=out c substr($0,i+1,1); i++; continue }
      if (c == q) { q=""; out=out c; continue }
      if (mode != "blank") out=out c
      continue
    }
    t3=substr($0,i,3)
    if (t3 == "\"\"\"" || t3 == "\047\047\047") { tq=t3; out=out t3; i+=2; continue }
    if (c == "\"" || c == "\047") { q=c; out=out c; continue }
    if (c == "#") break
    out=out c
  }
  print out
}'

find "$SRC" -type f -name '*.gd' | LC_ALL=C sort > "$TMP/files"

area_of() { local r="${1#"$SRC"/}"; case "$r" in */*) echo "${r%%/*}" ;; *) echo "" ;; esac; }

# Pass 1: class_name -> area map, and stripped copies of every file.
: > "$TMP/classmap"
: > "$TMP/index"
idx=0
while IFS= read -r f; do
  idx=$((idx + 1))
  awk -v mode=code  "$STRIP_AWK" "$f" > "$TMP/$idx.code"
  awk -v mode=blank "$STRIP_AWK" "$f" > "$TMP/$idx.blank"
  echo "$idx $f" >> "$TMP/index"
  a="$(area_of "$f")"
  { grep -E "${pre}class_name[[:space:]]+[A-Za-z_]" "$TMP/$idx.blank" || true; } \
    | sed -E "s/.*${pre}class_name[[:space:]]+([A-Za-z_][A-Za-z0-9_]*).*/\\2/" \
    | while IFS= read -r cn; do echo "$cn $a" >> "$TMP/classmap"; done
done < "$TMP/files"

is_src_class() { grep -qE "^$1 " "$TMP/classmap"; }

# Files that are neither GDScript nor its .uid sidecars.
find "$SRC" -type f ! -name '*.gd' ! -name '*.gd.uid' ! -name '.gitkeep' ! -name '.DS_Store' | LC_ALL=C sort \
  | while IFS= read -r f; do
      printf '%s:1: foreign-file: %s\n' "${f#"$ROOT"/}" "${f##*/}" >> "$VIOL"
    done

# Pass 2: rules.
while read -r idx f; do
  ORIG="$f"
  code="$TMP/$idx.code"
  blank="$TMP/$idx.blank"
  area="$(area_of "$f")"

  # Rule: unknown area
  if [ -z "$area" ]; then
    printf '%s:1: unknown-area: file directly in src/ (must be inside one of: %s)\n' "${f#"$ROOT"/}" "$KNOWN_AREAS" >> "$VIOL"
  else
    case " $KNOWN_AREAS " in
      *" $area "*) ;;
      *) printf '%s:1: unknown-area: unknown area folder "%s" (known: %s)\n' "${f#"$ROOT"/}" "$area" "$KNOWN_AREAS" >> "$VIOL" ;;
    esac
  fi

  # Rule: extends (found in the blank copy, target read from the code copy)
  { grep -nE "${pre}extends${post}" "$blank" || true; } | while IFS= read -r l; do
    n="${l%%:*}"; t="$(sed -n "${n}p" "$code")"
    target="$(printf '%s' "$t" | sed -E 's/.*(^|[^A-Za-z0-9_])extends[[:space:]]+("[^"]*"|'"'"'[^'"'"']*'"'"'|[^[:space:]:;]+).*/\2/')"
    ok=0
    case "$target" in
      \"res://src/*|\'res://src/*) ok=1 ;;
      \"*|\'*) ok=0 ;;
      *) base="${target%%.*}"
         for b in $ALLOWED_BASES; do [ "$base" = "$b" ] && ok=1; done
         if [ $ok -eq 0 ] && is_src_class "$base"; then ok=1; fi
         if [ $ok -eq 0 ] && grep -qE "^[[:space:]]*class[[:space:]]+$base([^A-Za-z0-9_]|\$)" "$code"; then ok=1; fi ;;
    esac
    [ $ok -eq 1 ] || report "$f" "$n" "extends"
  done

  # Rule: Node-derived engine classes (strings blanked)
  grep_rule "$blank" "$NODE_RE" node-class

  # Rule: forbidden APIs (strings blanked)
  grep_rule "$blank" "${pre}(Input|InputMap|Time)${post}" forbidden-api
  grep_rule "$blank" "${pre}(Thread|Mutex|Semaphore|WorkerThreadPool|Performance|DisplayServer)${post}" forbidden-api
  grep_rule "$blank" "${pre}InputEvent" forbidden-api
  grep_rule "$blank" "${pre}(OS|Engine)[[:space:]]*\\." forbidden-api
  grep_rule "$blank" "${pre}(get_tree|get_node|get_viewport|get_parent|add_child|queue_free)[[:space:]]*\\(" forbidden-api
  grep_rule "$blank" "\\\$[A-Za-z_%\"']" forbidden-api
  grep_rule "$blank" "${pre}PackedScene${post}" forbidden-api
  grep_rule "$blank" "\\.instantiate[[:space:]]*\\(" forbidden-api
  grep_rule "$blank" "${pre}await${post}" forbidden-api
  # scene paths anywhere (string literal ending in .tscn/.scn; needs the string-keeping copy)
  grep_rule "$code" "\\.(tscn|scn)[\"']" forbidden-api

  # Rule: relative paths (string-keeping copy)
  grep_rule "$code" "[\"'][^\"']*\\.\\./|[\"']\\./" relative-path

  # Rule: global random (names not preceded by '.', calls or bare identifiers).
  # Definitions like `func randf()` are blanked out of a line-aligned copy first.
  nodef="$TMP/$idx.nodef"
  sed -E "s/^([[:space:]]*(static[[:space:]]+)?func[[:space:]]+)($RAND_NAMES|seed|shuffle|pick_random)([[:space:]]*\\()/\\1_def\\4/" "$blank" > "$nodef"
  grep_rule "$nodef" "(^|[^A-Za-z0-9_.])($RAND_NAMES)${post}" global-random
  grep_rule "$nodef" "@GlobalScope[[:space:]]*\\.[[:space:]]*($RAND_NAMES)${post}" global-random
  grep_rule "$nodef" "(^|[^A-Za-z0-9_.])${SEED_CALL}" global-random
  grep_rule "$nodef" "@GlobalScope[[:space:]]*\\.[[:space:]]*${SEED_CALL}" global-random
  grep_rule "$nodef" "${pre}(shuffle|pick_random)[[:space:]]*\\([[:space:]]*\\)" global-random

  # Rule: presentation reference
  grep_rule "$code" "res://presentation" presentation-ref

  # Rule: one-way dependencies between areas
  allowed=" $(allowed_areas "$area") "
  case " $KNOWN_AREAS " in *" $area "*)
    for b in $KNOWN_AREAS; do
      [ "$b" = "$area" ] && continue
      case "$allowed" in *" $b "*) continue ;; esac
      grep_rule "$code" "res://src/$b/" layer-dependency
      names="$(awk -v b="$b" '$2 == b { printf "%s%s", (s++ ? "|" : ""), $1 }' "$TMP/classmap")"
      if [ -n "$names" ]; then
        grep_rule "$blank" "${pre}($names)${post}" layer-dependency
      fi
    done ;;
  esac
done < "$TMP/index"

if [ -s "$VIOL" ]; then
  LC_ALL=C sort -t: -k1,1 -k2,2n "$VIOL" | uniq
  count="$(sort -u "$VIOL" | wc -l | tr -d ' ')"
  echo "Layer check FAILED: $count violation(s)"
  exit 1
fi
echo "Layer check passed"
