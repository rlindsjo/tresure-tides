# M2c Shore loot, Session 1: technical spec (simulation and tests)

Written from `docs/status.md` "M2c plan", `design.md` "Loot" and the owner's
rulings of 2026-12-06 (`decisions.md`, "Shore loot"; they override older text).
Implementers build to this; reviewers check against it and `design.md`.
Session 1 changes `src/` and tests only. Presentation is Session 2.

Delivers: loot lies on beaches, ships stop on the sea beside it and fetch it,
treasure may lie inland and takes longer the farther the crew walks, fish stay
at sea. Done when `tools/test.sh` passes (unit, map-validity, determinism,
replays). Human gate: none (Playtest 1b follows Session 2).

## Ground rules

- All earlier rules hold (CLAUDE.md, m1/m2/m2b specs). Boats and crew are not
  simulated: the rule is the ship's stop timer (owner). Presentation draws them.
- **Beach tile**: a SAND tile of an island in `map.islands` (home islands are
  not in that list, so they are never scanned) with at least one orthogonal
  neighbour that is a sea cell reachable from home dock 0 and outside home
  waters (the placer's existing open-sea set).
- **Landing cell**: the sea cell beside a beach tile, the first qualifying
  orthogonal neighbour in the order N, E, S, W. A ship works only while
  stopped exactly on the landing cell (`ship.cell()`). The generator's
  neighbour order therefore **changes** from `SitePlacer._AROUND` (E, W, S, N)
  to N, E, S, W for landing cells (the harbour-option scan may keep its own).
- **Distinct landings**: wreck landings, treasure `access` cells and
  beach-crate landings are pairwise distinct, and distinct from fish cells,
  home docks and harbour docks, so one stopped ship never has two sites.

## Numbers (constants in `src/core/sim_constants.gd`, 20 Hz)

| Constant | Ticks | Seconds | Use |
|---|---|---|---|
| `BEACH_CRATE_FETCH_TICKS` | 40 | 2.0 | fetch a wood crate |
| `DIG_BASE_TICKS` | 60 | 3.0 | dig at the X (the old dig time) |
| `WALK_TICKS_PER_TILE` | 10 | 0.5 | per land tile walked, charged each way |
| wreck salvage | 60 | 3.0 | existing `SalvageSystem.WORK_TICKS`, unchanged |
| crate respawn | 300 | 15.0 | existing `CrateSystem.RESPAWN_TICKS`, wood and fish |

`SimConstants.dig_ticks(walk_tiles) -> int` = `DIG_BASE_TICKS + 2 * walk_tiles
* WALK_TICKS_PER_TILE`. Walk distance = number of 4-neighbour steps over
non-ROCK land tiles (SAND, GRASS) from the landing beach tile to the treasure
tile (0 if the treasure lies on the beach tile), counted round trip. So a
beach X takes 3 s as before, an X 4 tiles inland 7 s, the longest allowed
(`MapRules.TREASURE_MAX_WALK = 8`) 11 s. Logged in `decisions.md` as
"orchestrator choice, tune in Playtest 1b".

## T2 Map generation and validation (src/map, tests/unit/map)

**Data.**
- `WreckSite`: `tile` is now a beach tile (SAND); new `landing: Vector2i`
  (sea). Dict gains `"landing"`.
- `TreasureSite`: `tile` may be any SAND or GRASS tile of a `map.islands`
  island. `access` stays and now means the **landing cell** (sea, beside
  `beach`). New `beach: Vector2i` (SAND, the landing beach) and `walk_tiles:
  int` (computed at generation, re-checked by the validator). Dict gains
  `"beach"`, `"walk_tiles"`. `tile == beach` is the old beach case.
- New `BeachCrateSite` (`src/map/beach_crate_site.gd`): `id`, `tile` (beach),
  `landing`; `to_dict`/`from_dict` (null on malformed).
- `SeaMap`: new `beach_crates: Array[BeachCrateSite]` (ids from 0, in order),
  in `to_dict`/`from_dict`. `crate_points` now means **fish patch points**
  (sea cells; format unchanged). Old-format maps are not migrated.
- New `LandPath` (`src/map/land_path.gd`): `find(map, from, to) ->
  Array[Vector2i]` (4-neighbour BFS over non-ROCK island land, neighbour order
  N, E, S, W, empty if none) and `walk_tiles(map, beach, tile) -> int` (-1 if
  unreachable). Used by generator, validator and presentation (crew path).

**MapRules** (new): `FISH_POINTS_MIN/MAX = 6/10` (replace `CRATE_POINTS_*`),
`BEACH_CRATES_MIN/MAX = 8/12`, `TREASURE_MAX_WALK = 8`.

**Placement (SitePlacer, CratePlacer, SiteWriter).**
- Wrecks: each is a (beach tile, landing) pair from the beach list; the
  hill-climb moves a wreck to another pair instead of a random sea cell. The
  loot cell for fairness is the landing cell.
- Treasure: candidates are SAND/GRASS tiles within `TREASURE_MAX_WALK` land
  steps of some beach tile. Its landing beach is chosen among beach tiles
  whose landing passes the dock distance and is not taken by another site:
  fewest `LandPath` steps to the treasure tile, ties by lowest y then x. A
  tile with no such beach is not a candidate. Loot cell is the landing cell.
  Count rule kept (pieces + 1 to 2).
- Beach crates (CratePlacer, after balancing): beach tiles not used by a wreck
  or treasure tile, shuffled, Chebyshev spacing 3 then 1 then 0 as today, count
  `BEACH_CRATES_MIN..MAX` from the rng.
- Fish patches: reachable sea cells off every site cell, as today's crates
  (`SPACING`), count `FISH_POINTS_MIN..MAX`.
- The placer filters candidates so all landings (wreck, crate, treasure
  `access`) are pairwise distinct and distinct from fish cells, home docks and
  harbour docks. Wreck, crate and treasure land tiles are distinct from each
  other. The placer never emits shared landings (the validator rejects them);
  the simulation's wreck > crate > treasure order is defensive only.

**Validator.** New problems, each with a test: wreck tile not SAND or not
beside its landing; landing not sea, not orthogonally adjacent, or not
reachable from dock 0 (landings are `SiteCell`s with `must_reach`, land tiles
`must_reach=false`); beach crate tile not SAND or not in a `map.islands` island
(so a home island fails); treasure `beach` not SAND or not orthogonally beside
`access`, `tile` not SAND/GRASS, `walk_tiles` differing from
`LandPath.walk_tiles`, -1, or `> TREASURE_MAX_WALK`; duplicate beach-crate
ids; count ranges for fish points and beach crates; land-tile distinctness;
**shared landing** (new problem: two sites' landing cells equal, or a landing
equal to a fish cell, home dock or harbour dock).
The old "treasure tile is not sand" check becomes "not SAND or GRASS".

**Dock distance** (`LOOT_DOCK_MIN_CHEBYSHEV = 2`, measured from the sea
**landing cell**): wreck and treasure landings against every home dock and
harbour dock (as today); beach-crate landings and fish points against home
docks only (as floating crates today).

**Fairness** (`MapFairness.loot_sites`): sea distance from each home dock to
the **landing cell** of every wreck and treasure spot, plus harbour docks
(today's set with landings replacing wreck/access cells). Beach crates and fish
are not in fairness, as floating crates never were. Dig walk time is not
counted. Ratio limit unchanged.

**Tests** (`test_site_placer`, `test_crate_placer`, `test_site_writer`,
`test_map_validator`, `test_map_fairness`, `test_map_validity`,
`test_wreck_site`, `test_treasure_site`, `test_sea_map`, new
`test_beach_crate_site`, `test_land_path`):
`test_wrecks_lie_on_sand_beside_their_landing`,
`test_beach_crates_lie_on_sand_with_an_orthogonal_landing`,
`test_no_beach_crate_or_wreck_on_a_home_island`,
`test_fish_points_are_reachable_sea`,
`test_treasure_walk_tiles_match_land_path`,
`test_treasure_may_lie_inland_within_max_walk`,
`test_land_path_avoids_rock_and_sea`,
`test_land_path_is_deterministic_and_empty_when_unreachable`, one validator
test per new problem above, `test_landing_too_close_to_dock_is_rejected`,
`test_fairness_measures_wreck_landing_not_the_sand_tile`,
`test_shared_landing_is_rejected`,
`test_generated_landings_are_pairwise_distinct`,
`test_treasure_landing_beach_is_the_nearest_free_one`,
`test_sea_map_round_trips_beach_crates`, from_dict null cases, and
`test_map_validity` passes for 1,000 seeds (same seed twice gives an identical
map dict). Update `tests/fixtures/valid_map_builder.gd` and
`tests/unit/map/map_fixtures.gd`: beach wrecks, beach crates, fish points and
one inland treasure, still valid.

**Map piece (T2).** Wrecks now lie on sand, so T2 fixes the reveal:
`SalvageSystem._finish_wreck` calls `TreasureReveal.reveal_nearest(...,
wreck.landing, ...)`, not `wreck.tile` (land now, so `DistanceField` gives
INF), and `FleetVoyage._revealed_spot` takes `wreck.landing` too. Test
`test_map_piece_from_beached_wreck_reveals_nearest_spot` (in
`tests/unit/sim/test_salvage_system.gd`).

**Replays (T2).** T2 updates the scripts its change breaks
(`tests/fixtures/scripted_voyage.gd`, `tests/fixtures/fleet_voyage.gd`: they
must sail to landing cells; waits are in T3) and re-records the replays its
change breaks (`m1_generated_map`, `m1_basic_loop` through the fixture map,
and `m2b_fleet`), each with a logged reason, so `tools/test.sh` passes at the merge. Reason
text: "M2c shore loot: beach wrecks and crates, fish patches, inland treasure".

## T3 Simulation rules (src/sim, src/core, tests/unit/sim)

**State.**
- `Crate`: `tile` (sea for fish, beach for wood), new `landing: Vector2i`
  (`== tile` for fish), `kind` fixed per source, never random (fish points
  "fish", beach crates "wood"). `is_beach() -> bool` is `landing != tile`.
  Respawn keeps the kind and draws nothing from the rng. `Voyage._add_loot`:
  fish crates ids 0..F-1 from `crate_points`, beach crates next, in map order.
- `Wreck`: new `landing`. `TreasureSpot`: new `beach`, `walk_tiles`; `access`
  is the landing cell. All in `to_dict`/`from_dict` (null if missing or
  malformed; `TreasureSpot.from_dict` also rejects negative `walk_tiles`),
  hence in the state hash and snapshot. `Crate.from_dict` rejects a `kind`
  that does not match its source: fish needs `landing == tile`, wood needs
  `landing != tile` (a beach).
- `Ship.ActionKind`: add `FETCH` at the end (`NONE, SALVAGE, DIG, CLAIM, BANK,
  FETCH`); the `from_dict` range check moves to FETCH.
- `Ship` new fields: `action_total_ticks: int`, `action_landing: Vector2i`
  (the cell the action works from), `action_tile: Vector2i` (the land tile the
  boat or crew goes to: crate, wreck or treasure tile; `NO_CELL = (-1,-1)` for
  claim, bank and none). `advance_action(kind, target_id, total_ticks, tile :=
  NO_CELL)` sets them when a new action starts (landing = `cell()`);
  `clear_action` resets total to 0 and both cells to `NO_CELL`. `to_dict`
  action becomes `{kind, target_id, progress_ticks, total_ticks, landing,
  tile}`; `from_dict` requires all, rejects negatives, non-cells, and
  `progress > total` while `kind != NONE`. `ClaimSystem` passes `CLAIM_TICKS`,
  `BankingSystem` passes `ITEM_TICKS`.

**Fish (CrateSystem.collect).** Unchanged: a ship whose cell is a present fish
crate's tile with a free slot takes it by sailing over, no stop needed. Beach
crates are skipped here.

**Fetch, salvage, dig (SalvageSystem; add `FETCH` to `OWN_ACTIONS`).** A
stopped ship on a landing cell works on one target per tick, chosen in this
order, each by lowest id: (1) a wreck with that landing that has loot for the
free slots (`has_loot_for`), (2) a present beach crate with that landing, if a
slot is free, (3) a known, undug treasure spot with that `access`.
- Wreck: `total = WORK_TICKS`; result unchanged (gold, what fits, map piece,
  erased when empty; events `wreck_salvaged`, `wreck_emptied`).
- Beach crate: `total = BEACH_CRATE_FETCH_TICKS`; on completion append
  `crate.kind` to cargo, `respawn_at = tick + RESPAWN_TICKS`, event
  `crate_collected {captain_id, ship_id, crate_id, kind, fetched: true}`
  (fish events get `fetched: false`).
- Dig: `total = SimConstants.dig_ticks(spot.walk_tiles)`; result unchanged
  (`TREASURE_GOLD`, `dug = true`, `treasure_dug`).
- The tick that brings progress to `total` completes (as `WORK_TICKS` today).
- Claims: `action_tile` stays `NO_CELL` for CLAIM. Presentation draws the claim
  boat to the existing flag tile rule in `presentation/voyage/loot_visibility.gd`
  (`_flag_cell`); no `src/` change.

**Interrupts and edges.** The action is cleared (progress back to 0) when: the
ship gets a SailTo or Claim order (it moves); it is off the landing cell for
any reason; the target vanishes, is taken or dug, or no longer fits (full
cargo for a crate; a wreck with nothing the ship can take); or dock work
becomes pending (existing rule, `DockWork` goes first). A ship that leaves and
returns restarts at 0, and a waiting ship restarts at 0 when a crate respawns.
`CancelCommand` only clears the order: it does not stop a ship that is already
working, and a ship stopped by cancel on a landing cell starts working. A
drench (M4) must call `clear_action()`; nothing in M2c drenches.

**Ties and order.** Ships iterate in ship id order. Two ships on one landing
both advance; the one reaching `total` first completes (same progress: lower
ship id). The other then finds the crate absent and clears its action (a wreck:
it sees what is left, as today). No new rng draws, so the same seed and
commands give the same hash.

**Tests** (`test_salvage_system`, `test_crate_system`, `test_ship`,
`test_loot_state`, `test_voyage`, `test_determinism`):
`test_beach_crate_fetch_completes_after_fetch_ticks` (not at tick 39, yes at 40),
`test_beach_crate_goes_to_cargo_and_respawns_after_15_seconds`,
`test_beach_crate_needs_a_free_slot_and_makes_no_progress_when_full`,
`test_ship_sailing_past_a_landing_cell_does_not_fetch`,
`test_ship_one_cell_off_the_landing_does_not_fetch`,
`test_new_sail_order_resets_fetch_progress`,
`test_returning_to_the_landing_restarts_the_fetch_at_zero`,
`test_cancel_does_not_interrupt_a_working_ship`,
`test_two_ships_on_one_beach_crate_lower_id_wins_a_tie`,
`test_earlier_ship_wins_beach_crate_and_loser_clears_its_action`,
`test_beached_wreck_salvage_takes_work_ticks_and_keeps_what_does_not_fit`,
`test_wreck_is_chosen_before_crate_before_treasure`,
`test_dig_ticks_is_base_plus_round_trip_walk` (walk 0, 1, 4, 8),
`test_inland_dig_completes_after_dig_ticks_for_its_walk`,
`test_unknown_or_dug_treasure_is_not_worked`,
`test_crate_from_dict_rejects_kind_that_does_not_match_its_source`,
`test_treasure_spot_from_dict_rejects_negative_walk_tiles`,
`test_dock_work_beats_fetch`, `test_fish_is_still_taken_by_sailing_over`,
`test_fish_kind_is_fixed_and_respawn_draws_no_rng`,
`test_action_progress_total_landing_and_tile_round_trip`,
`test_from_dict_rejects_progress_beyond_total`,
`test_state_hash_changes_with_action_progress`, and a determinism test with
two ships fetching on one landing.

**Replays and scripts (T3).** T3 updates the scripts its change breaks
(`ScriptedVoyage.generated_commands`, `FleetVoyage.commands`,
`_revealed_spot`) to sail to **landing cells** (`wreck.landing`, `spot.access`,
beach-crate landings, fish points) and wait `WORK_TICKS` for wrecks,
`dig_ticks(walk_tiles)` for treasure, `BEACH_CRATE_FETCH_TICKS` for beach
crates. It re-records every replay its change breaks (`m1_basic_loop`,
`m2b_fleet`, `m1_generated_map` again if needed), each with a logged reason,
so `tools/test.sh` passes at the merge. If no suitable loot exists the fleet
script returns empty and the test fails loudly, as now. Update the scripts'
comments.

## T4 OrderPicker tap targets (src/sim/order_picker.gd, tests)

`pick` tests the tapped `cell` in this priority, first match wins; things on
fogged cells are skipped, except known treasure as today:
1. a known, undug treasure spot whose `tile` **or** `beach` is `cell` →
   `SailTo(spot.access)`;
2. a wreck on `cell` with something left → `SailTo(wreck.landing)`;
3. a present beach crate on `cell` → `SailTo(crate.landing)` (a respawning
   crate is not a target: the tap falls through);
4. then the existing rules unchanged (own port, sailable cell, claim or sail
   to a harbour dock, `_sail_near`).
A tap on a landing cell is an ordinary sea tap (the ship works there by
itself); tapping fish sails to that cell as before. Tests:
`test_tap_beach_crate_sails_to_its_landing`,
`test_tap_wreck_sails_to_its_landing`,
`test_tap_inland_treasure_sails_to_its_landing`,
`test_tap_treasure_landing_beach_sails_to_its_landing`,
`test_treasure_beats_wreck_beats_crate_when_cells_overlap`,
`test_tap_respawning_crate_falls_through_to_nearest_sea`,
`test_tap_hidden_wreck_or_crate_does_not_reveal_it`,
`test_known_treasure_under_fog_still_works`,
`test_tap_for_another_captains_ship_gives_no_order`.

## T5 Replay check and hand-off (tests/replays, docs)

T2 and T3 already updated the scripts and re-recorded the replays they broke
(`m1_basic_loop`, `m1_generated_map`, `m2b_fleet`). T5 only:
- Checks the results: every re-record has a logged reason, and
  `test_replays.gd` still asserts the fleet purchase and banking.
- Explains old vs new per-captain results for each replay in the reason log;
  changes are expected and must be explained, not just accepted.
- `tests/replays/README.md`: mention landing targets and the re-records.
- Writes the Session 1 summary into the `status.md` notes: what Session 2
  draws (boat for CLAIM/FETCH/SALVAGE, crew path for DIG, beached wrecks, fish
  art, home pier with 1 to 3 dark crates) and the tap targets of T4.

## What presentation reads (Session 2)

`Crate.tile/landing/kind/is_present`, `Wreck.tile/landing`,
`TreasureSpot.tile/beach/access/walk_tiles/dug`, `Ship.action_kind /
action_progress_ticks / action_total_ticks / action_landing / action_tile`,
`LandPath.find` (crew path from `spot.beach` to `spot.tile`), events
`crate_collected` (`fetched`), `wreck_salvaged`, `treasure_dug`. Progress is
`progress_ticks / total_ticks`. The boat goes from the landing cell to
`action_tile` for FETCH and SALVAGE; crew walk the land path and back for DIG.
Session 2 should need no `src/` changes.

## Choices (small technical decisions made here)

- Treasure keeps the field name `access` for its landing cell; `beach` is new.
- Crates and fish stay out of fairness; fairness uses landing cells.
- Walk is 4-neighbour over non-ROCK land, round trip, in whole ticks.
- Work needs the ship stopped exactly on the landing cell (old wrecks allowed
  Chebyshev 1); target order wreck, crate, treasure.
- Counts: 6 to 10 fish points, 8 to 12 beach crates, max walk 8.
- Cancel does not interrupt work; only moving or a vanished target does.
- `m1_basic_loop` is re-recorded as well (its fixture map changes).
- Orchestrator choice: beach crates stay out of fairness, as floating crates
  never counted (revisit with M3 balance).
- Orchestrator choice: a drench resetting an action is deferred to the M4 spec;
  M2c only requires that M4 calls `clear_action()`.
- Dig walk time is deliberately left out of fairness.
- Landings are pairwise distinct; the treasure landing beach is the nearest
  free one by `LandPath` steps.

> M2e (`docs/specs/m2e.md`) replaces the fixed landing cells with work orders and a planned stop; read it for how ships beach now.
