# M2e review log (LOOT-2)

Implementer: Sonnet 5.5. Phases A (sim core), B (picker and AI), C (replays and balance), one commit each.
No independent review round is recorded here; the coordinator reviews the branch before it merges.

## Balance after M2e (no tuning done)

`tools/simulate.sh`, default 100 voyages (20 per mode setting, 5/10/15 min shown below, difficulty normal, 4 captains).

| Mode | max win% (personality) | last/first | Turtle banks per 5 min |
|------|------------------------|------------|------------------------|
| 5 min | 37.5% (trader) | 48.0% | 7.94 |
| 10 min | 50.0% (trader) | 44.6% | 5.75 |
| 15 min | 43.8% (explorer, trader) | 43.6% | 5.23 |

All modes: bully 14.6%, explorer 31.2%, opportunist 20.8%, trader 43.8%, turtle 14.6%.
Refused AI commands: 0 in every mode.

Targets: max win <= 40%, last/first >= 40%, Turtle 3 to 8 banks per 5 min.
- last/first: met (43.6% to 48.0%).
- Turtle banks: met (5.23 to 7.94).
- **Max win <= 40%: MISSED.** Trader wins 43.8% overall and 43.8% (15 min) and 50.0% (10 min). Per 20-voyage mode the sample is small (one voyage is 5 points per personality slot count), so the 10 min figure is noisy; the overall figure is over 60 voyages. Per the task, nothing was tuned: this is for the owner.

`tools/simulate.sh --economy` (harbour only, not touched by M2e): base full upgrade at 5.20 h after 17 sessions (window 5.0 to 8.0 h), rewards x1.2 4.78 h, rewards x0.8 6.75 h, gaps x0.8 4.17 h, gaps x1.25 6.48 h, ECONOMY OK. Unchanged from M5-T6.

## Replays

All eight re-recorded; before and after results are in `docs/decisions.md` (2026-12-20 M2e entry).
