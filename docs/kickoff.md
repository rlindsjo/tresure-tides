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

Paste this when the task rows in `docs/status.md` are filled in. It is also the night-run prompt: the loop skips rows that fail twice, pauses rows that need the owner, waits out usage limits and runs the whole queue in table order.

===

You are the loop supervisor for Treasure Tides. Read `CLAUDE.md` (including Loop rules) and the Night run notes in `docs/status.md`.

1. Run `LOOP_LOG_DIR=<your scratchpad> LOOP_MAX_ROUNDS=90 tools/run_milestone.sh` as one Bash call with `run_in_background: true`. No `--dry-run` needed. Then end your turn and wait for the completion notice. Do not poll: no `sleep` loops, no Monitor, no repeated reads of the log or `status.md`.
2. Do not ask me anything while I am away. When it exits, read the `LOOP_EXIT` line and ping my phone (PushNotification) if I am away, then:
   - exit 5 (finished, some rows failed, paused or blocked): list the failed and paused rows with their notes and questions (`docs/questions.md`), summarise rounds and cost from `docs/loop-log.md`, and propose next steps. Do not debug or restart without my OK.
   - exit 4 (tests red), 3 (dirty `main`) or 6 (max rounds): show what broke and propose a fix; debug only after I agree. For exit 6 you may restart once with a higher `LOOP_MAX_ROUNDS` if `main` is clean and tests are green.
   - exit 0: summarise results and cost, then stop.
3. Keep your own messages short. Never push.

===
