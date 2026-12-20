# M2d Shore rules: technical spec (map, simulation, presentation)

Written from `docs/status.md` rows M2d-T1 to T4 and the owner's rulings of
2026-12-06 and 2026-12-07 (`decisions.md`, "Shore loot: look now" and "Treasure
digs use the small-boat trip"; they override older text). Implementers build to
this; reviewers check against it. Every number below is an orchestrator choice
logged in `decisions.md` ("M2d shore rules") for the owner to review.

Delivers: ships keep one water tile from land (except at docks); narrow
channels close; every loot site still has a legal stop cell, which may lie
several tiles from the shore; the small boat rows that distance and the pirate
walks on; fetch, salvage and dig take rowing time both ways. Done when
`tools/test.sh` passes at each task's merge. Human gate: none (the supervisor
inspects the T4 frames).

Layers stay as in CLAUDE.md: `src/map` knows nothing of `src/sim`; the sim and
AI read the rule through `Passability`; presentation reads state only.

## Rules

### Open cell (the shore buffer)

A cell is **open** (a ship may be on it) when:
1. it is in bounds and a SEA tile, and
2. all 8 neighbours are SEA or outside the map (so at least one water tile
   lies between the ship and any land; the map edge counts as water), or
3. it is a **dock cell** (a home dock or the dock of a harbour island): docks
   are open even when they touch land.

Same rule for every ship class (sloop, brigantine, galleon), merchants, bought
ships, AI paths and order picking. There is no per-class radius.

**Channel width falls out of rule 2.** A sea channel is passable only where a
cell has sea on all 8 sides, so a channel needs at least 3 water tiles across
(one open lane in the middle). One and two tile wide channels, bays and gaps
between islands are closed. Diagonal steps keep the NavGrid rule (both
orthogonal neighbours must be open), so a ship never cuts a corner.

**Dock approach.** A dock cell is useful only if a ship can reach it: at least
one orthogonal neighbour of the dock cell is open under rule 2 (the *approach
cell*) and is reachable from the other open cells. The path to a dock ends with
an orthogonal step from the approach cell onto the dock. The ship rests on the
dock cell itself, as today.

### Boat distance and the stop cell (landing)

Loot lies on land: a wreck or wood crate on a **beach tile** (SAND), a wood
crate or treasure possibly further inland (GRASS or SAND, reached on foot).
Terms, per site:
- **Shore cell**: a SEA cell orthogonally beside the site's beach tile (the old
  landing). It is never open (it touches land) unless it is a dock cell.
- **Boat path**: a 4-neighbour path over SEA cells (open or not) from the stop
  cell to a shore cell, neighbour order N, E, S, W; found by BFS.
- **Boat distance** `boat_tiles` = the number of steps of the shortest boat
  path from the stop cell to any shore cell of the beach tile. Always >= 1
  under the buffer (a shore cell is not open), except at a dock cell.
- **Stop cell** (stored as `landing`, as today): the open cell with the
  smallest `boat_tiles` to the site's beach tile, that is reachable from home
  dock 0 over open cells and outside home waters; ties by lowest y, then
  lowest x. It may be several tiles from the shore, for example when the loot
  lies beside a narrow channel the ship cannot enter, so the boat rows up the
  channel.
- `MapRules.MAX_BOAT_TILES = 4`. A site whose best stop cell has
  `boat_tiles > 4` (or none) is not a legal site. The generator never emits
  one; the validator rejects one.
- A treasure may offer several beach tiles; its beach is the one with the
  lowest total dig time (`dig_ticks(walk, boat)`, below), ties by lowest y,
  then x of the beach tile. Wrecks and wood crates keep their own beach tile.

Stop cells stay pairwise distinct across wrecks, wood crates and treasure, and
distinct from fish cells, home docks and harbour docks (M2c rule, unchanged),
so one stopped ship has one site. The Chebyshev distance rule
`LOOT_DOCK_MIN_CHEBYSHEV = 2` from docks is measured from the stop cell
(unchanged).

### Wood crates further inland

A wood crate lies on any SAND or GRASS tile of a `map.islands` island within
`MapRules.CRATE_MAX_WALK = 3` land steps (4-neighbour over non-ROCK land,
`LandPath`) of a beach tile; it is fetched from the stop cell of that beach
tile. The generator picks the beach crate tile from the candidate land tiles
as today (shuffle, spacing 3 then 1 then 0) and, per crate, takes the nearest
beach by land steps (ties by lowest y, then x) whose stop cell is legal and
free. Wood never lies on home islands (unchanged). Fish are unchanged: fish
patch points are open sea cells, taken by sailing over them, no stop, no boat.

### Timings (20 ticks per second)

New constants in `src/core/sim_constants.gd`:

| Constant | Ticks | Seconds | Use |
|---|---|---|---|
| `ROW_TICKS_PER_TILE` | 8 | 0.4 | per boat tile rowed, charged each way |
| `WALK_TICKS_PER_TILE` | 10 | 0.5 | per land tile walked, each way (unchanged) |
| `BEACH_CRATE_FETCH_TICKS` | 40 | 2.0 | loading the wood (unchanged) |
| `DIG_BASE_TICKS` | 60 | 3.0 | digging at the X (unchanged) |
| wreck salvage | 60 | 3.0 | `SalvageSystem.WORK_TICKS` (unchanged) |

Pure helpers in `SimConstants` (all round trip, rowing counted both ways):
- `row_ticks(boat_tiles) = 2 * boat_tiles * ROW_TICKS_PER_TILE`
- `salvage_ticks(boat_tiles) = WORK_TICKS + row_ticks(boat_tiles)` (a wreck lies
  on the beach tile; the pirate steps ashore at no cost)
- `fetch_ticks(walk_tiles, boat_tiles) = BEACH_CRATE_FETCH_TICKS + 2 *
  walk_tiles * WALK_TICKS_PER_TILE + row_ticks(boat_tiles)`
- `dig_ticks(walk_tiles, boat_tiles) = DIG_BASE_TICKS + 2 * walk_tiles *
  WALK_TICKS_PER_TILE + row_ticks(boat_tiles)` (the old one-argument
  `dig_ticks(walk)` is replaced; callers pass both)

Examples: wreck at boat distance 1 takes 76 ticks (3.8 s), at 4 takes 124
(6.2 s). Wood crate at walk 2, boat 1: 96 (4.8 s); longest allowed (walk 3,
boat 4): 164 (8.2 s). Dig at walk 4, boat 1: 156 (7.8 s); longest allowed
(`TREASURE_MAX_WALK = 8`, boat 4): 284 (14.2 s). The whole trip is one
simulated timer on the stopped ship, as in M2c: the boat and crew are
presentation. A dig is the same trip as wood: ship stops in deep water, the
boat rows to the beach, the pirate walks to the X and back, the boat rows
back (owner 2026-12-07).

### Docks, piers and fit

Home docks and harbour docks keep their M1 meaning (a SEA cell where a ship
rests). The generator guarantees the dock approach rule above:
- **Home dock**: `HomePlacer` places the dock and island as today. If the dock
  has no approach cell, `DockFit` moves the dock outward to the nearest SEA
  cell (Chebyshev distance from the first choice at most `DOCK_MAX_SHIFT = 3`,
  tie by lowest y then x) that has an approach cell, and the pier is
  lengthened: the dock stays connected to its island through a straight pier
  of at most `DOCK_MAX_SHIFT` extra tiles over water. The moved dock must keep
  Chebyshev distance >= `HomePlacer.HOME_RADIUS + 1` free of other islands
  (home waters), else the map attempt is rejected and regenerated.
- **Harbour dock**: same fit, `IslandSite.dock` is the moved cell; if none
  fits within the shift, the island is not a harbour island (it may stay as a
  plain island) and the harbour count is rechecked against
  `HARBOUR_ISLANDS_MIN`.
- `SeaMap` stores the pier as data: new `pier_tiles` per dock (`home_piers` and
  `IslandSite.pier`, arrays of SEA cells from the island edge to the dock, empty
  when the dock touches land) so presentation can draw pier length without
  guessing. Pier cells are never open unless they are the dock.
- Loot stop cells keep clear of pier cells (not equal, same Chebyshev rule as
  docks).

### Reachability and the validator

`MapValidator` (and `MapGenerator`, which retries up to 200 attempts) proves
under the buffer, with `DistanceField` and `NavGrid` built on `Passability`:
1. Every home dock and harbour dock has an approach cell and is reachable from
   home dock 0, and the four home docks (or the count in play) reach each
   other.
2. Every island in `map.islands` has at least one beach tile with a legal stop
   cell (open, reachable from dock 0, `boat_tiles <= MAX_BOAT_TILES`). An island
   that fails is removed by the island placer before sites are placed.
3. Every wreck, wood crate and treasure site has a legal stop cell
   (`landing` open, reachable from dock 0, outside home waters), correct
   `boat_tiles` (equal to the BFS result), and `walk_tiles` within
   `CRATE_MAX_WALK` (crates) or `TREASURE_MAX_WALK` (treasure), `boat_tiles`
   from 1 to `MAX_BOAT_TILES`.
4. Fish points are open cells reachable from dock 0.
5. Fairness (`MapFairness`) measures the sea distance over open cells from each
   home dock to the stop cell of every wreck and treasure spot and to the
   harbour docks; ratio limit unchanged (`FAIRNESS_MAX_RATIO`).
6. Merchants: every harbour dock has a route from a map-edge spawn cell. The
   merchant edge spawn cells must be open; a spawn cell that is not open is
   skipped (the system already skips blocked cells).

All open-cell tests go through `Passability`; `SeaMap.is_sailable` stays "SEA
tile" and is used only for terrain questions (beach shapes, `LandPath`). T2
replaces the direct `map.is_sailable` uses in `distance_field.gd`,
`site_placer.gd`, `crate_placer.gd`, `map_validator.gd` and
`map_generator.gd` that mean "a ship can be here" with `Passability.is_open`.
`Passability` needs the dock set: it reads `map.home_docks` and the islands'
docks. No cache: `is_open` checks at most 9 cells, and `NavGrid` and `DistanceField`
build their grids once (tests and code assign `tiles`, `home_docks` and
`isl.dock` directly, so a cached mask would go stale).

## Data changes (all in `to_dict`/`from_dict`, null on malformed, old maps not migrated)

- `WreckSite`, `BeachCrateSite`, `TreasureSite`: new `boat_tiles: int` (1 to
  `MAX_BOAT_TILES`). `BeachCrateSite` also gets `beach: Vector2i` (the tile
  the stop cell serves; `tile` may now be inland) and `walk_tiles: int` (0 to
  `CRATE_MAX_WALK`), like `TreasureSite`. For a wreck, `tile` is the beach.
- `SeaMap`: new `home_piers: Array` (one array of cells per home dock slot) and
  `IslandSite.pier: Array[Vector2i]`.
- Sim state mirrors them: `Crate.beach`, `Crate.walk_tiles`, `Crate.boat_tiles`
  (fish: `beach == tile`, 0, 0); `Wreck.boat_tiles`; `TreasureSpot.boat_tiles`.
  All in `to_dict`/`from_dict` with the state hash; `from_dict` rejects
  negative or over-limit values (`boat_tiles` over `MAX_BOAT_TILES`, wood
  `walk_tiles` over `CRATE_MAX_WALK`) and a wood crate with `boat_tiles < 1`.
- `Ship.action_total_ticks` already carries the total; no new ship fields.
  Presentation derives the trip from the action, the site's `boat_tiles`,
  `walk_tiles`, `landing` and `LandPath`, plus the new `BoatPath` below.
- New `BoatPath` (`src/map/boat_path.gd`): `find(map, from, beach_tile) ->
  Array[Vector2i]` (SEA cells from the stop cell to the nearest shore cell of
  `beach_tile`, 4-neighbour BFS N, E, S, W, empty if none) and
  `tiles(map, from, beach_tile) -> int` (-1 if none). Used by the generator,
  validator and presentation, so all three agree on the route.

## T2 Map generation and validator (src/map, tests/unit/map)

Implements "Open cell", "Boat distance and the stop cell", "Wood crates further
inland", "Docks, piers and fit", "Reachability and the validator" and "Data
changes" for the map layer; does not touch `src/sim` except to keep it
compiling and the scripts passing.

- `Passability.is_open` per the rule (the one function); `SeaMap` open mask and
  `invalidate_open()`; `MapRules` new constants `MAX_BOAT_TILES = 4`,
  `CRATE_MAX_WALK = 3`, `DOCK_MAX_SHIFT = 3`.
- New `BoatPath`, `DockFit` (`src/map/dock_fit.gd`); `BeachScan` finds, per
  beach tile, the stop cell and `boat_tiles` by the rules above (replacing the
  N, E, S, W first-neighbour landing); `SitePlacer`, `CratePlacer`,
  `SiteWriter`, `TreasureOptions` use it. Site data and validator problems per
  "Data changes" and "Reachability and the validator", each problem with a test.
- `MapFairness` already goes through `Passability`; it now measures over open
  cells to the stop cells.
- Scripts and replays: update `tests/fixtures/valid_map_builder.gd` and
  `tests/unit/map/map_fixtures.gd` (hand-built maps must satisfy the buffer:
  space islands at least 3 water tiles apart, docks with approach cells, loot
  with legal stop cells and `boat_tiles`); update `scripted_voyage.gd`,
  `fleet_voyage.gd`, `ai_voyage.gd` so they sail to the new stop cells; re-record
  every replay T2 breaks (expected: `m1_generated_map`, `m2b_fleet`,
  `m3_ai_voyage`, and `m1_basic_loop` through its fixture map) with the reason
  text "M2d shore buffer: ships keep one water tile from land, new stop cells and
  maps". All four replays embed or generate a map, and the new required `boat_tiles`
  and the buffer change them, so all four are re-recorded in T2.

Tests (`tests/unit/map`: `test_passability`, `test_boat_path`, `test_dock_fit`,
`test_beach_scan`, `test_site_placer`, `test_crate_placer`, `test_map_validator`,
`test_map_fairness`, `test_map_validity`, `test_sea_map`, site tests):
`test_open_needs_all_eight_neighbours_sea`, `test_map_edge_counts_as_water`,
`test_dock_cell_is_open_even_beside_land`,
`test_channel_of_two_is_closed_and_of_three_is_open_in_the_middle`,
`test_diagonal_between_open_cells_needs_both_orthogonals_open`,
`test_open_mask_resets_after_tile_edit`,
`test_boat_path_is_shortest_and_deterministic`,
`test_boat_path_runs_up_a_narrow_channel`,
`test_stop_cell_is_open_with_lowest_boat_tiles_and_ties_lowest_y_then_x`,
`test_stop_cell_beyond_max_boat_tiles_is_not_legal`,
`test_wreck_beside_a_narrow_channel_gets_stop_cell_in_the_open_sea`,
`test_treasure_picks_beach_with_lowest_dig_ticks`,
`test_wood_crate_may_lie_up_to_crate_max_walk_inland`,
`test_wood_never_on_a_home_island`,
`test_dock_fit_moves_a_dock_with_no_approach_and_keeps_the_pier_straight`,
`test_dock_fit_fails_beyond_max_shift`,
`test_home_dock_keeps_its_approach_cell_in_generated_maps`,
`test_harbour_island_without_a_fitting_dock_is_not_a_harbour`,
`test_island_with_no_legal_stop_cell_is_removed`, one validator test per
problem in "Reachability and the validator" (dock without approach, island
unreachable, stop cell not open, wrong `boat_tiles`, `boat_tiles` over max or 0,
crate `walk_tiles` over max, fish point not open), the existing shared-landing
tests still hold, `test_fairness_uses_open_cell_distance`, site `from_dict`
null cases for the new fields, and `test_map_validity` passes for 1,000 seeds
(same seed twice gives an identical map dict, every generated map valid).

## T3 Simulation (src/sim, src/core, src/ai, tests/unit/sim)

- `SimConstants`: `ROW_TICKS_PER_TILE` and the helpers `row_ticks`,
  `salvage_ticks`, `fetch_ticks`, `dig_ticks(walk, boat)` per "Timings".
- State per "Data changes" (`Crate`, `Wreck`, `TreasureSpot`), built from the
  sites in `Voyage._add_loot`; state hash and snapshot include them.
- `SalvageSystem`: the totals are `salvage_ticks(wreck.boat_tiles)`,
  `fetch_ticks(crate.walk_tiles, crate.boat_tiles)`,
  `dig_ticks(spot.walk_tiles, spot.boat_tiles)`; everything else (order of
  targets, interrupts, ties, respawn) is the M2c rule. `action_tile` stays the
  land tile of the site.
- **Shared passability** (check, not rewrite): `NavGrid`, `OrderPicker`,
  `ShipPurchase`, `DroppedCrateSystem` and `MerchantSystem` already ask
  `Passability`; T3 adds a test per consumer that it follows the buffer.
  Movement paths come from `NavGrid`, so ships and merchants never enter a
  non-open cell. Ships already on a non-open cell (impossible from a valid
  start; only a dock) are unaffected. A ship ordered to a non-open cell is
  rejected as today (`OrderPicker` returns no command); order picking on land
  near a loot site picks the stop cell (existing behaviour, now the open one).
- Merchants: spawn cells and routes use `Passability`; check that a merchant
  can still reach each harbour dock it targets and picks another port or
  waits if none is reachable (no crash, no infinite wait; test).
- AI: `Observation` exposes `boat_tiles` (crates, wrecks, treasure) and crate
  `walk_tiles`; `OptionScorer` work-time estimates use `salvage_ticks`,
  `fetch_ticks`, `dig_ticks` with them; AI paths and stop cells follow
  `Passability` through `AiPath`. Values are unchanged; only the time cost
  grows.
- State exposure for presentation: nothing beyond the new fields (state is
  already the source for the boat path, see `BoatPath`).
- Scripts and replays: update scripts to the new totals (waits) and re-record
  every replay the timing changes break, each with a logged reason
  ("M2d rowing time: salvage, fetch and dig add rowing both ways"), listing for
  each the per-captain value and place before and after in
  `docs/reviews/m2d.md` and the cause of every change. `tools/test.sh` passes
  at the merge. `m3_ai_voyage` and the balance baseline
  (`docs/reviews/m3-balance-baseline.md`) must be re-checked by running
  `tools/simulate.sh` once and noting the shift (no retune in M2d).

Tests (`tests/unit/sim`, `tests/unit/ai`): `test_salvage_ticks_adds_rowing_both_ways`
(boat 1 and 4), `test_fetch_ticks_adds_walk_and_rowing` (walk 0 and 3),
`test_dig_ticks_is_base_plus_walk_plus_rowing` (walk 0, 8; boat 1, 4),
`test_crate_does_not_complete_one_tick_early_with_boat_tiles` (tick before and
at the total), `test_wreck_with_boat_tiles_completes_at_salvage_ticks`,
`test_crate_from_dict_rejects_bad_boat_or_walk_tiles`,
`test_wreck_and_spot_from_dict_reject_bad_boat_tiles`,
`test_state_hash_changes_with_boat_tiles`,
`test_ship_never_paths_through_a_non_open_cell`,
`test_order_to_a_non_open_cell_is_rejected`,
`test_bought_ship_appears_on_an_open_cell`,
`test_dropped_crate_lands_only_on_open_cells`,
`test_merchant_route_stays_on_open_cells_and_reaches_the_dock`,
`test_merchant_with_no_reachable_port_does_not_stall_the_system`,
`test_ai_option_time_includes_rowing`, `test_ai_voyage_is_deterministic`,
`test_voyage_determinism_with_buffer` (same seed and commands, same hash).

## T4 Presentation (presentation/, tests/unit/presentation if a pure helper)

Reads state only; no `src/` change except pure helpers already named here.
- The small boat rows the whole boat path (`BoatPath.find` from the ship's
  `action_landing` to the shore cell of `action_tile`'s beach) at constant
  speed so the row out takes `boat_tiles * ROW_TICKS_PER_TILE` ticks, the
  pirate walks the land path (`LandPath`) for `walk_tiles * WALK_TICKS_PER_TILE`
  ticks, works, and the same legs run back; leg shares are derived from
  progress / total using the same helpers as the sim, so the picture ends
  exactly when the action completes. The boat stops at the sand edge as in
  M2c-T13 (bow touching the sand), whether the boat path is one tile or several
  (for example up a channel).
- A dig now shows the boat too: ship stops in deep water, boat rows to the
  beach, pirate walks from the landing point to the X, digs, walks back, boat
  rows home. Crates and wrecks use the same trip (a wood crate may be inland, a
  wreck on the beach has no walk leg).
- Pier and dock drawing follows `home_piers` and `IslandSite.pier` (a straight
  pier from the island edge to the dock cell, lengthened where the dock was
  moved); the dock cell is still where the ship rests; crates, flag and the
  claim boat still look right; nothing is drawn over the dock cell or its
  approach cell.
- Pure helper `TripPhases` (leg boundaries from `boat_tiles`, `walk_tiles`,
  progress, total) with a unit test per boundary: boat out, walk out, work,
  walk back, boat back, and rounding so the legs sum to the total.
- Capture a fetch and a dig with `tools/capture.sh` (a wood crate inland at
  boat distance 2 or more, and a dig), note the main frame paths in
  `status.md`; the supervisor inspects them.

## Replays: who re-records what

| Replay | T2 | T3 | Reason |
|---|---|---|---|
| `m1_generated_map` | yes | yes | new generator output (buffer, stop cells), then rowing time |
| `m1_basic_loop` | yes | yes | embedded map changes; new state fields change the hash even if no result moves |
| `m2b_fleet` | yes | yes | generated map seed 85 changes; waits change |
| `m3_ai_voyage` | yes | yes | generated map, AI stop cells, then option times |

A replay that does not change keeps its file. Every re-record has a logged
reason and the per-captain before and after, as in the M2c-T5 entry of
`decisions.md`. T4 re-records nothing (presentation only).

## Amendments from the Opus review (binding; they override the text above)

1. **Distance fields.** `DistanceField` builds its sea mask from
   `Passability.is_open`, not from the SEA tile kind; fairness, `SitePlacer`
   and validator reachability inherit it. Test
   `test_distance_field_does_not_cross_a_two_tile_channel`. `MapFairness` only
   filters cells; it does not measure distance itself. Ignore the spec text
   about an `invalidate_open()` mask and `SeaMap` open-mask tests.
2. **Harbour dock candidates.** A dock is not yet in the map when
   `SitePlacer._collect_harbour_options` runs, so candidates are SEA cells
   beside the island that have an orthogonal neighbour open under rule 2 and
   reachable from dock 0 (the dock cell itself touches land). `DockFit`
   (moving up to `DOCK_MAX_SHIFT`, with a pier) runs inside the option
   collection, before layout and balancing, so a harbour island is only offered
   with a fitted dock; fairness and balancing see the final dock.
3. **T2 scope.** The `Passability` switch is T2 (maps cannot validate without
   it) and it reaches `src/sim` and `src/ai`. T2 therefore also updates
   `tests/unit/sim/sim_helpers.gd` (`SimHelpers.map`/`voyage`: spaced islands,
   approach cells), every unit and presentation test whose hand-built map
   breaks, and `tests/unit/sim/test_replays.gd`, and keeps `tools/test.sh`
   green. T3 adds the sim timings only; the status row text (T3 owns
   Passability) is superseded, T3 still adds the per-consumer tests.
4. **Constants and layering.** `SimConstants` gets `SALVAGE_WORK_TICKS = 60`
   (used by `SalvageSystem` and `OptionScorer`, which today hardcodes 3.0 s),
   `ROW_TICKS_PER_TILE` and all helpers already in **T2** (needed for the
   treasure beach choice); the sim keeps its M2c totals until T3 switches them
   to the helpers. `src/core` never references `src/sim`.
5. **Validator rules retired or replaced.** Remove the "tile orthogonally beside
   its landing" checks (`_orthogonal`) for wreck, crate and treasure; replace by
   `BoatPath.tiles(landing, beach) == boat_tiles`, 1..max. A wood crate `tile`
   may be SAND or GRASS; its `beach` must be SAND and `walk_tiles ==
   LandPath.walk_tiles(beach, tile)`. `_touches_reachable_sea` for plain islands
   is replaced by "Reachability" rule 2 (a legal stop cell exists).
   `_check_adjacency` becomes: the dock touches the island or its pier does
   (`pier` ends orthogonally beside an island tile).
6. **Piers.** `Passability` treats home and harbour pier cells (except the dock
   cell) as closed, reading `map.home_piers` and `IslandSite.pier`. `DockFit`
   candidates lie on a straight orthogonal line of SEA cells starting beside an
   island tile (the pier), length <= `DOCK_MAX_SHIFT`; the dock is the far end.
   Reachability is proven after piers exist.
7. **A dock must not open a closed channel.** A dock cell is open, but `NavGrid`
   treats a dock as a path end: entered from and left to its approach cell only
   (no routing across a dock). Test
   `test_dock_in_a_two_tile_gap_does_not_join_two_areas`.
8. **Stop-cell capacity and choice.** Many beach tiles share a stop cell, so
   `BeachScan` counts distinct stop cells and capacity checks use them. A beach
   may use its next-best legal stop cell (order: `boat_tiles`, y, x) if the best
   is taken. The validator requires only that the stored stop cell is legal and
   `boat_tiles` correct, not that it is the best. Stop cells exclude dock and
   pier cells. Treasure beach: lowest `dig_ticks` among beaches with a free
   legal stop cell; wood crate beach: lowest `fetch_ticks`, same tie rule.
   Crate candidate tiles are land tiles within `CRATE_MAX_WALK` of a beach tile
   with a free legal stop cell (not beach tiles only).
9. **Island spacing and removal.** `IslandPlacer` raises the keepout between
   islands from 1 to `MapRules.ISLAND_GAP = 3` water tiles so the buffer does not
   close gaps; T2 reports generator attempt counts over the 1,000 validity seeds
   (target: mean under 5, none at 200). Islands failing "Reachability" 2 are
   removed after all islands exist and before sites are placed: repaint to SEA,
   renumber ids, recheck `ISLANDS_MIN`.
10. **Home dock order.** `DockFit` for a home dock runs right after the home
    island is painted, and the home-waters keepout is rebuilt from the moved dock
    (the code's Euclidean metric, radius `HOME_RADIUS`) before `IslandPlacer`.
11. **AI.** `Observation` explore frontier (`observation.gd:120`) uses
    `Passability.is_open`; `CombatOptions._guards` snaps the guard cell to the
    nearest open cell (no option if none within 3 tiles); tests for both.
12. **Orders.** `OrderPicker._sail_near` snaps to a nearby open cell and
    `CommandSystem` rejects an unreachable target; the T3 test is
    `test_order_to_a_non_open_cell_snaps_or_is_rejected_unreachable`;
    `NEAREST_SEA_RANGE` is raised to 5 and tested near a wide coast.
13. **Names.** A treasure stores its stop cell as `access`; read "landing" for
    treasure as `access` everywhere above.
14. **T4.** Extend `presentation/voyage/boat_trip.gd` and `crew_trip.gd` (pure
    leg timing with a unit test per boundary) instead of a new `TripPhases`. The
    beach comes from `Crate.beach`, `TreasureSpot.beach` or `Wreck.tile` via the
    action's target id, because `action_tile` is the inland tile.

## Out of scope

Boat or crew as simulated units (M7), logs instead of crates beyond M2c-T12
art, harbour props (M2d-T5), balance retuning (M3-T13), new ship classes.

> M2e (`docs/specs/m2e.md`) changes where ships stop for shore loot (dynamic beaching); the shore buffer here still applies.
