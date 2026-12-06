# Status

The orchestrator's starting point and the handoff between sessions. Keep it short
(under 40 lines) and update it whenever a task merges, a milestone ends or the
owner decides something. Start a fresh session per milestone—or mid-milestone right before presentation/capture tasks—using docs/status.md as the handoff.
Before a split, make sure the task table and the notes say exactly what is in flight.

**Updated:** 2026-12-06

## Milestones
- Done: M0 Setup, M1 Simulation core, M2 Playable voyage (Playtest 1 and its fixes done).
- **Current: M2b Fleet** (spec `docs/specs/m2b.md`, review log `docs/reviews/m2b.md`).
- Next: M2c Shore loot (spec not written yet; rules in `design.md` Loot and `decisions.md` 2026-12-06), then Playtest 1b, then M3.

## M2b tasks
| Task | State |
|---|---|
| T1 Ship ids and per-ship orders | Merged |
| T2 Buying ships | Merged |
| T3 Selection, orders and ship views | Merged |
| T4 + T5 Ship strip, buy button, HUD; fleet replay and capture (one task) | In progress, branch `m2b-t45` |
| Done check | After T4+T5: `tools/test.sh` on main, orchestrator inspects capture frames, milestone report |

## Open questions for the owner
See `docs/questions.md` (Open). None block M2b.

## Notes for the next session
- M2c spec must pick starting numbers for beach-crate fetch time and seconds per tile walked to inland treasure; log them as orchestrator choices for Playtest 1b.
- The boat for claiming (M2c) is drawn only; the claim stays 3 s.
- M2c: 2-3 bobbing fish instead of a fish crate; reuse `VoyageArt._draw_fish` (now white on the crate), silvery with a darker outline (owner); rule unchanged.
- M2c: home port drawn as a two-piece pier up onto the beach plus a stack of 1-3 darker crates; no collectable wood crates on home islands.
