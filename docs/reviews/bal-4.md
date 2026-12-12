# BAL-4 review: treasure spots respawn

Class: core invariants (economy, determinism, serialisation). Implementer: Sonnet. Reviewer: Opus, full review with mutation probes.

## Round 1 (commit "BAL-4: dug treasure respawns hidden")

Verdict: approve, no blocking findings. 10 of 10 mutation probes caught (early respawn, no or partial forgetting, wrong random stream, `respawn_at` not reset, reverse order, unchecked `from_dict`, fixed delay, lost stream on load, reveal of dug spots).

| # | Severity | Finding | Outcome |
|---|----------|---------|---------|
| 1 | nit | `Captain.from_dict` accepts duplicate `known_treasure` ids; respawn removes only one (crafted state only) | fixed: duplicates rejected, with test |
| 2 | nit | No test of `Observation` or AI options after a respawn | fixed: test added |
| 3 | nit | No direct test that an undug spot (`respawn_at` -1) is accepted | fixed: assertion added |

Fixes are small and were checked by the orchestrator (diff and `tools/test.sh`); no second review round.

Note for the loop: `.gutconfig.json` makes `-gtest=` alone run the whole suite; add `-gconfig=` to run one file.
