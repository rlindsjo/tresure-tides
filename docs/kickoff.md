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
