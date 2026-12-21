# M2e Dynamic beaching: technical spec (map, simulation, AI, presentation)

Written from `docs/status.md` rows LOOT-1 to LOOT-3 and the owner's decision of
2026-12-20 (`decisions.md`, "shore loot landing", with the "direct contact"
clarification and the owner's interaction model: the tap target is the decision).
It changes M2c/M2d: the fixed landing cell per loot site no longer decides
where a ship stops. Implementers build to this; reviewers check against it.
Every number is an orchestrator choice to log in `decisions.md` ("M2e dynamic
beaching") for the owner to judge in play.

Delivers: a ship works wrecks, wood crates and treasure from a **beaching cell**
chosen when the player (or AI) orders "work this site". That order always
means the **direct route** when the ship is close (the nearest legal stop to
the ship by straight line, then row and walk from there, so loot 2-3 land tiles
away costs no sailing detour) and the **reference stop** when it is far (it
sails to the sea cell nearest the loot, as today, and works on arrival). A
plain SailTo to the water stops the ship; the player then taps the loot. Rowing
and walking are slower than a ship sails, so trip time follows the real
distances. Done when `tools/test.sh` passes at each task's merge. Human gate:
none (the owner judges the feel in Playtest).

Layers as in CLAUDE.md: `src/map` knows nothing of `src/sim`; `src/ai` and
the sim ask the same pure planner; presentation reads state only.

## Rules

### Terms

- **Site**: a wreck, wood crate or treasure spot. Fish are not sites: they are
  taken by sailing over them, unchanged (no stop, no boat, no walk).
- **Target tile**: the site's `tile` (wreck: a SAND tile; crate and treasure:
  SAND or GRASS). **Island**: the `map.islands` entry holding that tile.
- **Candidate** (`BeachOption`): a triple (stop cell, beach tile, route) with
  - beach tile: a SAND tile of the same island whose `LandPath` steps to the
    target tile (`walk`, the real path over non-ROCK land, never a straight
    line) are <= the site's cap: wreck 0 (its own tile only), wood
    `MapRules.CRATE_MAX_WALK` (3), treasure `TREASURE_MAX_WALK` (8);
  - stop cell: a **legal stop** (below) with `BoatPath.tiles(stop, beach)`
    (`boat`) from 1 to `MapRules.MAX_BOAT_TILES` (4);
  - `trip_ticks` = fixed work + `2 * boat * ROW_TICKS_PER_TILE` +
    `2 * walk * WALK_TICKS_PER_TILE` (the existing helpers).
- **Legal stop**: an open cell (`Passability.is_open`), not a dock or pier
  cell, inside the map edge ring, outside home waters (`HomePlacer.HOME_RADIUS`
  of a home dock), at least `LOOT_DOCK_MIN_CHEBYSHEV` from every dock. Same
  rules `BeachScan.legal_stops` uses today (the dock rule lives in
  `BeachScan.free_index`), as a per-cell predicate `BeachScan.is_legal_stop(map,
  cell)`. Reachability from home dock 0 is not
  part of it: the ship's own reach is tested at order time.

### Choosing the beaching cell

**Close** = the distance from `ship.position` to the centre (`t + 0.5`) of any
tile of the site's island is `<= MapRules.DIRECT_CONTACT_TILES` = 8.0 (exactly
8.0 counts). One function, `BeachPlanner.is_close(map, island, pos)`, used by
the picker, the sim and the AI; measured at command time, ship stopped or
moving; vision and fog play no part (owner 2026-12-20).

- **Close**: `BeachPlanner.pick` orders candidates by (squared distance ship
  cell to stop, `trip_ticks`, stop y, stop x, beach y, beach x), lowest first:
  nearest stop by straight line from the ship; the walk and row that follow are
  real `LandPath` and `BoatPath` lengths. The first candidate the ship can reach
  wins (reachability by one `DistanceField` flood from the ship cell, not a path
  search per candidate); none reachable gives `unreachable`.
- **Far**: the plan is the **reference stop** (the site's stored `landing` or
  `access`, `beach`, `boat_tiles`, `walk_tiles`; always a legal candidate), so
  the ship sails there and works on arrival as today. Unreachable gives
  `unreachable`.
- No `not_close` rejection: close or far only chooses the plan, so a far tap
  never fails (and there is no race between picking and running).

### Interaction model (who sends what)

- **Tap the water**: plain `SailTo`. The ship stops; tap the loot from there.
- **Tap loot** (beach, X, crate or wreck: the site tile, or a treasure's
  beach): always a `WorkSiteCommand`. The sim makes it the direct route when
  close, the reference stop when far. Fog rules for what may be tapped are
  unchanged (wrecks and crates only on revealed cells, known treasure under
  fog); `CommandSystem` has no fog check for wrecks and crates, the picker and
  the AI enforce it.

### Order lifecycle

1. `WorkSiteCommand` (new, `src/core/work_site_command.gd`, type string
   `"work_site"`, a `ShipCommand` with captain, ship and tick as every command):
   `site_kind` (`"wreck"`, `"crate"`, `"treasure"`), `site_id`. `from_dict`
   returns null for an unknown kind, a missing id, or a non-integer id.
2. `CommandSystem` rejects, in order: `unknown_site` (no such wreck, crate or
   spot, or a crate that is fish or absent); `not_known` (treasure the captain
   has not revealed); `no_stop` (no candidate); `unreachable`. On success it
   sets the path to the stop (reuse `_sail_to`'s path code; a ship already on
   its stop keeps the one-cell path `_without_own_cell` leaves, and works on
   the next tick), sets `order_kind = WORK` and stores the **work plan**.
3. Plan (`Ship.work`, serialised in the order dict only when set):
   `site_kind`, `site_id`, `stop` (cell), `beach`, `boat_tiles`, `walk_tiles`. It is fixed at order time; the sim does not re-plan.
4. On arrival (path empty; `MovementSystem` clears only a SAIL order, so WORK
   survives) the ship is stopped on `plan.stop`: `SalvageSystem`
   works the planned site only (no search of sites by landing cell). Total
   ticks: `salvage_ticks(boat)`, `fetch_ticks(walk, boat)`, `dig_ticks(walk,
   boat)` from the plan, then the existing `VoyageBonuses.scale` for salvage.
   The ship's action record keeps `action_landing` = the stop cell.
5. Completion clears the action and the work plan (the order is done).
6. **What clears `work`** (via `Ship.clear_order`): `CommandSystem._sail_to` and
   `_claim`, which set paths directly today, must each clear it; Cancel;
   drenching (`PaintRules` already calls `clear_order`); completion; the gone
   rule below. `TargetCommand` and `BuyShipCommand` keep the plan (they do not
   move the ship). A plain SailTo works nothing: ships no longer work loot by
   merely stopping on a cell.

### Timer: the stop timer is the real trip

The ship's timer is still one simulated counter (`action_progress_ticks` of
`action_total_ticks`) while the ship is stopped; boat and crew are
presentation. Boat and walk length come from the plan, so the time rises with
distance and the earlier "3 s / 0.5 s per tile" numbers go. Resets as before:
leaving the stop cell, a new order, dock work, target gone or not fitting.
Progress is not kept across a reset. A stop cell is never a home dock, so
`DockWork.pending` is false while working; precedence is unchanged.

### Speeds

In ticks per tile (20 ticks per second), replacing the 10 and 8:

| Constant | Ticks | Tiles/s | Share of a sloop (3.5) |
|---|---|---|---|
| `ROW_TICKS_PER_TILE` | 10 | 2.0 | 57% (slower than a galleon, 2.2) |
| `WALK_TICKS_PER_TILE` | 20 | 1.0 | 29% |

Examples (`dig_ticks`): walk 3, boat 2: 60 + 120 + 40 = 220 ticks (11 s). The
longest allowed (walk 8, boat 4): 460 ticks (23 s). Wreck at boat 1: 80 (4 s).
Wood at walk 2, boat 1: 40 + 80 + 20 = 140 (7 s). Helpers keep their names.

### Edge cases

- **Two ships, one beach**: no exclusion. Both may share a stop cell and a
  site; each keeps its own timer and boat. First to finish wins: a crate or
  spot is gone for the other (its order is cleared at its next tick with
  `work_cancelled` reason `gone`, see Gone site); a wreck goes by lower ship id each tick as today and the other sees
  what is left, and its order clears if nothing fits.
- **Gone site** (crate taken or respawning, spot dug or forgotten, wreck empty
  or erased): `WorkOrders.run` goes in `Voyage.step` right after `CommandSystem`
  and before `MovementSystem`, so it sees this tick's commands and removals. For
  every ship with a plan whose site is gone it clears the plan and the action,
  clears the path (the ship stops where it is) and emits `work_cancelled`
  `{ship_id, reason: "gone"}` (for captions). It runs every tick, also on arrival.
- **Full hold (`no_space`)**: accepted at order time. `WorkOrders.run` applies
  today's fit rules: a wreck needs `has_loot_for(free)` (gold-only wrecks work
  with a full hold), a wood crate needs a free slot, treasure never blocks. A
  site that does not fit clears the plan with `work_cancelled` reason
  `"no_space"`, checked at order time (inside `CommandSystem`, on the tick the command is applied) and on arrival
  at the stop only: a hold that fills while sailing does not end the sail.
- **Drenched ship, banking**: a drenched ship drops its plan (clear_order);
  `DockWork` precedence is unchanged.
- **Unreachable or no candidate**: rejected as above; the AI skips the site.
- **Loot on another island than the ship**: same order; close or far is
  measured to that island.
- **Home waters**: stops stay out of home waters, so no ship works loot from
  beside another captain's dock.

## Map and data

Map generation does not change; no map version bump; embedded replay maps stay
valid. The site fields `landing` (`WreckSite`, `BeachCrateSite`), `access`
(`TreasureSite`), `beach`, `boat_tiles`, `walk_tiles` stay in the dicts as the
**reference stop**: the old fixed stop (least boat steps from the dock side, as M2d chose it). They are used only by generation, `MapValidator` and `MapFairness`; the
sim and AI read them only as the far-order plan and for scoring far options. Owner decided to keep the
validator rules on distinct landings, `LOOT_DOCK_MIN_CHEBYSHEV` from the
reference stop, the shared-landing rule and `BeachScan.distinct_stops`
capacity keep working unchanged. One new validator check per site: at least
one candidate exists (`BeachPlanner.candidates` not empty), which the
reference stop already satisfies, so it is a safety net, problem text "site %d
has no beaching candidate".

Sim state (`Wreck.landing`, `Crate.landing`, `TreasureSpot.access`,
`boat_tiles`, `walk_tiles`, `beach`) is unchanged and serialised as now. New
serialised state: `Ship.work` (in `to_dict`/`from_dict`, absent when unset so
old snapshots load) and `OrderKind.WORK`, **appended at the end** of the enum
(`NONE, SAIL, CLAIM, WORK`) so stored values keep their numbers.
`Ship.from_dict` accepts WORK and rejects: WORK without a plan, a plan without
WORK, an unknown site kind, `boat_tiles` outside 1..4, negative walk, `stop` or
`beach` out of bounds. `state_hash` includes the plan. Presentation reads
`ship.work`; it computes nothing the sim has not decided. `Observation` gains,
per own ship, `work_kind` and `work_id` (empty and -1 without a plan) and keeps
`landing` and `access` as the reference stop.

## New code

- `src/map/beach_planner.gd` (`BeachPlanner`, pure, static): `candidates(map,
  site_tile, cap_walk) -> Array[BeachOption]` in stable order
  (beaches by y then x, stops by boat steps then y then x; stops from a
  multi-source BFS of depth 4 over SEA cells from the beach's shore cells,
  using `BoatPath.STEPS`), `pick(candidates, from_cell, reachable:
  Callable) -> BeachOption` (null if none), `is_close(map, island, from_pos)` (distance rule above). `BeachOption` is a small `RefCounted` with the fields
  above, `to_dict`/`from_dict`. Reuses `Passability`, `LandPath.steps_from`
  (once per site, land set passed in), `BoatPath`, `BeachScan`.
- `src/map/beach_scan.gd`: add `is_legal_stop(map, cell)`.
- `src/core/work_site_command.gd` (+ `.uid`), registered where commands are
  decoded (`Command.from_dict` and replay loading).
- `src/sim/work_orders.gd`: plan set-up (called by `CommandSystem`) and the per-tick gone and `no_space` checks.
- `src/sim/ship.gd`: `OrderKind.WORK`, work plan, `clear_order`, `to_dict`,
  `from_dict`.
- Edited: `src/core/sim_constants.gd`, `src/sim/command_system.gd`,
  `src/sim/salvage_system.gd` (planned site only; `_find_*` by landing
  removed), `src/sim/voyage_state.gd` (validation of ship `work`). The wreck's
  map-piece reveal (`TreasureReveal.reveal_nearest` from `wreck.landing`) keeps
  using the reference stop, so no extra rule change.

## OrderPicker

`src/sim/order_picker.gd`: `_loot_landing` and `_known_treasure_access` become
`_loot_site` (kind and id of a revealed wreck with loot, a present beach crate,
or a known undug treasure spot whose tile or beach is `cell`). `pick` returns
a `WorkSiteCommand` for it, close or far (the sim decides the plan). Water,
fish and everything else are unchanged. No override UI: the choice is which
thing the player taps. Presentation only needs the tap to land on the loot or
on the water.

## AI

- `AICaptain.decide`/`build_options` (`src/ai/ai_captain.gd`): the crate,
  wreck and treasure options keep their kinds; the option `cell` is the plan
  stop for scoring (close: `BeachPlanner.pick` from the ship cell with one
  `DistanceField` flood per decision; far: the reference stop), `work_s` from
  the plan's `boat` and `walk` via `OptionScorer.salvage_work_s`,
  `crate_work_s`, `dig_work_s` (no signature change). Candidates are cached per
  site id for the voyage.
- The order is a `WorkSiteCommand` for these three kinds. `AiOption.same_as`
  compares them by site (kind, id), not by cell, because the plan stop moves
  with the ship. A command is sent only when the ship's observed work plan
  (`work_kind`, `work_id`) is not already that site; the "already there"
  `continue` near line 145 skips ships whose plan or running action names the
  site, so progress is never reset by a repeated decision.
- Target keys stay `kind:id`, so two ships of a captain never chase one site;
  they may stand on one cell. `unreachable` and `no_stop` skip the site.
- `ai_path.gd`/`ai_voyage.gd` need no change beyond helper use. 

## Files by task

**LOOT-2 (sim, map, ai, tests; Sonnet, full-Opus review)**:
`src/core/sim_constants.gd`, `src/core/work_site_command.gd`,
`src/core/command.gd` (decode), `src/map/map_rules.gd`,
`src/map/beach_scan.gd`, `src/map/beach_planner.gd`, `src/map/beach_option.gd`,
`src/map/map_validator.gd`, `src/sim/ship.gd`, `src/sim/command_system.gd`,
`src/sim/work_orders.gd`, `src/sim/salvage_system.gd`, `src/sim/voyage.gd`
(step order), `src/sim/order_picker.gd`, `src/sim/voyage_state.gd`,
`src/ai/observation.gd`, `src/ai/ai_option.gd`, `src/ai/ai_captain.gd`,
`src/ai/option_scorer.gd` (only if needed). `src/sim/replay.gd` needs no
change (commands decode through `Command`). Fixtures and scripts:
`tests/fixtures/scripted_voyage.gd`, `fleet_voyage.gd`, `valid_map_builder.gd`,
`tests/unit/sim/sim_helpers.gd` (helper issuing a `WorkSiteCommand` and running
until done), tool scripts that sail to landings.

**LOOT-3 (presentation, Sonnet, light review)**:
`presentation/voyage/shore_trip.gd` (plan from `ship.work`; `row_frac` and
`walk_frac` from the new constants over the real total; the boat follows the
`BoatPath` route and the crew the `LandPath` route, not a straight lerp),
`boat_trip.gd` (target offset from the plan's beach), `boat_view.gd`,
`crew_view.gd`/`crew_trip.gd` only where they read site landing data,
`route_line.gd` (a work order shows the planned stop), tap hit areas so the
beach, X, crate and wreck are tappable apart from the water (`loot_markers.gd`,
`loot_layer.gd`, voyage input), `caption_planner.gd` for `work_cancelled`. No
simulation change.

## Tests (names state behaviour)

`tests/unit/map` (`test_beach_planner.gd`, `test_beach_scan.gd`,
`test_map_validator.gd`):
`test_pick_takes_nearest_stop_by_straight_line_then_trip_ticks_then_lowest_y_then_x`,
`test_pick_skips_an_unreachable_stop`,
`test_walk_uses_land_path_not_straight_line`,
`test_candidates_stay_within_walk_cap_and_boat_cap`,
`test_wreck_candidates_use_only_its_own_beach_tile`,
`test_candidates_exclude_docks_piers_home_waters_and_dock_chebyshev`,
`test_planner_is_deterministic_for_the_same_map`,
`test_reference_stop_is_always_a_candidate_in_generated_maps` (1,000 seeds),
`test_is_close_at_exactly_eight_tiles_and_not_beyond`,
`test_is_close_measures_to_tile_centres_of_the_sites_own_island`,
`test_validator_reports_site_with_no_candidate`.

`tests/unit/core` and `tests/unit/sim`:
`test_work_site_command_round_trips`,
`test_work_site_command_from_dict_rejects_bad_kind_or_id`,
`test_work_site_rejects_unknown_site_unknown_treasure_and_unreachable`,
`test_close_work_order_plans_the_nearest_straight_line_stop`,
`test_far_work_order_plans_the_reference_stop_and_works_on_arrival`,
`test_ship_on_its_stop_works_on_the_next_tick`,
`test_no_stall_at_the_reference_stop_after_a_far_order`,
`test_plain_sail_to_a_stop_cell_works_nothing`,
`test_work_total_ticks_follow_the_plan_boat_and_walk`,
`test_row_and_walk_are_slower_than_sailing` (against sloop and galleon),
`test_dig_tick_examples_220_and_460`,
`test_gone_site_cancels_plan_stops_ship_and_emits_event`,
`test_forgotten_treasure_cancels_the_order`,
`test_two_ships_on_one_stop_cell_second_finds_crate_gone`,
`test_two_ships_share_a_wreck_lower_id_first`,
`test_leaving_the_stop_resets_progress`,
`test_wood_with_a_full_hold_cancels_with_no_space`,
`test_dig_with_a_full_hold_still_works`,
`test_gold_only_wreck_is_salvaged_with_a_full_hold`,
`test_sail_to_claim_and_cancel_and_drench_clear_the_plan`,
`test_target_and_buy_ship_keep_the_plan`,
`test_arrival_keeps_a_work_order`,
`test_ship_work_plan_round_trips_and_old_ship_dicts_load`,
`test_ship_from_dict_rejects_work_without_plan_plan_without_work_and_bad_cells`,
`test_work_order_kind_value_is_appended_after_claim`,
`test_picker_tap_on_loot_sends_work_site_order_close_or_far`,
`test_picker_tap_on_water_near_loot_is_a_plain_sail_to`,
`test_picker_unrevealed_wreck_is_not_a_site`,
`test_picker_fish_is_still_a_sail_to`.
Updated existing: `test_salvage_system`, `test_shore_loot`, `test_rowing_time`,
`test_crate_system`, `test_loot_state`, `test_order_picker`, `test_dock_work`,
`test_fleet`, `test_serpent`, `test_determinism` (same seed and commands, one
hash; add a work-order voyage), and the AI tests that issued a SailTo to a
landing.

`tests/unit/ai`: `test_ai_sends_work_site_order_for_loot_options`,
`test_ai_does_not_resend_to_a_ship_already_working_the_site`,
`test_ai_progress_survives_repeated_decisions`,
`test_same_as_compares_work_options_by_site_not_cell`,
`test_ai_work_time_uses_the_planned_boat_and_walk`,
`test_observation_exposes_each_own_ships_work_plan`.
`tests/presentation/voyage`: `test_trip_phases_follow_plan_boat_and_walk_ticks`,
`test_trip_none_without_a_work_plan`, `test_boat_row_ends_at_the_plan_beach`,
`test_crew_follows_the_land_path_and_boat_the_boat_path`.

## Replays and determinism

Command and tick semantics change for loot, so replays that salvage, fetch or
dig differ. Re-record with `recorded_because` = "M2e dynamic beaching: work
orders, slower row and walk" every replay whose hash changes; expected
`m1_basic_loop` (embedded map unchanged, commands rewritten),
`m1_generated_map`, `m2b_fleet`, `m3_ai_voyage`, probably the four `m4_*`.
Log per replay in `decisions.md` the results before and after (value and place
per captain), as in the M2d-T2b entry.

**Balance acceptance (LOOT-2)**: digs go from 284 to 460 ticks at most (+62%) and walks are twice as slow, so after the work re-run `tools/simulate.sh` (15 min, 100 voyages) and `tools/simulate.sh --economy`. Pass: max win <= 40%, last/first >= 40%, Turtle 3-8 banks per 5 min (option B), harbour full upgrade inside 5-8 h (base 5.20 h). On a miss, record `NEEDS_OWNER`, do not tune. Replay `format_version` stays 2: a new
command type is additive. `m2c.md` and `m2d.md` get a one-line pointer to this
spec; `docs/design.md` loot text is updated by the orchestrator.

## Numbers to log as orchestrator choices (decisions.md)

`ROW_TICKS_PER_TILE` 10 (2.0 tiles/s), `WALK_TICKS_PER_TILE` 20 (1.0),
`DIRECT_CONTACT_TILES` 8.0 (owner's 8, not fog based), kept caps `MAX_BOAT_TILES` 4,
`CRATE_MAX_WALK` 3, `TREASURE_MAX_WALK` 8, the tiebreak order, `work_cancelled` reasons `gone` and `no_space`, no ship
exclusion on a shared stop, generation
unchanged and no map version bump.

## Later

Walk cost is always the real `LandPath` length over non-ROCK land, never a
straight line, and the candidate comparison uses those
real lengths, so future terrain obstacles (rock ridges, lagoons that force a
longer walk; owner idea 2026-12-20) lengthen walks and change the choice
without a rule change. The obstacle generation itself is not specified here.

## Open for the owner

Resolved by the owner: tap target decides (no override UI), close = within 8
tiles, moving ships count, walk caps 3 and 8, distinct-landing rules kept on
the reference stop, dig times up to 23 s accepted. Still open:
1. **Gone site**: the ship stops where it is with a caption (recommended), or
   sails on to the stop.
