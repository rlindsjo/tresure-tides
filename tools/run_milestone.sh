#!/usr/bin/env bash
# Auto-loop: one fresh headless `claude -p` session per task row in docs/status.md.
# Usage: tools/run_milestone.sh [--max-rounds N] [--dry-run]
# Env: CLAUDE (default claude), LOOP_MODEL (default sonnet; retry rounds use opus), GODOT (used by test.sh), LOOP_LOG_DIR, LOOP_BUDGET_USD.
# Exit codes: 0 tasks done, 1 usage/internal, 2 needs owner, 3 repo not clean main,
#             4 tests red, 5 a task failed, 6 max rounds reached.
set -u
cd "$(dirname "$0")/.." || exit 1

CLAUDE_BIN="${CLAUDE:-claude}"
LOGDIR="${LOOP_LOG_DIR:-${TMPDIR:-/tmp}/tt-loop}"
STATUS=docs/status.md
LOOPLOG=docs/loop-log.md
MAX_ROUNDS=20
TEST_CMD="${TEST_CMD:-timeout 900 tools/test.sh}"
DRY=0

while [ $# -gt 0 ]; do
  case "$1" in
    --max-rounds) MAX_ROUNDS="${2:-}"; shift 2
      case "$MAX_ROUNDS" in ''|*[!0-9]*) echo "--max-rounds needs a number"; echo "LOOP_EXIT: 1 bad --max-rounds"; exit 1 ;; esac ;;
    --dry-run) DRY=1; shift ;;
    *) echo "usage: $0 [--max-rounds N] [--dry-run]"; echo "LOOP_EXIT: 1 bad arguments"; exit 1 ;;
  esac
done
mkdir -p "$LOGDIR"

PROMPT="You are a loop orchestrator round for Treasure Tides. Read CLAUDE.md (Loop rules) and docs/status.md. Do exactly one task: the first row in the Tasks table in state retry or todo. Follow the Loop rules, then end your final message with one line \`LOOP_RESULT: done|failed|needs_owner\`."

finish() { echo "LOOP_EXIT: $1 $2"; exit "$1"; }

# Rows of the Tasks (loop) table: lines starting with '|' inside that section, header excluded.
task_rows() {
  awk '/^## /{s=($0 ~ /^## Tasks \(loop\)/)} s && /^\|/' "$STATUS" |
    awk -F'|' '{id=$2; gsub(/^ +| +$/,"",id); if (id!="id" && id !~ /^-+$/ && id !~ /^:?-+:?$/) print}'
}
# field N (1=id, 2=state ...) of the row with the given id
row_field() { task_rows | awk -F'|' -v id="$1" -v n="$(( $2 + 2 ))" '{k=$2; gsub(/^ +| +$/,"",k); if (k==id){v=$n; gsub(/^ +| +$/,"",v); print v; exit}}'; }
next_task() { task_rows | awk -F'|' '{s=$3; gsub(/ /,"",s); if (s=="todo"||s=="retry"||s=="doing"){id=$2; gsub(/^ +| +$/,"",id); print id; exit}}'; }
any_failed() { task_rows | awk -F'|' '{s=$3; gsub(/ /,"",s); if (s=="failed") f=1} END{exit !f}'; }
set_state() { # id state
  awk -F'|' -v OFS='|' -v id="$1" -v st="$2" '{k=$2; gsub(/^ +| +$/,"",k); if ($0 ~ /^\|/ && k==id) $3=" " st " "; print}' "$STATUS" > "$STATUS.tmp" && mv "$STATUS.tmp" "$STATUS"
}
on_clean_main() { [ "$(git rev-parse --abbrev-ref HEAD)" = main ] && [ -z "$(git status --porcelain)" ]; }

run_args=(-p "$PROMPT" --output-format json --permission-mode acceptEdits)
[ -n "${LOOP_BUDGET_USD:-}" ] && run_args+=(--max-budget-usd "$LOOP_BUDGET_USD")

if [ "$DRY" = 1 ]; then
  t="$(next_task)"
  echo "next task: ${t:-<none>}"
  printf 'command: %q' "$CLAUDE_BIN"; printf ' %q' "${run_args[@]}"; echo
  exit 0
fi

round=0
while :; do
  on_clean_main || { git status --short | head; finish 3 "not on clean main before round"; }
  if line="$(grep -m1 '^NEEDS_OWNER:' "$STATUS")"; then echo "$line"; finish 2 "needs owner"; fi
  any_failed && finish 5 "a task is marked failed"
  task="$(next_task)"
  [ -z "$task" ] && finish 0 "milestone tasks done"
  [ "$round" -ge "$MAX_ROUNDS" ] && finish 6 "max rounds ($MAX_ROUNDS) reached"
  round=$((round + 1))
  prior="$(row_field "$task" 1)"
  [ "$prior" = doing ] && prior=retry   # a leftover doing row counts as a retry
  out="$LOGDIR/round-$round.json"
  model="${LOOP_MODEL:-sonnet}"; [ "$prior" = retry ] && model=opus   # a retried task gets the stronger orchestrator
  echo "round $round: $task ($prior, $model) started $(date +%H:%M:%S)"
  "$CLAUDE_BIN" "${run_args[@]}" --model "$model" > "$out" 2> "$LOGDIR/round-$round.err"
  rc=$?

  if ! on_clean_main; then
    echo "state after round $round: branch $(git rev-parse --abbrev-ref HEAD)"; git status --short | head
    finish 3 "repo not on clean main after round $round (task $task)"
  fi

  result_text="$(jq -r '.result // empty' "$out" 2>/dev/null)"
  result="$(printf '%s\n' "$result_text" | grep -E '^LOOP_RESULT: (done|failed|needs_owner)$' | tail -1 | sed 's/.*: //')"
  case "$result" in done|failed|needs_owner) ;; *) result=failed; echo "round $round: missing or garbled LOOP_RESULT (claude exit $rc)" ;; esac
  cost="$(jq -r '.total_cost_usd // 0' "$out" 2>/dev/null || echo 0)"
  tokens="$(jq -r '.usage // {} | "\(.input_tokens // 0)/\(.output_tokens // 0)/\(.cache_read_input_tokens // 0)/\(.cache_creation_input_tokens // 0)"' "$out" 2>/dev/null || echo 0/0/0/0)"
  turns="$(jq -r '.num_turns // 0' "$out" 2>/dev/null || echo 0)"
  mins="$(jq -r '((.duration_ms // 0) / 60000 * 10 | floor) / 10' "$out" 2>/dev/null || echo 0)"

  # Claimed done but the row says otherwise: failed.
  if [ "$result" = done ] && [ "$(row_field "$task" 1)" != done ]; then
    echo "round $round: result done but row $task is not done"; result=failed
  fi
  # needs_owner: put the row back to todo so it is retried after the owner answers.
  if [ "$result" = needs_owner ] && [ "$(row_field "$task" 1)" != done ]; then set_state "$task" todo; fi

  # A failed round the session did not mark: retry once, then failed.
  if [ "$result" = failed ]; then
    cur="$(row_field "$task" 1)"
    if [ "$prior" = retry ]; then new=failed; else new=retry; fi
    case "$cur" in doing|todo|retry) set_state "$task" "$new" ;; esac
  fi

  if [ ! -f "$LOOPLOG" ]; then
    printf '# Loop log\n\nOne row per headless round of `tools/run_milestone.sh`. Tokens: input/output/cache-read/cache-creation.\n\n| date | task | result | cost USD | tokens (in/out/cache read/cache write) | turns | minutes |\n|---|---|---|---|---|---|---|\n' > "$LOOPLOG"
  fi
  printf '| %s | %s | %s | %s | %s | %s | %s |\n' "$(date +%F)" "$task" "$result" "$cost" "$tokens" "$turns" "$mins" >> "$LOOPLOG"
  git add "$LOOPLOG" "$STATUS"
  git commit -q -m "Loop log: $task $result" || true
  echo "round $round: $task -> $result, \$$cost, tokens $tokens, $turns turns, $mins min"

  $TEST_CMD > "$LOGDIR/test-$round.log" 2>&1
  trc=$?
  if [ "$trc" -ne 0 ]; then
    grep -E 'Passing Tests|Failing|ALL CHECKS|FAIL|ERROR' "$LOGDIR/test-$round.log" | tail -20
    finish 4 "tests red after round $round (exit $trc)"
  fi

  if [ -n "$(git status --porcelain)" ]; then
    git status --short | head
    finish 3 "test run left the working tree dirty (round $round)"
  fi

  case "$result" in
    needs_owner) grep -m1 '^NEEDS_OWNER:' "$STATUS"; finish 2 "needs owner" ;;
    failed) any_failed && finish 5 "task $task failed twice" ;;
  esac
done
