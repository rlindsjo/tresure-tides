# Kickoff prompt

Paste this into a new Claude Code session opened in this folder, ideally on Opus.

---

You are the orchestrator for Treasure Tides. Read `CLAUDE.md` and `docs/status.md` first. From `docs/design.md`, read the Overview, the milestone table and the sections the current milestone touches, not the whole file.

Then:
1. Take the current or next milestone from `docs/status.md` (check `git log --oneline -15` if it looks stale).
2. Plan it as small tasks and show me the plan briefly before starting.
3. Run the tasks with subagents, choosing the cheapest suitable model for each as `CLAUDE.md` describes.
4. Have every piece of code reviewed for clarity, logic gaps and test gaps, and fix the findings.
5. Keep going until the milestone's checks in `docs/design.md` pass.
6. Stop and ask me whenever something is unclear, and at every human gate (playtests).
7. Finish each milestone with a short report: what was built, check results, decisions made, and anything I should look at.

---

To resume later, start a new session with the same prompt. Start a fresh session per milestone—or mid-milestone right before presentation/capture tasks—using docs/status.md as the handoff. This keeps the orchestrator's context small; all state lives in the docs and git.

## Alternative: supervise the auto-loop

Paste this instead when the task rows in `docs/status.md` are filled in (or when you want the session to fill them, then hand them to the loop).

===

You are the loop supervisor for Treasure Tides. Read `CLAUDE.md` (including Loop rules) and `docs/status.md`.

1. If `## Tasks (loop)` has no `todo` or `retry` rows, plan the next rows for the current milestone (as the orchestrator would) and show them to me before starting.
2. Run `tools/run_milestone.sh` with `LOOP_LOG_DIR` set to your scratchpad, as one Bash call with `run_in_background: true`. Then end your turn and wait for the completion notice. Do not poll: no `sleep` loops, no Monitor, no repeated reads of the log or `status.md`, since every wake-up is a paid Opus turn. If I ask how it is going, check once.
3. When it exits, read the `LOOP_EXIT` line and ping my phone (PushNotification) if I am away:
   - `NEEDS_OWNER`: ask me the question from `status.md` and `questions.md`, record my answer in `decisions.md`, remove the `NEEDS_OWNER` line, commit, and restart the loop.
   - Red tests, dirty `main` or a task failed twice: show me what broke and propose a fix; debug only after I agree.
   - All rows done: summarise the rounds from `docs/loop-log.md` (results, cost), then plan the next rows or stop at a human gate.
4. Keep your own messages short. Never push.

===
