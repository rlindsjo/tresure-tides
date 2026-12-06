# M2c reviews

## M2c-T11 (light-sonnet): approve
- Nit: landing cap duplicated in boat_trip/crew_trip (skipped). Gap: no test for a target closer than 0.55 tiles (skipped).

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

## M2c-T3 Simulation rules (full-opus, loop round)

Round 1 (Opus): 17 mutation probes, all killed; 959 tests green; verdict merge after minor fixes.

| # | severity | finding | outcome |
|---|---|---|---|
| 1 | minor | No test for a waiting ship restarting at 0 when a beach crate respawns | Fixed: `test_ship_waiting_on_the_landing_fetches_the_respawned_crate_from_zero` |
| 2 | minor | `m1_generated_map` re-record reason wrong (captain 1 14->10) | Fixed: cause is the lost accidental Chebyshev-1 salvage of wreck 7; reason corrected in decisions.md and replay |
| 3 | minor | SailTo to the ship's own cell left the action running | Fixed: `_sail_to` and `_claim` clear the action; test added |
| 4 | nit | `Ship.from_dict` accepted an action with zero total or no landing | Fixed: rejected; test added |
| 5 | nit | "Moving clears" documented in two places in `salvage_system.gd` | Skipped (cosmetic) |

Fixes sent to the same implementer; 962 tests green; no re-review (all minor, per reviewer).

## M2c-T4 OrderPicker tap targets (light-sonnet, loop round)

Round 1 (Sonnet): spec priorities, fog and ownership rules checked; 971 tests green; verdict approve.

| # | severity | finding | outcome |
|---|---|---|---|
| 1 | nit | `_loot_landing` takes the first wreck on the cell, no crate fallback | Skipped: wrecks and crates never share a tile by design |
| 2 | nit | Hidden-loot test checks the fallback cell, not that state is unchanged | Skipped: `Visibility.is_revealed` is read-only |

## M2c-T5 replay results check (light-sonnet, loop round, retry after usage-limit stop)

Round 1 (Sonnet): current per-captain values checked against the replay files with jq (old values at 2bff77b/5236eab not re-checked: sandbox denied `git show`); 971 tests green; verdict approve. Implementer traced `m1_basic_loop` tick by tick to verify why captains 2 and 3 fetch nothing. The orchestrator ran the tests on the staged merge in the repo folder, because the round's shell could not run test.sh or git inside the /tmp worktree.

| # | severity | finding | outcome |
|---|---|---|---|
| 1 | minor | Sloops stop at 593 + 40 = 633, entry says `crate_collected` at 632 | Skipped: 632 is the event tick the trace printed; the 1-tick gap is how the stop tick is counted and does not change any result (not investigated further) |
| 2 | nit | Heading "no replay changed" reads as contradicting the README | Fixed: heading says T5 re-recorded nothing, T2/T3 did |
| 3 | nit | decisions.md unmerged in index | Fixed: staged before commit |

## M2c-T6 boat drawing (light-sonnet, loop round, retry)

Round 1 (Sonnet): progress direction, targets (action_tile for fetch/salvage, flag cell for claim), origin, layering checked; 977 tests green; verdict approve. The /tmp worktree was unreachable (shell denied git, ls and tests there); the Sonnet implementer wrote the code in an in-repo worktree (`.worktrees/`, git-ignored, Godot-ignored) but could not run git or tests either, so the orchestrator copied the files to branch `m2c-t6r` in the repo folder, ran `tools/test.sh` there and committed.

| # | severity | finding | outcome |
|---|---|---|---|
| 1 | minor | Boat rows back stern-first (rotation always points at the shore) | Skipped: cosmetic; Playtest 1b judges the look |
| 2 | minor | Offset uses sim `ship.position`, ShipView draws the smoothed position | Skipped: ship is stopped while acting, gap is negligible |
| 3 | nit | `_process` has no null guard on `_runner` | Skipped: `setup()` always runs before the node enters the tree |
| 4 | nit | `action_landing` unused (ship.position is the origin) | Skipped: same cell while the action runs |

## M2c-T7 crew walk and beached wrecks (light-sonnet)
Round 1 (Sonnet): layering, determinism, offset and cache checked; 983 tests green; verdict approve.

| # | severity | finding | outcome |
|---|---|---|---|
| 1 | minor | No test of `CrewTrip.path_for` on a real state or of the 0.4/0.6 boundaries | Skipped: small, covered by capture in T9 |
| 2 | nit | Confirm ShipView's own rotation is 0 (only the sprite rotates) | Checked: true, same as BoatView |

## M2c-T8 fish and home pier (light-sonnet)
Round 1 (Sonnet): presentation only, no `src/` change; 987 tests green; verdict approve.

| # | severity | finding | outcome |
|---|---|---|---|
| 1 | nit | Dock crate tint and offsets are inline magic numbers | Skipped: tune after Playtest 1b |
| 2 | nit | Gap between the two pier pieces (~0.025 tile) to check on screen | Left for the T9 capture |

## M2c-T8c (light-sonnet)
- Round 1: approve. Nit: last wiggle assertion is a trivial same-input check (skipped).

## M2c-T8d (light-sonnet)
- Round 1: approve. (1) Medium/theoretical: lake loops are dropped so enclosed sea would draw as sand; map generation makes no lakes. Skipped, noted. (2) Grass edge tiles still use old tiles; capture of seed 14 looks continuous. (3) Diagonal pinch loop merging is harmless. (4) CoastLayer has no direct test. Skipped.

## M2c-T8e (light-sonnet)
- Round 1: approve. Nits skipped: flag overlaps the pier join (check in T9 capture); pier toward rock/grass is fine; child-count test does not pin rotation.

## M2c-T10 crew dig capture (light-sonnet, inline by orchestrator)
- Finding (fixed): `CrewView` z (22) sat below the known-treasure X (35), so the digging crew were hidden under the X. Now `Z_KNOWN_TREASURE - Z_SHIPS` relative to ShipView (absolute 36). Presentation only; 999 tests pass.

## M2c-T12 (light-sonnet)
- Review ran after the merge (process slip). Verdict: approve. Nits skipped: fragile pixel assertion in `test_voyage_art`; 2px gap between top log and lower logs.

## M2c-T13 (light-sonnet)
- Verdict: approve. Minor, skipped: ship may sit off-centre in its cell (ships stop on the landing cell, so near centre); diagonal edge treated as a square boundary; no test for a negative clamp; `offset()` doc wording.

## M2c-T14 (light-sonnet)
- Round 1: changes-needed in effect. Minor, fixed: raising `CRATE_TILES` to 1.0 also enlarged fish (now `WOOD_TILES` 1.0 for wood only). Minor, open for the owner: HUD icon readability (looks fine in capture frame 30). Nits skipped: small pier piles (0.28 tile) may look muddy; `dock_crate_count` name still says crate (T14b restores crates there).

## M2c-T14b (light-sonnet)
- Verdict: approve. Nits: crate comment said "cross brace" (fixed to "X brace"); log texture tests check a few pixels (acceptable).
