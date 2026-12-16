# Review: order rejection toasts (2026-12-16)

Class: light-sonnet (presentation only). Implementer: orchestrator session; reviewer: Sonnet subagent.

| # | Finding | Severity | Outcome |
|---|---------|----------|---------|
| 1 | `class_locked` text had no test | minor | fixed |
| 2 | `not_a_harbour_island` had no text (reachable by a player) | minor | fixed ("Not a harbour") |
| 3 | `unsupported_command` still shows the generic text | minor | kept: programmer error; debug builds show the key |

Verdict: approve. `tools/test.sh`: 2190 passing, all checks passed.
