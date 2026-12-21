# M2e review log (LOOT-2)

Implementer: Sonnet 5.5. Phases A (sim core), B (picker and AI), C (replays and balance), one commit each.
No independent review round is recorded here; the coordinator reviews the branch before it merges.

## Balance after M2e, before review round 1 (no tuning done)

`tools/simulate.sh`, default 100 voyages (20 per mode setting, 5/10/15 min shown below, difficulty normal, 4 captains).

| Mode | max win% (personality) | last/first | Turtle banks per 5 min |
|------|------------------------|------------|------------------------|
| 5 min | 37.5% (trader) | 48.0% | 7.94 |
| 10 min | 50.0% (trader) | 44.6% | 5.75 |
| 15 min | 43.8% (explorer, trader) | 43.6% | 5.23 |

All modes: bully 14.6%, explorer 31.2%, opportunist 20.8%, trader 43.8%, turtle 14.6%.
The first figure listed for "refused AI commands" was 0, but that metric only counted commands the voyage refused at submit time and ignored `order_rejected` (which is how the crate stall went unseen). `tools/simulation.gd` now adds `order_rejected` events to that figure. These numbers are from before the review fix below (stall present).

Targets: max win <= 40%, last/first >= 40%, Turtle 3 to 8 banks per 5 min.
- last/first: met (43.6% to 48.0%).
- Turtle banks: met (5.23 to 7.94).
- **Max win <= 40%: MISSED.** Trader wins 43.8% overall and 43.8% (15 min) and 50.0% (10 min). Per 20-voyage mode the sample is small (one voyage is 5 points per personality slot count), so the 10 min figure is noisy; the overall figure is over 60 voyages. Per the task, nothing was tuned: this is for the owner.

`tools/simulate.sh --economy` (harbour only, not touched by M2e): base full upgrade at 5.20 h after 17 sessions (window 5.0 to 8.0 h), rewards x1.2 4.78 h, rewards x0.8 6.75 h, gaps x0.8 4.17 h, gaps x1.25 6.48 h, ECONOMY OK. Unchanged from M5-T6.

## Replays

All eight re-recorded; before and after results are in `docs/decisions.md` (2026-12-20 M2e entry).

## Review round 1 (Opus): fix-needed

| # | Severity | Finding | Outcome |
|---|----------|---------|---------|
| 1 | Blocker | AI stall: after fetching a crate out of sight, the observation still counts it present, so the ship re-sent the same WorkSiteCommand every 10 ticks, each refused `unknown_site` (m3_ai_voyage: 505 refusals for captain 4, about 42% idle) | Fixed: the AI keeps a per-captain "gone" set (a site its ship ordered and then found idle without a plan; 600 ticks, or until a crate is seen present). Tests: `test_ai_does_not_idle_resending_a_crate_it_just_fetched` (64 rejections without the fix, at most 3 with it) and `test_ai_voyage_has_no_runs_of_rejected_orders_per_ship` (M3 AI voyage, at most 3 per ship). |
| 2 | Should-fix | `no_space` was checked every tick, also while sailing; spec says at order time or on arrival | Fixed: `WorkOrders.run` checks it only at the stop, `check_at_order` right after the command. Tests: `test_hold_filling_en_route_is_refused_only_on_arrival`, `test_full_hold_at_order_time_is_refused_at_once`. |
| 3 | Nits | Old values were ROW 8 / WALK 10 (not 6/12); "second ship waits behind the first" is wrong; spec "no event" vs `work_cancelled gone`; `WorkPlan.from_dict` accepted a fractional site_id | All fixed (decisions entry rewritten, spec text fixed, test `["site_id", 1.5]` in `test_ship.gd`). Not done: trying the next candidate when `find_path` disagrees with the `DistanceField` (not trivial; it returns `unreachable`). |
| 4 | Metric | "Refused AI commands: 0" ignored `order_rejected` | `simulation.gd` now counts them. |

All eight replays were re-recorded after the fix (the earlier captain-4 drops were the stall).
