# Interventions

Every time the owner had to step in. This log is the main lesson of the project.

| Date | Milestone | What went wrong | What the owner did | What would have prevented it |
|------|-----------|-----------------|--------------------|------------------------------|
| 2026-12-05 | M0 | During review, `tools/capture.sh` was run with a non-numeric frame count; Godot ignored `--quit-after` and recorded endlessly in a window (4000+ frames). | Noticed the window and asked whether it was stuck; orchestrator killed it. | `capture.sh` validating FRAMES and enforcing a timeout; telling reviewers to time-limit any probe that opens a window. |
