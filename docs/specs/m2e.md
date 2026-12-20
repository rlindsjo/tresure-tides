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
means the **direct route**: the nearest legal stop to the ship by straight
line, then row and walk from there, so loot 2-3 land tiles away costs no
sailing detour. The "sail close" behaviour is simply a plain SailTo to the sea
(the ship stops), followed by the same order once the loot is in view. Rowing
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
  rules `BeachScan.legal_stops` uses today, as a per-cell predicate
  `BeachScan.is_legal_stop(map, cell)`. Reachability from home dock 0 is not
  part of it: the ship's own reach is tested at order time.

### Choosing the beaching cell (direct route only)

`BeachPlanner.pick` orders candidates by (squared distance ship cell to stop,
`trip_ticks`, stop y, stop x, beach y, beach x), lowest first: the nearest stop
by straight line from the ship (the owner's "straight path"); the walk and row
that follow are real `LandPath` and `BoatPath` lengths. The first candidate
whose stop cell the ship can path to (`NavGrid`, the order's own path search)
wins; none pathable gives the rejection `unreachable`. The planner ignores
other ships and fog. A far ship that sails to a stop cell far from the island
and then taps the loot gets the same rule from where it stopped, so "sail
close" is a player decision, not a planner mode.

### Interaction model (who sends what)

- **Far** (ship more than 8 tiles from the site's island): the player can see
  the island on the scrolled map, but the captain cannot. Tapping loot sails
  to the sea cell nearest to it: today's `SailTo` to the reference stop
  (`landing`, or `access` for treasure). No plan, no work. Tapping the sea is a
  plain SailTo. Fog rules for what may be tapped are unchanged (wrecks and
  crates only on revealed cells, known treasure under fog).
- **Close** (within 8 tiles): the tap decides. Tap the water: plain SailTo, the
  ship stops, the player then taps the loot. Tap the beach, X, crate or wreck
  (the site tile, or a treasure's beach): a `WorkSiteCommand`, the direct
  route.
- **"Close"** = Euclidean distance from the ship's position (stopped or
  moving) to the nearest tile of the site's island <= `MapRules.
  DIRECT_CONTACT_TILES` = 8.0, measured when the order is picked and again when
  the command runs. Pure helper `BeachPlanner.is_close(map, island, pos)`.
  Vision and fog play no part in it (owner 2026-12-20).

### Order lifecycle

1. `WorkSiteCommand` (new, `src/core/work_site_command.gd`, type string
   `"work_site"`, a `ShipCommand` with captain, ship and tick as every command):
   `site_kind` (`"wreck"`, `"crate"`, `"treasure"`), `site_id`. `from_dict`
   returns null for an unknown kind, a missing id, or a non-integer id.
2. `CommandSystem` checks, in order, with rejection events as for SailTo:
   `unknown_site` (no such wreck, crate or spot, or a crate that is fish or
   absent); `not_known` (treasure the captain has not revealed); `not_close`
   (the ship is farther than 8 tiles from the site's island at command time); `no_stop` (no
   candidate at all); `unreachable` (candidates exist, none pathable). On
   success it sets the ship's path to the stop cell (like SailTo), sets
   `order_kind = WORK` and stores the **work plan** on the ship.
3. Plan (`Ship.work`, serialised in the order dict only when set):
   `site_kind`, `site_id`, `stop` (cell), `beach`, `boat_tiles`, `walk_tiles`. It is fixed at order time; the sim does not re-plan.
4. On arrival (path empty) the ship is stopped on `plan.stop`: `SalvageSystem`
   works the planned site only (no search of sites by landing cell). Total
   ticks: `salvage_ticks(boat)`, `fetch_ticks(walk, boat)`, `dig_ticks(walk,
   boat)` from the plan, then the existing `VoyageBonuses.scale` for salvage.
   The ship's action record keeps `action_landing` = the stop cell.
5. Completion clears the action and the work plan (the order is done).
6. `SailToCommand` and every other order replace the plan (`clear_order`
   clears `work`). A plain SailTo to a cell works nothing: ships no longer work
   loot just by stopping on a cell. A ship sitting on a stop cell with a plan
   starts at once (a plan with an empty path).

### Timer: the stop timer is the real trip

The ship's timer is still one simulated counter (`action_progress_ticks` of
`action_total_ticks`) while the ship is stopped; boat and crew are
presentation. What changes is that boat and walk length come from the plan, so
the time rises with distance and the earlier "3 s / 0.5 s per tile" numbers go.
Resets as before: leaving the stop cell, a new order, dock work going first,
target gone or no longer fitting (wreck without loot for the free slots, crate
with no free slot). Progress is not kept across such a reset.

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
  spot is gone for the other (its order is cleared at its next tick, no
  event); a wreck goes by lower ship id each tick as today and the other sees
  what is left, and its order clears if nothing fits.
- **Target taken while en route**: each tick, before movement, `WorkOrders`
  clears the plan of any ship whose site is gone, dug, absent (crate
  respawning) or, for a wreck, empty; the ship's path is cleared too (it stops
  where it is, as after a CancelCommand) and a `work_cancelled` event
  `{ship_id, reason: "gone"}` is emitted for the captions. Treasure the
  captain forgets (respawn forgets) counts as gone.
- **Full hold**: accepted at order time (as a SailTo was); on arrival it
  clears the plan with reason `"no_space"` without starting.
- **Drenched ship, dock work, banking**: unchanged precedence (`DockWork`
  goes first and drops work in progress).
- **Unreachable or no candidate**: rejected as above; the AI skips the site.
- **Loot on another island than the ship**: the same order works only if the ship is within 8 tiles of that island, else it is rejected `not_close`.
- **Home waters**: stops stay out of home waters, so no ship works loot from
  beside another captain's dock.

## Map and data

Map generation does not change; no map version bump; embedded replay maps stay
valid. The site fields `landing` (`WreckSite`, `BeachCrateSite`), `access`
(`TreasureSite`), `beach`, `boat_tiles`, `walk_tiles` stay in the dicts as the
**reference stop**: the old fixed stop (least boat steps from the dock side, as M2d chose it). They are used only by generation, `MapValidator` and `MapFairness`; the
sim and AI stop reading them for orders. Recommended (see Open 2): the
validator rules on distinct landings, `LOOT_DOCK_MIN_CHEBYSHEV` from the
reference stop, the shared-landing rule and `BeachScan.distinct_stops`
capacity keep working unchanged. One new validator check per site: at least
one candidate exists (`BeachPlanner.candidates` not empty), which the
reference stop already satisfies, so it is a safety net, problem text "site %d
has no beaching candidate".

Sim state (`Wreck.landing`, `Crate.landing`, `TreasureSpot.access`,
`boat_tiles`, `walk_tiles`, `beach`) is unchanged and serialised as now. New
serialised state: `Ship.work` (above, in `to_dict`/`from_dict`, null on a bad
shape, absent when unset so old snapshots load) and the `WORK` order kind.
`from_dict` rejects: unknown site kind, `boat_tiles` outside 1..4, negative
walk, or a plan with no `stop` cell in bounds. `state_hash` includes the plan.
Presentation reads `ship.work` for beach, route and progress; it computes
nothing the sim has not decided. The AI `Observation` keeps `landing` and
`access` as the reference stop (used for nothing but fallbacks) and gains
nothing; the planner needs only the map.

## New code

- `src/map/beach_planner.gd` (`BeachPlanner`, pure, static): `candidates(map,
  site_tile, cap_walk, is_wreck) -> Array[BeachOption]` in stable order
  (beaches by y then x, stops by boat steps then y then x; stops from a
  multi-source BFS of depth 4 over SEA cells from the beach's shore cells,
  using `BoatPath.STEPS`), `pick(candidates, from_cell, reachable:
  Callable) -> BeachOption` (null if none), `is_close(map, island, from_pos)`. `BeachOption` is a small `RefCounted` with the fields
  above, `to_dict`/`from_dict`. Reuses `Passability`, `LandPath.steps_from`
  (once per site, land set passed in), `BoatPath`, `BeachScan`.
- `src/map/beach_scan.gd`: add `is_legal_stop(map, cell)`.
- `src/core/work_site_command.gd` (+ `.uid`), registered where commands are
  decoded (`Command.from_dict` and replay loading).
- `src/sim/work_orders.gd`: order set-up and the per-tick validation above.
- `src/sim/ship.gd`: `OrderKind.WORK`, work plan, `clear_order`, `to_dict`,
  `from_dict`.
- Edited: `src/core/sim_constants.gd`, `src/sim/command_system.gd`,
  `src/sim/salvage_system.gd` (planned site only; `_find_*` by landing
  removed), `src/sim/voyage_state.gd` (validation of ship `work`). The wreck's
  map-piece reveal (`TreasureReveal.reveal_nearest` from `wreck.landing`) keeps
  using the reference stop, so no extra rule change.

## OrderPicker

`src/sim/order_picker.gd`: `_loot_landing` and `_known_treasure_access` are
split by distance. In `pick`, for a tap on a wreck, present beach crate or
known undug treasure site (tile, or for treasure its beach): (1) ship within 8
tiles of the site's island (`BeachPlanner.is_close`) returns a
`WorkSiteCommand`; (2) otherwise today's `SailTo` to the reference stop
(`landing` or `access`, the sea nearest the site). Water and everything else
are unchanged, fish too. No `pick_mode`, no long press, no override UI: the
choice is which thing the player taps. Presentation only needs the tap to land
on the loot or on the water (LOOT-3 checks hit areas of beach, X, crate and
wreck).

## AI

- When the ship is within 8 tiles of the site's island
  (`BeachPlanner.is_close`, from the ship position and the map), the option cell is the planned stop
  from `BeachPlanner.pick(candidates, ship_cell, nav reach)` and the order is a
  `WorkSiteCommand`; else the option stays the reference stop and the order
  a `SailTo` (once within 8 tiles the next decision sends the work order). `work_s` from the plan's `boat` and `walk` via
  `OptionScorer.salvage_work_s`, `crate_work_s`, `dig_work_s` (follow the new
  constants; no signature change). Candidates are cached per site id for the
  voyage; the pick is per ship per decision.
- Target keys stay `kind:id`, so two ships of a captain never chase one site;
  they may stand on one cell. `unreachable`, `no_stop` and `not_close` skip
  the site for that decision.
- `ai_path.gd` and `ai_voyage.gd` issue the work order where they sailed to a
  landing and had line of sight. `FleetPlanner` and `Observation` need no new
  fields. `tools/simulate.sh` is re-run and the summary logged (no tuning).

## Files by task

**LOOT-2 (sim, map, ai, tests; Sonnet, full-Opus review)**:
`src/core/sim_constants.gd`, `src/core/work_site_command.gd`,
`src/core/command.gd` (decode),
`src/map/map_rules.gd` (`DIRECT_CONTACT_TILES`), `src/map/beach_scan.gd`, `src/map/beach_planner.gd`, `src/map/beach_option.gd`,
`src/map/map_validator.gd`, `src/sim/ship.gd`, `src/sim/command_system.gd`,
`src/sim/work_orders.gd`, `src/sim/salvage_system.gd`,
`src/sim/order_picker.gd`, `src/sim/voyage_state.gd`, `src/sim/replay.gd`
(command decode only), `src/ai/ai_captain.gd`, `src/ai/ai_path.gd`,
`src/ai/ai_voyage.gd`, `src/ai/option_scorer.gd` (only if needed). Fixtures and
scripts: `tests/fixtures/scripted_voyage.gd`, `fleet_voyage.gd`,
`valid_map_builder.gd`, `tests/unit/sim/sim_helpers.gd` (helper issuing a
`WorkSiteCommand` and running until done), tool scripts that sail to landings.

**LOOT-3 (presentation, Sonnet, light review)**:
`presentation/voyage/shore_trip.gd` (plan from `ship.work`; `row_frac` and
`walk_frac` from the new constants over the real total, as now),
`boat_trip.gd` (target offset from the plan's beach), `boat_view.gd`,
`crew_view.gd`/`crew_trip.gd` only where they read site landing data,
`route_line.gd` (a work order shows the planned stop and a beach marker), the
input glue for the override (voyage input, `loot_markers.gd`/`loot_layer.gd`
for the chooser), `caption_planner.gd` for `work_cancelled`. No simulation
change.

## Tests (names state behaviour)

`tests/unit/map` (`test_beach_planner.gd`, `test_beach_scan.gd`,
`test_map_validator.gd`):
`test_pick_takes_nearest_stop_by_straight_line_then_trip_ticks_then_lowest_y_then_x`,
`test_pick_skips_a_stop_the_ship_cannot_reach`,
`test_walk_uses_land_path_not_straight_line`,
`test_candidates_stay_within_walk_cap_and_boat_cap`,
`test_wreck_candidates_use_only_its_own_beach_tile`,
`test_candidates_exclude_docks_piers_home_waters_and_dock_chebyshev`,
`test_planner_is_deterministic_for_the_same_map`,
`test_reference_stop_is_always_a_candidate_in_generated_maps` (1,000 seeds),
`test_validator_reports_site_with_no_candidate`.

`tests/unit/core` and `tests/unit/sim`:
`test_work_site_command_round_trips`,
`test_work_site_command_from_dict_rejects_bad_kind_or_id`,
`test_work_site_rejects_unknown_unknown_treasure_not_close_and_unreachable`,
`test_work_order_sets_path_plan_and_order_kind`,
`test_ship_on_a_stop_cell_without_a_plan_works_nothing`,
`test_work_total_ticks_follow_the_plan_boat_and_walk`,
`test_row_and_walk_are_slower_than_sailing` (tiles/s from the constants
against sloop and galleon), `test_dig_tick_examples_220_and_460`,
`test_target_taken_en_route_clears_plan_and_stops_the_ship`,
`test_forgotten_treasure_cancels_the_order`,
`test_two_ships_on_one_stop_cell_second_finds_crate_gone`,
`test_two_ships_share_a_wreck_lower_id_first`,
`test_leaving_the_stop_resets_progress`, `test_dock_work_still_goes_first`,
`test_full_hold_clears_plan_with_no_space`, `test_new_sail_order_drops_plan`,
`test_ship_work_plan_round_trips_and_old_ship_dicts_load`,
`test_ship_from_dict_rejects_bad_work_plan`,
`test_picker_tap_on_loot_within_eight_tiles_sends_work_site_order`,
`test_picker_tap_on_loot_beyond_eight_tiles_sails_to_nearest_sea_cell`,
`test_picker_tap_on_water_near_loot_is_a_plain_sail_to`,
`test_picker_known_treasure_far_away_sails_to_its_reference_stop`,
`test_picker_close_is_measured_to_the_loots_own_island`,
`test_is_close_uses_ship_position_stopped_or_moving`,
`test_picker_unrevealed_wreck_is_not_a_site`,
`test_picker_fish_is_still_a_sail_to`.
Updated existing: `test_salvage_system`, `test_shore_loot`, `test_rowing_time`,
`test_crate_system`, `test_loot_state`, `test_order_picker`, `test_dock_work`,
`test_fleet`, `test_serpent`, `test_determinism` (same seed and commands give
one hash; add a work-order voyage), `test_replay`, and the AI tests that
issued a SailTo to a landing.

`tests/unit/ai`: `test_ai_sends_work_order_when_it_sees_the_site_else_sails`,
`test_ai_work_time_uses_the_planned_boat_and_walk`,
`test_ai_skips_site_with_no_pathable_candidate`.
`tests/presentation/voyage`: `test_trip_phases_follow_plan_boat_and_walk_ticks`,
`test_trip_none_without_a_work_plan`, `test_boat_row_ends_at_the_plan_beach`.

## Replays and determinism

Command and tick semantics change for loot, so replays that salvage, fetch or
dig differ. Re-record with `recorded_because` = "M2e dynamic beaching: work
orders, slower row and walk" every replay whose hash changes; expected
`m1_basic_loop` (embedded map unchanged, commands rewritten),
`m1_generated_map`, `m2b_fleet`, `m3_ai_voyage`, probably the four `m4_*`.
Log per replay in `decisions.md` the results before and after (value and place
per captain), as in the M2d-T2b entry. Replay `format_version` stays 2: a new
command type is additive. `m2c.md` and `m2d.md` get a one-line pointer to this
spec; `docs/design.md` loot text is updated by the orchestrator.

## Numbers to log as orchestrator choices (decisions.md)

`ROW_TICKS_PER_TILE` 10 (2.0 tiles/s), `WALK_TICKS_PER_TILE` 20 (1.0),
`DIRECT_CONTACT_TILES` 8.0 (owner's 8, not fog based), kept caps `MAX_BOAT_TILES` 4,
`CRATE_MAX_WALK` 3, `TREASURE_MAX_WALK` 8, the tiebreak order, no ship
exclusion on a shared stop, `work_cancelled` reason codes, generation
unchanged and no map version bump.

## Later

Walk cost is always the real `LandPath` length over non-ROCK land, never a
straight line, and the candidate comparison uses those
real lengths, so future terrain obstacles (rock ridges, lagoons that force a
longer walk; owner idea 2026-12-20) lengthen walks and change the choice
without a rule change. The obstacle generation itself is not specified here.

## Open for the owner

(The override UI is resolved: the tap target is the decision.)
1. **Keep the old validator rules on distinct landings and dock distance on
   the reference stop?** Recommendation: keep for now; maps and seeds stay
   identical (no map version bump, embedded replay maps valid).
2. **Walk caps**: keep wood 3 and treasure 8 (recommended), or allow longer.
3. **Target taken en route**: the ship stops where it is with a caption
   (recommended), or sails on to the stop.
4. **Total times**: a deep dig can take 23 s. Accept, or lower
   `TREASURE_MAX_WALK` later.
5. **Moving ships count**: "close" uses the ship's position even while it
   sails, so a ship passing within 8 tiles can be given the direct route
   (recommended; simple and deterministic).
