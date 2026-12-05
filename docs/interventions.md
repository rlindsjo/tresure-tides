# Interventions

Every time the owner had to step in. This log is the main lesson of the project.

| Date | Milestone | What went wrong | What the owner did | What would have prevented it |
|------|-----------|-----------------|--------------------|------------------------------|
| 2026-12-05 | M0 | During review, `tools/capture.sh` was run with a non-numeric frame count; Godot ignored `--quit-after` and recorded endlessly in a window (4000+ frames). | Noticed the window and asked whether it was stuck; orchestrator killed it. | `capture.sh` validating FRAMES and enforcing a timeout; telling reviewers to time-limit any probe that opens a window. |
| 2026-12-05 | M1 | The orchestrator settled four gameplay rules itself (island takeover, island income banked directly, shared placement on ties, cargo lost at the end) and logged them as "technical choices", against the CLAUDE.md rule to ask about anything affecting gameplay. A side agent pointed it out to the owner. | Confirmed all four rules when asked. | Test each "small choice" before logging it: would a player notice it? If so, it goes to the owner. |
| 2026-12-05 | M1 | Implementers checked out task branches in the owner's own folder, so the owner's other windows silently moved off `main`. | Noticed and asked how branches were handled; approved a worktree per task. | Agents working in their own git worktrees from the start (now the rule, see decisions.md). |
