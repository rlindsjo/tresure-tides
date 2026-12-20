# M2e Dynamic beaching: technical spec (map, simulation, AI, presentation)

Written from `docs/status.md` rows LOOT-1 to LOOT-3 and the owner's decision of
2026-12-20 (`decisions.md`, "shore loot landing", with the "direct contact"
clarification and the later addition that the player can pick the behaviour).
It changes M2c/M2d: the fixed landing cell per loot site no longer decides
where a ship stops. Implementers build to this; reviewers check against it.
Every number is an orchestrator choice to log in `decisions.md` ("M2e dynamic
beaching") for the owner to judge in play.

Delivers: a ship works wrecks, wood crates and treasure from a **beaching cell**
chosen when the order is given. Two ways to choose it:
- **sail close** (far ships): the stop cell with the least row and walk, so the
  ship sails near the target and beaches there.
- **beach here** (ships in direct contact): the legal stop cell nearest to the
  ship by straight line, then row and walk from there, so loot 2-3 land tiles
  away costs no sailing detour.
The player may force either; by default the sim picks by distance. Rowing and
walking are slower than a ship sails, so the trip time follows the real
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

### Which way: the mode

`WorkSiteCommand.mode` is `auto` (default), `beach_here` or `sail_close`.
- `sail_close`: pick by (`trip_ticks`, squared distance ship cell to stop,
  stop y, stop x, beach y, beach x), lowest first. Least row and walk, so the
  ship goes near the target (what M2d did, but over every beach of the island).
- `beach_here`: pick by (squared distance ship cell to stop, `trip_ticks`,
  stop y, stop x, beach y, beach x), lowest first. Nearest stop by straight
  line from the ship (the owner's "straight path"); the walk and row that
  follow are real `LandPath` and `BoatPath` lengths.
- `auto`: `beach_here` if the ship is in **direct contact** with the site's
  island, else `sail_close`. Direct contact = Euclidean distance from the
  ship's position to the nearest tile of that island <= `DIRECT_CONTACT_TILES`
  = 8.0 (`MapRules`), measured at the tick the command runs. A ship stopped or
  working at the island is always inside it. Loot on another island than the
  ship's is `sail_close` unless that island is within 8 tiles too. The chosen
  mode is stored on the ship plan (`beach_here` or `sail_close`, never `auto`).

In both modes candidates are tried in that order and the first whose stop
cell the ship can path to (`NavGrid`, reuse of the order's own path search)
wins; none reachable gives the rejection `unreachable`. The planner never
looks at other ships or at fog. Two ships may stop on the same cell and work
the same site (see "Edge cases").

### Order lifecycle

1. `WorkSiteCommand` (new, `src/core/work_site_command.gd`, type string
   `"work_site"`, a `ShipCommand` with captain, ship and tick as every command):
   `site_kind` (`"wreck"`, `"crate"`, `"treasure"`), `site_id`, `mode` (key
   written only when not `auto`, so replays stay plain). `from_dict` returns
   null for an unknown kind or mode, a missing id, or a non-integer id.
2. `CommandSystem` checks, in order, with rejection events as for SailTo:
   `unknown_site` (no such wreck, crate or spot, or a crate that is fish or
   absent); `not_known` (treasure the captain has not revealed); `no_stop` (no
   candidate at all); `unreachable` (candidates exist, none pathable). On
   success it sets the ship's path to the stop cell (like SailTo), sets
   `order_kind = WORK` and stores the **work plan** on the ship.
3. Plan (`Ship.work`, serialised in the order dict only when set):
   `site_kind`, `site_id`, `stop` (cell), `beach`, `boat_tiles`, `walk_tiles`,
   `mode`. It is fixed at order time; the sim does not re-plan.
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
- **Other island**: `sail_close` unless within the direct-contact distance.
- **Home waters**: stops stay out of home waters, so no ship works loot from
  beside another captain's dock.

## Map and data

Map generation does not change; no map version bump; embedded replay maps stay
valid. The site fields `landing` (`WreckSite`, `BeachCrateSite`), `access`
(`TreasureSite`), `beach`, `boat_tiles`, `walk_tiles` stay in the dicts as the
**reference stop**: the `sail_close` best candidate for a ship coming from the
dock. They are used only by generation, `MapValidator` and `MapFairness`; the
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
  using `BoatPath.STEPS`), `pick(candidates, mode, from_cell, reachable:
  Callable) -> BeachOption` (null if none), `contact_mode(map, island,
  from_pos) -> String`. `BeachOption` is a small `RefCounted` with the fields
  above, `to_dict`/`from_dict`. Reuses `Passability`, `LandPath.steps_from`
  (once per site, land set passed in), `BoatPath`, `BeachScan`.
- `src/map/beach_scan.gd`: add `is_legal_stop(map, cell)`.
- `src/map/map_rules.gd`: `DIRECT_CONTACT_TILES = 8.0`.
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

`src/sim/order_picker.gd`: `pick` no longer sails to `landing`/`access`.
`_loot_landing` and `_known_treasure_access` become `_loot_site` (kind and id
of a revealed, loot-bearing wreck, a present beach crate, or a known undug
treasure spot, on `cell`, for treasure also its beach cell); `pick` returns a
`WorkSiteCommand` with `mode = auto`. New `pick_mode(state, captain_id,
ship_id, cell, mode) -> Command` for an explicit mode (null if `cell` is not a
site). Fish and everything else are unchanged. Fog rules unchanged: wrecks and
crates only on revealed cells, known treasure under fog. Presentation calls
`pick_mode` for the override (Open 1); the default tap stays `auto`.

## AI

- The AI sends `WorkSiteCommand` with `mode = auto` (no override), so it
  follows the same close/far rule as the player's default and a close crew
  walks. The player's explicit modes are for the player only.
- `AiCaptain` target building (`ai_captain.gd`, the crate, wreck and treasure
  loops): the option `cell` is the planned stop for that ship, from
  `BeachPlanner.pick(candidates, contact_mode, ship_cell, nav reach)`; `work_s`
  from the plan's `boat` and `walk` via `OptionScorer.salvage_work_s`,
  `crate_work_s`, `dig_work_s` (follow the new tick constants; no signature
  change). Candidates are cached per site id for the voyage (they depend only
  on the map); the pick is per ship per decision.
- Target keys stay `kind:id`, so two ships of a captain never chase one site;
  they may stand on one cell. `unreachable` or `no_stop` skip the site for
  that decision.
- `ai_path.gd` and `ai_voyage.gd` issue `WorkSiteCommand` where they issued the
  SailTo to a landing. `FleetPlanner` and `Observation` need no new fields.
- Expected effect: nearby loot is cheaper; `tools/simulate.sh` is re-run and
  the summary logged (no tuning in this task).

## Files by task

**LOOT-2 (sim, map, ai, tests; Sonnet, full-Opus review)**:
`src/core/sim_constants.gd`, `src/core/work_site_command.gd`,
`src/core/command.gd` (decode), `src/map/map_rules.gd`,
`src/map/beach_scan.gd`, `src/map/beach_planner.gd`, `src/map/beach_option.gd`,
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
`test_sail_close_picks_least_trip_ticks_then_distance_then_lowest_y_then_x`,
`test_beach_here_picks_nearest_stop_by_straight_line`,
`test_beach_here_skips_a_stop_the_ship_cannot_reach`,
`test_walk_uses_land_path_not_straight_line`,
`test_candidates_stay_within_walk_cap_and_boat_cap`,
`test_wreck_candidates_use_only_its_own_beach_tile`,
`test_candidates_exclude_docks_piers_home_waters_and_dock_chebyshev`,
`test_auto_is_beach_here_within_eight_tiles_of_the_island`,
`test_auto_is_sail_close_beyond_eight_tiles_and_on_another_island`,
`test_planner_is_deterministic_for_the_same_map`,
`test_reference_stop_is_always_a_candidate_in_generated_maps` (1,000 seeds),
`test_validator_reports_site_with_no_candidate`.

`tests/unit/core` and `tests/unit/sim`:
`test_work_site_command_round_trips_and_omits_auto_mode`,
`test_work_site_command_from_dict_rejects_bad_kind_or_mode`,
`test_work_site_rejects_unknown_unrevealed_and_unreachable_sites`,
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
`test_picker_default_tap_on_loot_sends_auto_work_order`,
`test_picker_explicit_mode_is_kept`,
`test_picker_unrevealed_wreck_is_not_a_site`,
`test_picker_fish_is_still_a_sail_to`.
Updated existing: `test_salvage_system`, `test_shore_loot`, `test_rowing_time`,
`test_crate_system`, `test_loot_state`, `test_order_picker`, `test_dock_work`,
`test_fleet`, `test_serpent`, `test_determinism` (same seed and commands give
one hash; add a work-order voyage), `test_replay`, and the AI tests that
issued a SailTo to a landing.

`tests/unit/ai`: `test_ai_sends_auto_work_orders`,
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
`DIRECT_CONTACT_TILES` 8.0 (the owner's about 8), kept caps `MAX_BOAT_TILES` 4,
`CRATE_MAX_WALK` 3, `TREASURE_MAX_WALK` 8, the mode tiebreak orders, no ship
exclusion on a shared stop, `work_cancelled` reason codes, generation
unchanged and no map version bump.

## Later

Walk cost is always the real `LandPath` length over non-ROCK land, never a
straight line, and the "beach here" versus "sail close" comparison uses those
real lengths, so future terrain obstacles (rock ridges, lagoons that force a
longer walk; owner idea 2026-12-20) lengthen walks and change the choice
without a rule change. The obstacle generation itself is not specified here.

## Open for the owner

1. **How the player overrides the mode** (touch, no clutter). (a) Tap = auto;
   a second tap on the same loot while the order is active flips the mode.
   (b) Long press on the loot opens a two-icon bubble: "beach here" or "sail
   close". (c) Always show the bubble on a tap. Recommendation: (b), default
   tap unchanged; the route line previews the beach and a small boat icon
   shows the mode after the order. (a) is hard to discover, (c) adds a tap.
2. **Keep the old validator rules on distinct landings and dock distance on
   the reference stop?** Recommendation: keep for now; maps and seeds stay
   identical (no map version bump, embedded replay maps valid). Relaxing it
   changes every generated map and is a later step.
3. **Walk caps in `beach_here`**: keep wood 3 and treasure 8 (recommended, so
   a treasure is never a long hike), or allow longer walks on "beach here".
4. **Direct contact for a moving ship**: measured at command time from the
   ship's position, so a ship sailing past within 8 tiles counts
   (recommended; simple, deterministic), or only when stopped.
5. **Target taken en route**: the ship stops where it is (recommended; a
   caption tells why), or sails on to the stop.
6. **Total times**: a deep dig can now take 23 s. Accept, or lower
   `TREASURE_MAX_WALK` in a later tuning.
