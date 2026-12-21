extends GutTest
## BeachPlanner (M2e): candidates, the nearest-stop pick and the close rule.

const SHIP_FAR_WEST: Vector2i = Vector2i(2, 2)


func _opts(m: SeaMap, tile: Vector2i, cap: int) -> Array[BeachOption]:
	return BeachPlanner.candidates(m, tile, cap)


func _all(_cell: Vector2i) -> bool:
	return true


func test_pick_takes_nearest_stop_by_straight_line_then_trip_ticks_then_lowest_y_then_x() -> void:
	var m: SeaMap = MapFixtures.ring_island()
	var opts: Array[BeachOption] = _opts(m, Vector2i(10, 5), 0)
	# From (3,2) the stop (6,4) (boat 4) is the closest by straight line.
	var far_row: BeachOption = BeachPlanner.pick(opts, Vector2i(3, 2), _all)
	assert_eq(far_row.stop, Vector2i(6, 4))
	assert_eq(far_row.boat, 4)
	# From straight above the beach the cell three steps out is the nearest.
	var above: BeachOption = BeachPlanner.pick(opts, Vector2i(10, 0), _all)
	assert_eq(above.stop, Vector2i(10, 1))
	assert_eq(above.boat, 3)
	assert_eq(BeachPlanner.pick(opts, Vector2i(10, 1), _all).stop, Vector2i(10, 1), "on a stop")
	var tie_a := BeachOption.new()
	tie_a.stop = Vector2i(5, 4)
	tie_a.beach = Vector2i(1, 1)
	tie_a.trip_ticks = 100
	var tie_b := BeachOption.new()
	tie_b.stop = Vector2i(5, 2)
	tie_b.beach = Vector2i(9, 9)
	tie_b.trip_ticks = 100
	var tie_c := BeachOption.new()
	tie_c.stop = Vector2i(3, 3)
	tie_c.beach = Vector2i(0, 0)
	tie_c.trip_ticks = 100
	var tied: Array[BeachOption] = [tie_a, tie_b, tie_c]
	# From (5,3): (5,4) and (5,2) and (4,3)... (5,4) and (5,2) are 1 away, (3,3) is 2.
	assert_eq(BeachPlanner.pick(tied, Vector2i(5, 3), _all).stop, Vector2i(5, 2), "lowest y")
	tie_a.stop = Vector2i(6, 3)
	tie_b.stop = Vector2i(4, 3)
	assert_eq(BeachPlanner.pick(tied, Vector2i(5, 3), _all).stop, Vector2i(4, 3), "lowest x")
	# Equal distance, different trip: the shorter trip wins before the cell order.
	tie_a.stop = Vector2i(5, 2)
	tie_a.trip_ticks = 200
	tie_b.stop = Vector2i(5, 4)
	tie_b.trip_ticks = 100
	assert_eq(BeachPlanner.pick(tied, Vector2i(5, 3), _all).stop, Vector2i(5, 4), "trip first")
	# Same stop and trip: lowest beach y, then x.
	tie_a.stop = Vector2i(5, 4)
	tie_a.trip_ticks = 100
	tie_a.beach = Vector2i(7, 2)
	tie_b.beach = Vector2i(3, 2)
	assert_eq(BeachPlanner.pick(tied, Vector2i(5, 4), _all).beach, Vector2i(3, 2), "lowest beach x")


func test_pick_skips_an_unreachable_stop() -> void:
	var m: SeaMap = MapFixtures.ring_island()
	var opts: Array[BeachOption] = _opts(m, Vector2i(10, 5), 0)
	var blocked: Vector2i = Vector2i(6, 4)
	var o: BeachOption = BeachPlanner.pick(opts, Vector2i(3, 2),
		func(c: Vector2i) -> bool: return c != blocked)
	assert_eq(o.stop, Vector2i(7, 3), "the next nearest by straight line")
	assert_null(BeachPlanner.pick(opts, Vector2i(3, 2), func(_c: Vector2i) -> bool: return false))
	assert_null(BeachPlanner.pick([] as Array[BeachOption], Vector2i(3, 2), _all))


func test_walk_uses_land_path_not_straight_line() -> void:
	var rows: Array[String] = []
	for y: int in 14:
		rows.append(".".repeat(20))
	rows[5] = ".".repeat(8) + "#####" + ".".repeat(7)
	rows[6] = ".".repeat(8) + "#rrr#" + ".".repeat(7)
	rows[7] = ".".repeat(8) + "#####" + ".".repeat(7)
	var m: SeaMap = MapFixtures.with_island(rows)
	# The site (10,5) is 2 tiles from the south beach (10,7) in a straight line
	# but the rock row forces a 6 step walk around.
	var treasure: Array[BeachOption] = _opts(m, Vector2i(10, 5), MapRules.TREASURE_MAX_WALK)
	var south: Array[BeachOption] = treasure.filter(
		func(o: BeachOption) -> bool: return o.beach == Vector2i(10, 7))
	assert_false(south.is_empty())
	assert_eq(south[0].walk, 6)
	var crate: Array[BeachOption] = _opts(m, Vector2i(10, 5), MapRules.CRATE_MAX_WALK)
	var crate_south: Array[BeachOption] = crate.filter(
		func(o: BeachOption) -> bool: return o.beach == Vector2i(10, 7))
	assert_true(crate_south.is_empty(), "6 steps is beyond the crate walk cap")
	assert_eq(south[0].trip_ticks, SimConstants.row_ticks(south[0].boat)
		+ 2 * 6 * SimConstants.WALK_TICKS_PER_TILE)


func test_candidates_stay_within_walk_cap_and_boat_cap() -> void:
	var m: SeaMap = MapFixtures.ring_island()
	for cap: int in [0, MapRules.CRATE_MAX_WALK, MapRules.TREASURE_MAX_WALK]:
		var opts: Array[BeachOption] = _opts(m, Vector2i(11, 8), cap)
		assert_false(opts.is_empty())
		for o: BeachOption in opts:
			assert_between(o.boat, 1, MapRules.MAX_BOAT_TILES)
			assert_lte(o.walk, cap)
			assert_eq(m.get_kind(o.beach), TileKind.Kind.SAND)
			assert_eq(BoatPath.tiles(m, o.stop, o.beach), o.boat, "real boat length")
			assert_eq(LandPath.walk_tiles(m, o.beach, Vector2i(11, 8)), o.walk, "real walk length")
	# Treasure (cap 8) reaches the far side of the island; a crate (cap 3) does not.
	var wide: Array[BeachOption] = _opts(m, Vector2i(9, 6), MapRules.TREASURE_MAX_WALK)
	var narrow: Array[BeachOption] = _opts(m, Vector2i(9, 6), MapRules.CRATE_MAX_WALK)
	assert_gt(wide.size(), narrow.size())


func test_wreck_candidates_use_only_its_own_beach_tile() -> void:
	var m: SeaMap = MapFixtures.ring_island()
	var opts: Array[BeachOption] = _opts(m, Vector2i(10, 5), 0)
	assert_false(opts.is_empty())
	for o: BeachOption in opts:
		assert_eq(o.beach, Vector2i(10, 5))
		assert_eq(o.walk, 0)
	# A grass tile is no beach: a wreck on it (impossible on real maps) has none.
	assert_true(_opts(m, Vector2i(10, 6), 0).is_empty())


func test_candidates_exclude_docks_piers_home_waters_and_dock_chebyshev() -> void:
	var base: SeaMap = MapFixtures.ring_island()
	var all_cells: Dictionary = {}
	for o: BeachOption in _opts(base, Vector2i(10, 5), 0):
		all_cells[o.stop] = true
	assert_true(all_cells.has(Vector2i(10, 3)))
	assert_true(all_cells.has(Vector2i(9, 3)))
	# A harbour dock at (10,3): that cell and its Chebyshev neighbourhood go.
	var m: SeaMap = MapFixtures.ring_island([Vector2i(1, 14)] as Array[Vector2i])
	var harbour := IslandSite.new()
	harbour.id = 2
	harbour.harbour = true
	harbour.dock = Vector2i(10, 3)
	harbour.tiles = [Vector2i(10, 0)] as Array[Vector2i]
	m.islands.append(harbour)
	m.set_kind(Vector2i(10, 0), TileKind.Kind.SAND)
	for o: BeachOption in _opts(m, Vector2i(10, 5), 0):
		assert_gte(maxi(absi(o.stop.x - 10), absi(o.stop.y - 3)), MapRules.LOOT_DOCK_MIN_CHEBYSHEV,
			"stop %s is clear of the dock" % o.stop)
		assert_ne(o.stop, Vector2i(10, 3))
	assert_false(BeachScan.is_legal_stop(m, Vector2i(10, 3)), "the dock itself")
	assert_false(BeachScan.is_legal_stop(m, Vector2i(11, 3)), "next to the dock")
	# Pier cells are closed.
	var piered: SeaMap = MapFixtures.ring_island()
	piered.home_piers = [[Vector2i(10, 3)] as Array[Vector2i]]
	assert_false(BeachScan.is_legal_stop(piered, Vector2i(10, 3)))
	# Home waters: a home dock within HOME_RADIUS of a stop removes it.
	var home: SeaMap = MapFixtures.ring_island([Vector2i(6, 3)] as Array[Vector2i])
	for o: BeachOption in _opts(home, Vector2i(10, 5), 0):
		assert_gt((o.stop - Vector2i(6, 3)).length_squared(), HomePlacer.HOME_RADIUS * HomePlacer.HOME_RADIUS)
	assert_false(BeachScan.is_legal_stop(home, Vector2i(8, 3)))
	assert_true(BeachScan.is_legal_stop(base, Vector2i(10, 3)))
	# Map edge ring and closed (shore buffer) cells.
	assert_false(BeachScan.is_legal_stop(base, Vector2i(0, 0)))
	assert_false(BeachScan.is_legal_stop(base, Vector2i(10, 4)), "touches the island")


func test_planner_is_deterministic_for_the_same_map() -> void:
	var m: SeaMap = MapFixtures.ring_island()
	var a: Array[BeachOption] = _opts(m, Vector2i(10, 6), MapRules.TREASURE_MAX_WALK)
	var b: Array[BeachOption] = _opts(m, Vector2i(10, 6), MapRules.TREASURE_MAX_WALK)
	assert_eq(a.size(), b.size())
	for i: int in a.size():
		assert_eq(a[i].to_dict(), b[i].to_dict())
	# Beaches by y then x, stops by boat steps within a beach.
	for i: int in range(1, a.size()):
		var p: BeachOption = a[i - 1]
		var q: BeachOption = a[i]
		if p.beach == q.beach:
			assert_true(p.boat < q.boat or (p.boat == q.boat and (p.stop.y < q.stop.y
				or (p.stop.y == q.stop.y and p.stop.x < q.stop.x))))
		else:
			assert_true(p.beach.y < q.beach.y or (p.beach.y == q.beach.y and p.beach.x < q.beach.x))


func test_reference_stop_is_always_a_candidate_in_generated_maps() -> void:
	var checked: int = 0
	for seed_value: int in range(1, 1001):
		var m: SeaMap = MapGenerator.generate(seed_value, 3 + seed_value % 2)
		if m == null:
			continue
		var land: Dictionary = LandPath.land_tiles(m)
		for w: WreckSite in m.wrecks:
			assert_true(_has(m, w.tile, 0, land, w.landing, w.tile), "wreck %d seed %d" % [w.id, seed_value])
		for b: BeachCrateSite in m.beach_crates:
			assert_true(_has(m, b.tile, MapRules.CRATE_MAX_WALK, land, b.landing, b.beach, false),
				"crate %d seed %d" % [b.id, seed_value])
		for t: TreasureSite in m.treasure_spots:
			assert_true(_has(m, t.tile, MapRules.TREASURE_MAX_WALK, land, t.access, t.beach),
				"spot %d seed %d" % [t.id, seed_value])
		checked += 1
	assert_gt(checked, 900)


func _has(m: SeaMap, tile: Vector2i, cap: int, land: Dictionary, stop: Vector2i, beach: Vector2i,
		harbour: bool = true) -> bool:
	for o: BeachOption in BeachPlanner.candidates(m, tile, cap, 0, land, harbour):
		if o.stop == stop and o.beach == beach:
			return true
	return false


func test_is_close_at_exactly_eight_tiles_and_not_beyond() -> void:
	var m: SeaMap = MapFixtures.ring_island()
	var island: IslandSite = m.islands[0]
	# The nearest tile centre is (8.5, 5.5): 8.0 away along x from (0.5, 5.5).
	assert_true(BeachPlanner.is_close(m, island, Vector2(0.5, 5.5)), "exactly 8.0 counts")
	assert_false(BeachPlanner.is_close(m, island, Vector2(0.49, 5.5)), "just beyond")
	assert_true(BeachPlanner.is_close(m, island, Vector2(9.5, 16.5)), "8.0 straight below (9.5, 8.5)")
	assert_false(BeachPlanner.is_close(m, island, Vector2(9.5, 16.6)))
	assert_true(BeachPlanner.is_close(m, island, Vector2(10.5, 6.5)), "on the island")
	assert_false(BeachPlanner.is_close(m, island, Vector2(0.5, 0.5)), "far corner")
	assert_false(BeachPlanner.is_close(m, null, Vector2(10.5, 6.5)), "no island")


func test_is_close_measures_to_tile_centres_of_the_sites_own_island() -> void:
	var m: SeaMap = MapFixtures.ring_island()
	var other := IslandSite.new()
	other.id = 2
	other.tiles = [Vector2i(20, 14)] as Array[Vector2i]
	m.set_kind(Vector2i(20, 14), TileKind.Kind.SAND)
	m.islands.append(other)
	var pos := Vector2(20.5, 13.5)  # beside the second island, far from the ring island
	assert_true(BeachPlanner.is_close(m, other, pos))
	assert_false(BeachPlanner.is_close(m, m.islands[0], pos), "the ring island is the other one")
	# Centres, not tile corners: 8.0 from a corner would be closer than 8.0 from the centre.
	assert_false(BeachPlanner.is_close(m, other, Vector2(20.5 - 8.0 - 0.01, 14.5)))
	assert_true(BeachPlanner.is_close(m, other, Vector2(20.5 - 8.0, 14.5)))
	assert_eq(BeachPlanner.island_of(m, Vector2i(20, 14)), other)
	assert_null(BeachPlanner.island_of(m, Vector2i(0, 0)))
