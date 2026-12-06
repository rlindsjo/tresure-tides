#!/usr/bin/env bash
# Claude Code hook: appends one line per event to a progress log, for `tail -f`.
# Wired in .claude/settings.json (PreToolUse Agent, PostToolUse, PostToolUseFailure,
# SubagentStop, Stop). Reads the hook JSON on stdin; never blocks or fails the session.
# Log: ${LOOP_LOG_DIR:-$TMPDIR/tt-loop}/progress.log  (watch with tools/progress.sh)
LOGDIR="${LOOP_LOG_DIR:-${TMPDIR:-/tmp}/tt-loop}"
mkdir -p "$LOGDIR" 2>/dev/null
branch="$(git -C "${CLAUDE_PROJECT_DIR:-.}" rev-parse --abbrev-ref HEAD 2>/dev/null || echo '?')"

jq -r --arg t "$(date +%H:%M:%S)" --arg br "$branch" '
  def short(s): (s // "" | tostring | gsub("[\n\t]+"; " ") | .[0:110]);
  (.agent_type // "main") as $who
  | (.session_id // "" | .[0:6]) as $sid
  | (if .hook_event_name == "PreToolUse" and .tool_name == "Agent" then
       "spawn  \(.tool_input.subagent_type // "general") [\(.tool_input.model // "inherit")] \(short(.tool_input.description))"
     elif .hook_event_name == "PostToolUse" then
       if .tool_name == "Bash" then "bash   \(short(.tool_input.description // .tool_input.command))"
       elif (.tool_name == "Edit" or .tool_name == "Write") then
         "\(.tool_name | ascii_downcase | .[0:5])  \(short(.tool_input.file_path) | sub(".*/tresure-tides/"; ""))"
       else empty end
     elif .hook_event_name == "PostToolUseFailure" then
       "FAIL   \(.tool_name) \(short(.error // .tool_input.description // .tool_input.command))"
     elif .hook_event_name == "SubagentStop" then "agent done"
     elif .hook_event_name == "Stop" then "turn end"
     else empty end) as $msg
  | "\($t) \($sid) \($br | .[0:10]) \($who | .[0:16]): \($msg)"
' >> "$LOGDIR/progress.log" 2>/dev/null
exit 0
