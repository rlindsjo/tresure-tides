# Island look: smooth coast, foliage edge, freckles, bushes

Owner-requested presentation change, prototyped and approved on before/after captures (2026-12-16).
Class: presentation, light Sonnet review.

## Before review

- Major (orchestrator's own check): rowing boats stopped on the drawn sand in all 2183 loot trips
  on seeds 1-100 (32% on main before this work), because the stop was a fixed distance.
  Fixed: the route is cut at the drawn coastline; regression test on generated maps.
  Owner: some variation is fine, only "far out" and "too far inland" matter.

## Round 1 (Sonnet, changes-needed)

1. Major: corner filling puts sand under sea cells. Filled bays and inner corners are the approved
   look. For cells ships can sail in: measured 0 on seeds 1-100. (A naive check reports 5, false
   positives of `Geometry2D.is_point_in_polygon`; added `CoastShape.contains` with a bounds check
   and a regression test on those five seeds.)
2. Minor: claim pirates stepped out ahead of the clipped boat. Fixed: `BoatTrip.clipped_landing` is shared.
3. Minor: clipping ran every frame of a claim. Fixed: last result cached, bounds check per island.
4. Nit: dead coast-tile branch and stale docs in `TerrainLayer`/`CoastLayer`. Fixed; the pure
   `TerrainTiles` helpers and their tests are left in place.
