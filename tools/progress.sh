#!/usr/bin/env bash
# Follow the agent progress log written by tools/progress_hook.sh.
# Usage: tools/progress.sh [lines-of-history]   (default 30)
LOG="${LOOP_LOG_DIR:-${TMPDIR:-/tmp}/tt-loop}/progress.log"
mkdir -p "$(dirname "$LOG")"; touch "$LOG"
exec tail -n "${1:-30}" -F "$LOG"
