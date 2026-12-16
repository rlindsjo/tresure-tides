#!/usr/bin/env bash
# Auto-loop: one fresh headless `claude -p` session per task row in docs/status.md.
# Usage: tools/run_milestone.sh [--max-rounds N] [--dry-run]
# Env: CLAUDE (default claude), LOOP_MODEL (default sonnet; retry rounds use opus), GODOT (used by test.sh), LOOP_LOG_DIR, LOOP_BUDGET_USD,
#      LOOP_MAX_ROUNDS (default 40), LOOP_LIMIT_WAIT_S (default 1800), LOOP_LIMIT_WAITS (default 30); a limit waits until the reset time in the message.
# Rows: a row whose task text starts with `[needs: ID,ID]` runs only when every listed row is done.
# A row that failed twice is left `failed` and a row that needs the owner is set `paused`; the loop continues with
# the other rows and reports both at the end. Red tests, a dirty main or a bad setup still stop the loop.
# Exit codes: 0 all rows done, 1 usage/internal, 3 repo not clean main, 4 tests red,
#             5 finished but some rows failed, are paused or are blocked, 6 max rounds reached.
set -u
cd "$(dirname "$0")/.." || exit 1

CLAUDE_BIN="${CLAUDE:-claude}"
LOGDIR="${LOOP_LOG_DIR:-$PWD/.worktrees/loop}"   # git-ignored; holds worktrees, round output, state, events and the loop log
STATUS=docs/status.md
LOOPLOG="$LOGDIR/loop-log.md"   # local, never committed (docs/loop-log.md keeps the rounds up to 2026-12-15)
STATE_FILE="$LOGDIR/state"      # local bookkeeping: "ID doing" lines, so main gets no status commits
EVENTS="$LOGDIR/events.log"
MAX_ROUNDS="${LOOP_MAX_ROUNDS:-40}"
LIMIT_WAIT_S="${LOOP_LIMIT_WAIT_S:-1800}"
LIMIT_WAITS_MAX="${LOOP_LIMIT_WAITS:-30}"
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
touch "$STATE_FILE"
ev() { printf '%s %s\n' "$(date +%FT%T)" "$*" >> "$EVENTS"; }
mark_doing() { clear_doing "$1"; echo "$1 doing" >> "$STATE_FILE"; }
clear_doing() { grep -vx "$1 doing" "$STATE_FILE" > "$STATE_FILE.tmp"; mv "$STATE_FILE.tmp" "$STATE_FILE"; }
is_doing() { grep -qx "$1 doing" "$STATE_FILE"; }

make_prompt() { echo "You are a loop orchestrator round for Treasure Tides. Your working directory is a git worktree on branch $2, created from main; the supervisor script is running row $1 (status.md on main still shows its earlier state; the script tracks doing locally). Read CLAUDE.md (Loop rules) and docs/status.md. Do exactly one task: the row $1 in the Tasks table (the script chose it; ignore other todo rows). Work and commit only in this worktree: never cd to the repo folder, never check out or merge into main, never create worktrees; the script merges your branch into main when you report done. If your branch is behind main, run git merge main first. Commit everything on this branch: code, tests, review log, notes, and the row set to done in docs/status.md. Run tests in this directory. On failure or NEEDS_OWNER, commit what you have, set the row as the Loop rules say, and end. Follow the Loop rules otherwise, then end your final message with one line \`LOOP_RESULT: done|failed|needs_owner\`."; }

finish() { echo "LOOP_EXIT: $1 $2"; exit "$1"; }

# Rows of the Tasks (loop) table: lines starting with '|' inside that section, header excluded.
task_rows() {
  awk '/^## /{s=($0 ~ /^## Tasks \(loop\)/)} s && /^\|/' "${STATUS_SRC:-$STATUS}" |
    awk -F'|' '{id=$2; gsub(/^ +| +$/,"",id); if (id!="id" && id !~ /^-+$/ && id !~ /^:?-+:?$/) print}'
}
# field N (1=id, 2=state ...) of the row with the given id
row_field() {
  # `doing` lives in the local state file, not in status.md (unless STATUS_SRC names another file).
  if [ "$2" = 1 ] && [ -z "${STATUS_SRC:-}" ] && is_doing "$1"; then echo doing; return; fi
  task_rows | awk -F'|' -v id="$1" -v n="$(( $2 + 2 ))" '{k=$2; gsub(/^ +| +$/,"",k); if (k==id){v=$n; gsub(/^ +| +$/,"",v); print v; exit}}'; }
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

# A round that ended on a usage, rate or weekly limit (the CLI reports it as an api_error result).
limit_hit() { # out err
  [ "$(jq -r '.is_error // false' "$1" 2>/dev/null)" != false ] || return 1
  grep -qiE 'usage limit|hit your .*limit|[0-9]-hour limit|weekly limit|rate limit|limit reached|limit will reset|quota' "$1" "$2" 2>/dev/null
}
# Seconds to sleep: until the "resets 10:30pm" / "resets 2pm" time in the message (local time) plus 2 minutes;
# the next day if that time has passed; LIMIT_WAIT_S when the message has no time.
limit_wait_seconds() { # out err
  local txt hm fmt target now
  txt="$(jq -r '.result // empty' "$1" 2>/dev/null) $(cat "$2" 2>/dev/null)"
  hm="$(printf '%s' "$txt" | grep -oiE 'resets [0-9]{1,2}(:[0-9]{2})? ?[ap]m' | head -1 | sed -E 's/^resets //I; s/ //g')"
  if [ -z "$hm" ]; then echo "$LIMIT_WAIT_S"; return; fi
  case "$hm" in *:*) ;; *) hm="$(printf '%s' "$hm" | sed -E 's/^([0-9]+)/\1:00/')" ;; esac   # 2pm -> 2:00pm
  hm="$(printf '%s' "$hm" | sed -E 's/^([0-9]+:[0-9]{2})/\1:00/')"                              # 2:00pm -> 2:00:00pm
  target="$(date -j -f "%I:%M:%S%p" "$hm" +%s 2>/dev/null)" || { echo "$LIMIT_WAIT_S"; return; }
  now="$(date +%s)"; target=$((target + 120))
  [ "$target" -le "$now" ] && target=$((target + 86400))
  echo $((target - now))
}

branch_of() { printf '%s' "$1" | tr 'A-Z' 'a-z'; }
# Create the round's worktree under $LOGDIR/wt on the task branch (new from main, or the existing one on a retry).
make_worktree() { # task -> sets BR, WT
  BR="$(branch_of "$1")"; WT="$LOGDIR/wt/$BR"
  mkdir -p "$LOGDIR/wt"
  [ -e "$WT" ] && { git worktree remove --force "$WT" 2>/dev/null; rm -rf "$WT"; }
  git worktree prune
  if git rev-parse -q --verify "refs/heads/$BR" >/dev/null; then git worktree add -q -f "$WT" "$BR" || return 1
  else git worktree add -q "$WT" -b "$BR" main || return 1; fi
  git -C "$WT" merge -q --no-edit main >/dev/null 2>&1 || git -C "$WT" merge --abort >/dev/null 2>&1
  [ -f .claude/settings.local.json ] && { mkdir -p "$WT/.claude"; cp .claude/settings.local.json "$WT/.claude/"; }   # git-ignored, so not in the checkout
  return 0
}
# Commit whatever the round left in the worktree (Godot rewrites project.godot during test runs: restore it first).
commit_leftovers() { # message
  git -C "$WT" checkout -q -- project.godot 2>/dev/null
  if [ -n "$(git -C "$WT" status --porcelain)" ]; then git -C "$WT" add -A && git -C "$WT" commit -q -m "$1"; fi
}
drop_worktree() { git worktree remove --force "$WT" 2>/dev/null || rm -rf "$WT"; git worktree prune; }

run_args=(--output-format json --permission-mode acceptEdits)
[ -n "${LOOP_BUDGET_USD:-}" ] && run_args+=(--max-budget-usd "$LOOP_BUDGET_USD")

if [ "$DRY" = 1 ]; then
  t="$(next_task)"
  echo "next task: ${t:-<none>}"
  printf 'command: %q -p %q' "$CLAUDE_BIN" "$(make_prompt "${t:-<none>}" "$(branch_of "${t:-none}")")"; printf ' %q' "${run_args[@]}"; echo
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
  mark_doing "$task"; ev "round $round $task doing ($prior, $model)"
  make_worktree "$task" || { clear_doing "$task"; ev "$task no worktree"; finish 3 "could not create the worktree for $task"; }
  echo "round $round: $task ($prior, $model) started $(date +%H:%M:%S) in $WT"
  ( cd "$WT" && "$CLAUDE_BIN" -p "$(make_prompt "$task" "$BR")" "${run_args[@]}" --model "$model" ) > "$out" 2> "$LOGDIR/round-$round.err"
  rc=$?

  # Usage or rate limit (also when it hit mid-round): park the work on the task branch, wait for the reset, redo the round.
  if limit_hit "$out" "$LOGDIR/round-$round.err" && [ "$limit_waits" -lt "$LIMIT_WAITS_MAX" ]; then
    limit_waits=$((limit_waits + 1)); round=$((round - 1))
    wip=0
    commit_leftovers "$task: WIP interrupted by a usage limit"
    [ "$(git rev-list --count "main..$BR")" -gt 0 ] && wip=1   # the branch holds work: the retry continues it
    drop_worktree
    if [ -n "$(git status --porcelain)" ]; then git stash push -u -q -m "loop: $task interrupted by a usage limit"; fi   # main should be clean; free it if not
    on_clean_main || finish 3 "main not clean after a usage limit recovery (task $task)"
    # A task branch with work counts as a retry (a leftover doing); without work the row is as it was. Nothing is committed.
    if [ "$wip" = 1 ]; then mark_doing "$task"; else clear_doing "$task"; fi
    ev "$task back to $([ "$wip" = 1 ] && echo retry || echo "$prior") after a usage limit"
    wait_s="$(limit_wait_seconds "$out" "$LOGDIR/round-$round.err")"
    echo "round: usage limit hit ($limit_waits/$LIMIT_WAITS_MAX), waiting ${wait_s}s until $(date -v+"${wait_s}"S +%H:%M)"
    sleep "$wait_s"; continue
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

  # Claimed done but the row in the branch says otherwise: failed.
  if [ "$result" = done ] && [ "$(STATUS_SRC="$WT/$STATUS" row_field "$task" 1)" != done ]; then
    echo "round $round: result done but row $task is not done"; result=failed
  fi
  # Done: test the branch in its worktree, then merge it into main. Anything else: keep the work on the branch
  # and bring only the notes (status, questions, reviews) to main.
  commit_leftovers "$task: leftover changes from the round"
  if [ "$result" = done ]; then
    (cd "$WT" && $TEST_CMD > "$LOGDIR/test-$round.log" 2>&1); trc=$?
    git -C "$WT" checkout -q -- project.godot 2>/dev/null
    if [ "$trc" -ne 0 ]; then
      echo "round $round: tests red on $BR (exit $trc), not merging"; grep -E 'Passing Tests|Failing|ALL CHECKS|FAIL|ERROR' "$LOGDIR/test-$round.log" | tail -10
      result=failed
    elif ! git merge -q --no-ff -m "$task: merge $BR" -m "$(git log --reverse --format='- %s' "main..$BR" | head -15)" "$BR"; then
      git merge --abort 2>/dev/null; echo "round $round: merge of $BR conflicts, not merging"; result=failed
    else
      drop_worktree; git branch -q -d "$BR"
    fi
  fi
  if [ "$result" != done ]; then
    for f in docs/status.md docs/questions.md docs/reviews; do git checkout -q "$BR" -- "$f" 2>/dev/null; done
    drop_worktree
  fi
  clear_doing "$task"   # from here on the row state is whatever status.md says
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
    case "$cur" in doing|todo|retry|done) set_state "$task" "$new" ;; esac   # done: the branch said so, but it was not merged
  fi

  # Notes, questions and reviews from a round that did not merge, plus the row's new state: one commit with a message that says what it is.
  if [ "$result" != done ]; then
    for f in "$STATUS" docs/questions.md docs/reviews; do [ -e "$f" ] && git add "$f"; done
    git diff --cached --quiet || git commit -q -m "$task: round ended $result, row now $(row_field "$task" 1) (notes, questions, reviews)"
  fi
  if [ ! -f "$LOOPLOG" ]; then
    printf '# Loop log\n\nOne row per headless round of `tools/run_milestone.sh`. Tokens: input/output/cache-read/cache-creation.\n\n| date | task | result | cost USD | tokens (in/out/cache read/cache write) | turns | minutes |\n|---|---|---|---|---|---|---|\n' > "$LOOPLOG"
  fi
  printf '| %s | %s | %s | %s | %s | %s | %s |\n' "$(date +%F)" "$task" "$result" "$cost" "$tokens" "$turns" "$mins" >> "$LOOPLOG"
  ev "round $round $task -> $result, \$$cost, $turns turns, $mins min"
  echo "round $round: $task -> $result, \$$cost, tokens $tokens, $turns turns, $mins min"

  if [ -n "$(git status --porcelain)" ]; then
    git status --short | head
    finish 3 "test run left the working tree dirty (round $round)"
  fi

  [ "$result" = failed ] && [ "$(row_field "$task" 1)" = failed ] && echo "round $round: $task failed twice, skipping it"
done
