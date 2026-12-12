# M2d review log

## M2d-T1 spec (full-opus, Opus reviewer)
17 defects found in `docs/specs/m2d.md` (4 high). All accepted and applied:
the decisions entry, distance fields through `Passability`, harbour dock
candidates and `DockFit` order, T2 scope and replays (all four re-record in
T2), layering of `SALVAGE_WORK_TICKS`, T2 helpers, dig example, retired
validator rules, closed piers, docks as path ends, stop-cell capacity, island
spacing, home dock order, no open-mask cache, AI snapping, orders, names, T4
reuse. Inline fixes plus a binding "Amendments" section at the end of the spec.
The amended text was not re-reviewed (docs only).

## M2d-T2b map layer (full-opus, Opus reviewer)
Retry of M2d-T2: merged `m2d-t2` and `main`; implementer (Sonnet) re-recorded
all four replays (stale map format and changed generator) and fixed a
`test_voyage_bonuses_hooks` fixture whose access cells fell inside the buffer.
Review verdict: merge. Spec checks pass; generator attempts over 1,000 seeds
mean 1.00, max 2. Mutation probes: 5 of 6 caught; missed: dock routing
through itself (distance field).
1. should-fix: "dock does not join two seas" tests never exercise the path-end
   rule (probe 6 missed). Fixed: 3-wide-channel dock test for NavGrid and
   DistanceField.
2. should-fix: home piers not validated (straight, attached, length), harbour
   piers lack length check. Fixed with validator problem tests.
3. nit: site placer pier test never placed a pier. Fixed (forced pier).
4. nit: validator "no boat path" branch untested, test misnamed. Fixed.
5. nit: NavGrid dock-entry picks by cell count; comment added; blank line.

## M2d-T2 loop round
The work was already on main via the M2d-T2b retry above. This round only ran
`tools/test.sh` (1915 passing, ALL CHECKS PASSED) and closed the row. No new code.

## M2d-T3 simulation (full-opus, Opus reviewer)
Sim state carries `boat_tiles` (Crate also `beach`, `walk_tiles`); `SalvageSystem` totals use `salvage_ticks`, `fetch_ticks`, `dig_ticks(walk, boat)`; AI `Observation` and `OptionScorer` include rowing time. 1927 tests pass. The Sonnet implementer could not run the shell, so the orchestrator fixed the tests; sim fixtures (`SimHelpers.wreck_site/treasure_site/beach_crate_site`) use `boat_tiles = 0` so older timing tests stay valid, and `test_rowing_time.gd` covers rowing explicitly.
Review: no must-fix. Findings and outcome:
1. should-fix: no test that a dropped crate avoids closed cells. Fixed (`test_dropped_crate_lands_only_on_open_cells`).
2. should-fix: no test that `Observation` exposes `boat_tiles`/`walk_tiles`. Fixed (`test_observation_exposes_boat_and_walk_tiles`). AI reads keys with `.get(..., 0)` so older hand-built observation dicts keep working.
3. should-fix: helper wood crates with `boat_tiles = 0` cannot round-trip. Documented in `sim_helpers.gd`.
4. should-fix: per-consumer tests exist under other names (merchants `test_merchants.gd`, purchase `test_ship_purchase.gd`, order snapping `test_order_picker.gd`, unreachable order `test_voyage.gd`, NavGrid `test_nav_grid.gd`); no renames.
5-6. nits (hash test varies only wreck; fish crate fields not enforced): skipped.
7. nit: unused `SALVAGE_WORK_S`/`FETCH_WORK_S` removed. 8. nit: scratch logs not committed.

Replays re-recorded, reason "M2d rowing time: salvage, fetch and dig add rowing both ways" (per captain value/place, before to after):
- `m1_basic_loop`: only captain 2 moves, 15 to 14 (place 4 both); cause: a salvage/fetch takes longer. Hash changes through the new state fields.
- `m1_generated_map`: values and places unchanged, hash only (new fields and timing).
- `m2b_fleet`: values and places unchanged, hash only.
- `m3_ai_voyage`: c2 85 to 65, c3 54 to 55, c4 158 to 149, c1 23 (places unchanged); cause: AI work-time estimates and real trips are longer.
`tools/simulate.sh --voyages 40 --modes 5` (post-M2d, small sample): banks/5min about 5-10 per personality against 17-20 in `m3-balance-baseline.md` (200 voyages; includes the shore buffer and new maps as well as rowing); win rates noisy. No retune in M2d; M3-T13 balance should be redone.

## M2d-T4 Presentation (light-sonnet, orchestrator diff review)

New pure `ShoreTrip` (`presentation/voyage/shore_trip.gd`): the boat follows `BoatPath` cell by cell from the ship to the sand edge and back; pirates ride the boat, step out, walk the `LandPath` (beach to crate, wreck or X), work, and return. Phase lengths come from `ROW_TICKS_PER_TILE`/`WALK_TICKS_PER_TILE` as fractions of the nominal total, scaled to the action's real total (bonuses). Dig now shows the boat too. `BoatView` and `CrewView` use it for salvage, fetch and dig; the island claim keeps the straight `BoatTrip`/`CrewTrip`. Dig-only `CrewTrip` code and its tests were removed. 1931 tests pass; layer check ok (presentation only reads state).
Findings: none must-fix. Notes: a wreck needs no walk in the sim, so the pirate steps ashore in a short fixed slice (4% of the trip); pier and dock shape fit was done in M2d-T2 (map data), presentation draws the existing pier, no change needed.
Captures (`tools/capture.sh res://presentation/capture/shore_trip_preview.tscn 300 captures/shore_dig kind=dig`, also `kind=fetch|salvage`, `seed=N`; not committed): dig frames 12 (pirate walking from boat to the X), 30/45/75 (boat waits at the sand edge three tiles from the ship, pirate at the X), 100 (done). Fetch frame 20: boat rowed around the channel to the beach, pirate at the crate.

## M2d-T5 Harbour island flair (light-sonnet, Sonnet reviewer, 1 round)

Presentation only: `HarbourPropPlan`, `HarbourPropArt`, `HarbourPropLayer` (under the loot layer, built once), wired in `VoyageView`; capture scene `harbour_props_preview` (`claimed=0|1`). 1943 tests pass.
Findings: no must-fix. 1. nit: plan is a start-of-voyage loot snapshot: comment added (loot draws above props). 2. nit: shipyard overhangs neighbour tiles by 0.25 and the hammer pivots on its centre: checked in the capture, looks fine, left. 3. nit: `pier_direction` fallback (north) could put buoys landward: unlikely, left. 4. nit: `_process` cost with fog: negligible.
Captures (not committed, `captures/m2d-t5-unclaimed`, `captures/m2d-t5-claimed`): frame00000001 shows hull on stocks with hammer, two buoys west of the dock, claimed flag in red; the island is tiny so only the shipyard and barrels fit.
