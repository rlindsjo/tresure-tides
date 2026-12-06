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

## M2c-T1: spec `docs/specs/m2c.md`, full Opus review, 2026-12-06 (loop round)
Draft written by a Sonnet round that hit the usage limit before review; fixes by a new Sonnet implementer.
| # | Sev | Finding | Outcome |
|---|-----|---------|---------|
| 1 | high | T2/T3 change maps and scripts, but replays were only re-recorded in T5, so `test.sh` would fail at those merges | Fixed: T2 and T3 each re-record what they break; T5 checks and explains |
| 2 | high | Map piece reveal used `wreck.tile` (now land, distance field all INF), so no spot would ever be revealed | Fixed: use `wreck.landing` in `SalvageSystem` and `FleetVoyage`; regression test named |
| 3 | med | Landing cells could be shared (crate on a treasure beach), resetting digs and misrouting taps | Fixed: landings pairwise distinct; placer filter, validator problem, tests |
| 4 | med | Treasure landing beach choice under-specified; neighbour order differed from `SitePlacer._AROUND` | Fixed: fewest `LandPath` steps, ties y then x; order N, E, S, W stated |
| 5 | low | "Open questions" lived only in the spec | Fixed: moved to Choices as orchestrator choices |
| 6 | low | Exact landing cell (not Chebyshev 1) changes play, logged only in the spec | Fixed: logged in decisions.md |
| 7 | low | Missing validation tests for crate kind vs source and negative `walk_tiles` | Fixed: tests named |
| 8 | low | No boat target for claims | Fixed: presentation uses the existing flag-tile rule; no `src/` change |

Round 2 (same reviewer): 1-8 resolved. New:
| # | Sev | Finding | Outcome |
|---|-----|---------|---------|
| 9 | med | T2 moves wrecks onto sand but the `wreck.landing` reveal fix sat in T3, breaking map pieces and `m2b_fleet` between merges | Fixed: reveal fix and its test moved to T2; `m2b_fleet` added to T2's re-record list |
| 10 | low | Shared-landing fallback mixed a placement rule with sim priority | Fixed: placer never emits shared landings; sim order is defensive only |
Verified by the orchestrator (grep); approved.

## M2c-T2 Map generation (full-opus, loop round)

Round 1 (Opus). Mutation probes: shared landing, max walk, reveal from landing, home-island crates and crates on site tiles were all killed; tie order and landing order survived.

| # | Sev | Finding | Outcome |
|---|-----|---------|---------|
| 1 | major | Tie rule "lowest y then x" only tested on one row; x-before-y mutation survived | Fixed: cross-row tie test in `test_treasure_options.gd` |
| 2 | major | Landing N,E,S,W order untested (caught only by a pinned retry seed) | Fixed: new `test_beach_scan.gd` |
| 3 | minor | `beach_scan.gd`, `treasure_options.gd` had no mirrored test files | Fixed: both added |
| 4 | minor | Treasure beach picked at move time, not re-picked after the climb | Fixed: `_repick_treasure_beaches` after balancing, kept only if layout and fairness hold |
| 5 | nit | Validator does not reject wreck tiles outside `map.islands` | Skipped (not in spec; generator test covers it) |

Round 2 (Opus): all probes killed, 929 tests green; merge. Nit: re-pick is single-pass in spot order; recorded as the accepted reading in decisions.md.
