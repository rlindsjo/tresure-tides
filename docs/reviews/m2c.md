# M2c reviews

## Pre-M2c: auto-loop (`tools/run_milestone.sh`), light Sonnet review, 2026-12-06
| # | Sev | Finding | Outcome |
|---|-----|---------|---------|
| 1 | high | `row_field` off by one: state never read, retry/failed reconciliation never ran | Fixed; stub harness covers it |
| 2 | med | Leftover `doing` rows skipped forever; `done` result not checked against the row | Fixed: `doing` treated as retry, row re-read, needs_owner resets to todo |
| 3 | med/high | Allowlist holes (`timeout:*`, `find`, `cp`/`mv`/`echo`, `git -C . push`, self-editing settings) | Fixed: narrowed allows, wider denies |
| 4 | med | Loop rules missing branch naming, end-on-clean-main, headless skips of clear points | Fixed in CLAUDE.md |
| 5 | low | Unanchored LOOP_RESULT grep; dirty tree after tests; `--max-rounds` validation | Fixed |
Verified: headless `-p` probe ran a foreground Haiku subagent with no permission denials; stub runs of 8 cases gave the expected exit codes and row states.
