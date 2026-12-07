#!/usr/bin/env bash
# Auto-loop: one fresh headless `claude -p` session per task row in docs/status.md.
# Usage: tools/run_milestone.sh [--max-rounds N] [--dry-run]
# Env: CLAUDE (default claude), LOOP_MODEL (default sonnet; retry rounds use opus), GODOT (used by test.sh), LOOP_LOG_DIR, LOOP_BUDGET_USD,
#      LOOP_MAX_ROUNDS (default 40), LOOP_LIMIT_WAIT_S (default 1800), LOOP_LIMIT_WAITS (default 12).
# Rows: a row whose task text starts with `[needs: ID,ID]` runs only when every listed row is done.
# A row that failed twice is left `failed` and a row that needs the owner is set `paused`; the loop continues with
# the other rows and reports both at the end. Red tests, a dirty main or a bad setup still stop the loop.
# Exit codes: 0 all rows done, 1 usage/internal, 3 repo not clean main, 4 tests red,
#             5 finished but some rows failed, are paused or are blocked, 6 max rounds reached.
set -u
cd "$(dirname "$0")/.." || exit 1

CLAUDE_BIN="${CLAUDE:-claude}"
LOGDIR="${LOOP_LOG_DIR:-${TMPDIR:-/tmp}/tt-loop}"
STATUS=docs/status.md
LOOPLOG=docs/loop-log.md
MAX_ROUNDS="${LOOP_MAX_ROUNDS:-40}"
LIMIT_WAIT_S="${LOOP_LIMIT_WAIT_S:-1800}"
LIMIT_WAITS_MAX="${LOOP_LIMIT_WAITS:-12}"
limit_waits=0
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

make_prompt() { echo "You are a loop orchestrator round for Treasure Tides. Read CLAUDE.md (Loop rules) and docs/status.md. Do exactly one task: the row $1 in the Tasks table (the supervisor script chose it; ignore other todo rows). Follow the Loop rules, then end your final message with one line \`LOOP_RESULT: done|failed|needs_owner\`."; }

finish() { echo "LOOP_EXIT: $1 $2"; exit "$1"; }

# Rows of the Tasks (loop) table: lines starting with '|' inside that section, header excluded.
task_rows() {
  awk '/^## /{s=($0 ~ /^## Tasks \(loop\)/)} s && /^\|/' "$STATUS" |
    awk -F'|' '{id=$2; gsub(/^ +| +$/,"",id); if (id!="id" && id !~ /^-+$/ && id !~ /^:?-+:?$/) print}'
}
# field N (1=id, 2=state ...) of the row with the given id
row_field() { task_rows | awk -F'|' -v id="$1" -v n="$(( $2 + 2 ))" '{k=$2; gsub(/^ +| +$/,"",k); if (k==id){v=$n; gsub(/^ +| +$/,"",v); print v; exit}}'; }
# Eligible: state todo/retry/doing and every id in an optional leading `[needs: A,B]` is done.
next_task() {
  local line id st needs n ok
  while IFS= read -r line; do
    st="$(printf '%s' "$line" | awk -F'|' '{s=$3; gsub(/ /,"",s); print s}')"
    case "$st" in todo|retry|doing) ;; *) continue ;; esac
    id="$(printf '%s' "$line" | awk -F'|' '{k=$2; gsub(/^ +| +$/,"",k); print k}')"
    needs="$(printf '%s' "$line" | awk -F'|' '{print $6}' | sed -n 's/^ *\[needs: *\([^]]*\)\].*/\1/p' | tr -d ' ')"
    ok=1
    if [ -n "$needs" ]; then
      for n in ${needs//,/ }; do [ "$(row_field "$n" 1)" = done ] || ok=0; done
    fi
    [ "$ok" = 1 ] && { echo "$id"; return; }
  done < <(task_rows)
}
count_state() { task_rows | awk -F'|' -v st="$1" '{s=$3; gsub(/ /,"",s); if (s==st) n++} END{print n+0}'; }
any_failed() { task_rows | awk -F'|' '{s=$3; gsub(/ /,"",s); if (s=="failed") f=1} END{exit !f}'; }
set_state() { # id state
  awk -F'|' -v OFS='|' -v id="$1" -v st="$2" '{k=$2; gsub(/^ +| +$/,"",k); if ($0 ~ /^\|/ && k==id) $3=" " st " "; print}' "$STATUS" > "$STATUS.tmp" && mv "$STATUS.tmp" "$STATUS"
}
on_clean_main() { [ "$(git rev-parse --abbrev-ref HEAD)" = main ] && [ -z "$(git status --porcelain)" ]; }

run_args=(--output-format json --permission-mode acceptEdits)
[ -n "${LOOP_BUDGET_USD:-}" ] && run_args+=(--max-budget-usd "$LOOP_BUDGET_USD")

if [ "$DRY" = 1 ]; then
  t="$(next_task)"
  echo "next task: ${t:-<none>}"
  printf 'command: %q -p %q' "$CLAUDE_BIN" "$(make_prompt "${t:-<none>}")"; printf ' %q' "${run_args[@]}"; echo
  exit 0
fi

round=0
while :; do
  on_clean_main || { git status --short | head; finish 3 "not on clean main before round"; }
  task="$(next_task)"
  if [ -z "$task" ]; then
    nf="$(count_state failed)"; np="$(count_state paused)"; nb="$(( $(count_state todo) + $(count_state retry) ))"
    echo "summary: failed $nf, paused $np, blocked or waiting $nb"
    [ "$nf" -eq 0 ] && [ "$np" -eq 0 ] && [ "$nb" -eq 0 ] && finish 0 "all rows done"
    finish 5 "no more runnable rows: $nf failed, $np paused, $nb blocked"
  fi
  [ "$round" -ge "$MAX_ROUNDS" ] && finish 6 "max rounds ($MAX_ROUNDS) reached"
  round=$((round + 1))
  prior="$(row_field "$task" 1)"
  [ "$prior" = doing ] && prior=retry   # a leftover doing row counts as a retry
  out="$LOGDIR/round-$round.json"
  model="${LOOP_MODEL:-sonnet}"; [ "$prior" = retry ] && model=opus   # a retried task gets the stronger orchestrator
  echo "round $round: $task ($prior, $model) started $(date +%H:%M:%S)"
  "$CLAUDE_BIN" -p "$(make_prompt "$task")" "${run_args[@]}" --model "$model" > "$out" 2> "$LOGDIR/round-$round.err"
  rc=$?

  # Usage or rate limit: wait and redo the round without spending the row's retry.
  if on_clean_main && grep -qiE 'usage limit|hit your .*limit|[0-9]-hour limit|rate limit|limit reached|limit will reset|quota' "$out" "$LOGDIR/round-$round.err" 2>/dev/null \
     && [ "$(jq -r '.is_error // false' "$out" 2>/dev/null)" != false ] && [ "$limit_waits" -lt "$LIMIT_WAITS_MAX" ]; then
    limit_waits=$((limit_waits + 1)); round=$((round - 1))
    [ "$(row_field "$task" 1)" = doing ] && set_state "$task" "$prior"
    git add "$STATUS"; git commit -q -m "Loop: $task back to $prior after a usage limit" || true
    echo "round: usage limit hit ($limit_waits/$LIMIT_WAITS_MAX), waiting ${LIMIT_WAIT_S}s"
    sleep "$LIMIT_WAIT_S"; continue
  fi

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
  # needs_owner: pause the row (the question is in questions.md), drop the NEEDS_OWNER line, carry on with other rows.
  if [ "$result" = needs_owner ] && [ "$(row_field "$task" 1)" != done ]; then
    set_state "$task" paused
    grep -m1 '^NEEDS_OWNER:' "$STATUS" || true
    grep -v '^NEEDS_OWNER:' "$STATUS" > "$STATUS.tmp" && mv "$STATUS.tmp" "$STATUS"
  fi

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

  [ "$result" = failed ] && [ "$(row_field "$task" 1)" = failed ] && echo "round $round: $task failed twice, skipping it"
done
