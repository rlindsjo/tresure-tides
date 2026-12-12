extends GutTest

const DIAG: float = 1.41421356


func _rows(rows: Array[String]) -> SeaMap:
	var m: SeaMap = MapFixtures.from_rows(rows)
	assert_not_null(m)
	return m


func _path_length(p: Array[Vector2i]) -> float:
	var total: float = 0.0
	for i: int in range(1, p.size()):
		var step: Vector2i = p[i] - p[i - 1]
		total += DIAG if step.x != 0 and step.y != 0 else 1.0
	return total


func test_origin_distance_is_zero() -> void:
	var f: DistanceField = DistanceField.from(_rows(["..."]), Vector2i(1, 0))
	assert_eq(f.distance_to(Vector2i(1, 0)), 0.0)


func test_orthogonal_and_diagonal_costs() -> void:
	var f: DistanceField = DistanceField.from(_rows(["...", "...", "..."]), Vector2i(0, 0))
	assert_eq(f.distance_to(Vector2i(2, 0)), 2.0)
	assert_almost_eq(f.distance_to(Vector2i(1, 1)), DIAG, 0.0001)
	assert_almost_eq(f.distance_to(Vector2i(2, 2)), 2.0 * DIAG, 0.0001)


func test_land_and_out_of_bounds_are_infinite() -> void:
	var f: DistanceField = DistanceField.from(_rows(["....#"]), Vector2i(0, 0))
	assert_eq(f.distance_to(Vector2i(4, 0)), INF)
	assert_eq(f.distance_to(Vector2i(-1, 0)), INF)
	assert_false(f.is_reachable(Vector2i(3, 0)), "beside land is closed")
	assert_true(f.is_reachable(Vector2i(2, 0)))
	assert_true(f.is_reachable(Vector2i(1, 0)))


func test_enclosed_lagoon_is_unreachable() -> void:
	var m: SeaMap = _rows([
		".....",
		".###.",
		".#.#.",
		".###.",
		".....",
	])
	var f: DistanceField = DistanceField.from(m, Vector2i(0, 0))
	assert_eq(f.distance_to(Vector2i(2, 2)), INF)


func test_land_origin_reaches_nothing() -> void:
	var f: DistanceField = DistanceField.from(_rows(["#.."]), Vector2i(0, 0))
	assert_false(f.is_reachable(Vector2i(1, 0)))
	assert_false(f.is_reachable(Vector2i(0, 0)))


func test_no_corner_cutting() -> void:
	var f: DistanceField = DistanceField.from(_rows([".#", "#."]), Vector2i(0, 0))
	assert_eq(f.distance_to(Vector2i(1, 1)), INF)
	# Rock at (4,2) closes (3,3) but not (2,3) or (3,4): no diagonal between them.
	var m: SeaMap = SeaMap.create(9, 9)
	m.set_kind(Vector2i(4, 2), TileKind.Kind.ROCK)
	var g: DistanceField = DistanceField.from(m, Vector2i(2, 3))
	assert_eq(g.distance_to(Vector2i(3, 4)), 2.0)
	assert_eq(g.distance_to(Vector2i(3, 3)), INF)


func test_distance_field_does_not_cross_a_two_tile_channel() -> void:
	var m: SeaMap = SeaMap.create(15, 10)
	for y: int in 10:
		if y != 4 and y != 5:
			m.set_kind(Vector2i(7, y), TileKind.Kind.ROCK)
	var f: DistanceField = DistanceField.from(m, Vector2i(2, 4))
	assert_true(f.is_reachable(Vector2i(5, 4)))
	assert_false(f.is_reachable(Vector2i(7, 4)), "the gap is closed")
	assert_false(f.is_reachable(Vector2i(12, 4)), "the sea beyond the gap")
	m.set_kind(Vector2i(7, 4), TileKind.Kind.SEA)
	m.set_kind(Vector2i(7, 5), TileKind.Kind.SEA)
	m.set_kind(Vector2i(7, 3), TileKind.Kind.SEA)  # three wide: the middle lane opens
	var wide: DistanceField = DistanceField.from(m, Vector2i(2, 4))
	assert_true(wide.is_reachable(Vector2i(7, 4)), "a 3 wide gap has an open middle")
	assert_true(wide.is_reachable(Vector2i(12, 4)))


func test_a_dock_is_a_path_end_for_the_field() -> void:
	var m: SeaMap = SeaMap.create(15, 10)
	for y: int in 10:
		if y != 4 and y != 5:
			m.set_kind(Vector2i(7, y), TileKind.Kind.ROCK)
	m.home_docks = [Vector2i(7, 4)] as Array[Vector2i]
	var f: DistanceField = DistanceField.from(m, Vector2i(2, 4))
	assert_false(f.is_reachable(Vector2i(12, 4)), "a dock does not join the two seas")
	var sea: SeaMap = SeaMap.create(9, 9)
	sea.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	sea.home_docks = [Vector2i(4, 5)] as Array[Vector2i]
	var g: DistanceField = DistanceField.from(sea, Vector2i(4, 8))
	assert_eq(g.distance_to(Vector2i(4, 5)), 3.0, "entered from the approach cell (4,6)")
	var from_dock: DistanceField = DistanceField.from(sea, Vector2i(4, 5))
	assert_eq(from_dock.distance_to(Vector2i(4, 6)), 1.0)
	assert_eq(from_dock.distance_to(Vector2i(3, 6)), 2.0, "leaves orthogonally, then moves freely")


func test_virtual_dock_reads_one_step_beyond_its_nearest_approach_cell() -> void:
	var m: SeaMap = SeaMap.create(9, 9)
	var f: DistanceField = DistanceField.from(m, Vector2i(0, 4))
	var approach: Array[Vector2i] = [Vector2i(5, 4), Vector2i(2, 4)]
	f.add_virtual_dock(Vector2i(2, 5), approach)
	assert_eq(f.distance_to(Vector2i(2, 5)), 3.0)
	assert_eq(f.distance_to(Vector2i(2, 4)), 2.0, "other cells are unchanged")


func test_distances_match_nav_grid_path_lengths() -> void:
	var maps: Array = [
		[".......", "..###..", "..#.#..", "..###..", "......."],
		["....#....", "....#....", "..#.#.#..", "..#...#..", "..#####.."],
		["..........", ".#.#.#.#..", "..........", ".r.g.#.r..", ".........."],
	]
	for rows: Array in maps:
		var typed: Array[String] = []
		for r: Variant in rows:
			typed.append(str(r))
		var m: SeaMap = _rows(typed)
		var nav := NavGrid.new(m)
		var origin := Vector2i(-1, -1)
		for oy: int in m.height:
			for ox: int in m.width:
				if origin.x < 0 and Passability.is_open(m, Vector2i(ox, oy)):
					origin = Vector2i(ox, oy)
		if origin.x < 0:
			continue
		var f: DistanceField = DistanceField.from(m, origin)
		for y: int in m.height:
			for x: int in m.width:
				var c := Vector2i(x, y)
				var p: Array[Vector2i] = nav.find_path(origin, c)
				if p.is_empty():
					assert_eq(f.distance_to(c), INF, "unreachable %s" % c)
				else:
					assert_almost_eq(f.distance_to(c), _path_length(p), 0.001, "cell %s" % c)


func test_out_of_bounds_origin_reaches_nothing() -> void:
	var m: SeaMap = SeaMap.create(4, 3)
	var f: DistanceField = DistanceField.from(m, Vector2i(-1, 0))
	for y: int in 3:
		for x: int in 4:
			assert_eq(f.distance_to(Vector2i(x, y)), INF)


func test_field_from_json_round_tripped_map_is_identical() -> void:
	var m: SeaMap = _rows(["......", ".##...", "...r.."])
	var parsed: Dictionary = JSON.parse_string(JSON.stringify(m.to_dict(), "", true, true))
	var back: SeaMap = SeaMap.from_dict(parsed)
	assert_not_null(back)
	var a: DistanceField = DistanceField.from(m, Vector2i(0, 0))
	var b: DistanceField = DistanceField.from(back, Vector2i(0, 0))
	for y: int in 3:
		for x: int in 6:
			assert_eq(a.distance_to(Vector2i(x, y)), b.distance_to(Vector2i(x, y)))


func test_random_maps_match_nav_grid_everywhere() -> void:
	var rng := SeededRandom.new(20261205)
	for trial: int in 20:
		var m: SeaMap = SeaMap.create(rng.randi_range(5, 30), rng.randi_range(5, 20))
		var land: float = rng.randf_range(0.05, 0.45)
		for i: int in m.tiles.size():
			if rng.randf() < land:
				m.tiles[i] = rng.randi_range(1, 3)
		var origin := Vector2i(rng.randi_range(0, m.width - 1), rng.randi_range(0, m.height - 1))
		for dy: int in range(-1, 2):
			for dx: int in range(-1, 2):
				m.set_kind(origin + Vector2i(dx, dy), TileKind.Kind.SEA)  # an open origin
		var nav := NavGrid.new(m)
		var f: DistanceField = DistanceField.from(m, origin)
		var bad: int = 0
		for y: int in m.height:
			for x: int in m.width:
				var c := Vector2i(x, y)
				var p: Array[Vector2i] = nav.find_path(origin, c)
				if p.is_empty():
					if f.distance_to(c) != INF:
						bad += 1
				elif absf(f.distance_to(c) - _path_length(p)) > 0.001:
					bad += 1
		assert_eq(bad, 0, "trial %d: cells disagreeing with NavGrid" % trial)


func test_full_size_all_sea_field_covers_every_cell() -> void:
	var m: SeaMap = SeaMap.create(64, 40)
	var start: int = Time.get_ticks_usec()
	var f: DistanceField = DistanceField.from(m, Vector2i(0, 0))
	var elapsed: int = Time.get_ticks_usec() - start
	gut.p("DistanceField 64x40 all-sea: %d usec" % elapsed)
	assert_almost_eq(f.distance_to(Vector2i(63, 39)), 39.0 * DIAG + 24.0, 0.01)
	assert_true(f.is_reachable(Vector2i(63, 0)))


func _open_map() -> SeaMap:
	var rows: Array[String] = []
	for y: int in 12:
		rows.append("....#.........#...")
	return MapFixtures.from_rows(rows)


func test_from_until_settled_targets_match_full_field() -> void:
	var m: SeaMap = _open_map()
	var origin := Vector2i(0, 0)
	var targets: Array[Vector2i] = [Vector2i(17, 11), Vector2i(2, 3), Vector2i(7, 7), Vector2i(1, 0), Vector2i(10, 2)]
	var full: DistanceField = DistanceField.from(m, origin)
	var part: DistanceField = DistanceField.from_until(m, origin, targets, 3)
	var by_dist: Array[Vector2i] = targets.duplicate()
	by_dist.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return full.distance_to(a) < full.distance_to(b))
	for i: int in 3:
		assert_eq(part.distance_to(by_dist[i]), full.distance_to(by_dist[i]))


func test_from_until_counts_duplicate_targets_once() -> void:
	var m: SeaMap = _open_map()
	var targets: Array[Vector2i] = [Vector2i(2, 0), Vector2i(2, 0), Vector2i(9, 9)]
	var part: DistanceField = DistanceField.from_until(m, Vector2i(0, 0), targets, 2)
	assert_eq(part.distance_to(Vector2i(9, 9)), DistanceField.from(m, Vector2i(0, 0)).distance_to(Vector2i(9, 9)))


func test_from_until_with_fewer_reachable_targets_than_count_settles_those() -> void:
	var m: SeaMap = MapFixtures.from_rows(["....#...."])
	var targets: Array[Vector2i] = [Vector2i(1, 0), Vector2i(8, 0)]
	var part: DistanceField = DistanceField.from_until(m, Vector2i(0, 0), targets, 2)
	assert_eq(part.distance_to(Vector2i(1, 0)), 1.0)
	assert_false(part.is_reachable(Vector2i(8, 0)))


func test_from_until_from_land_origin_reaches_nothing() -> void:
	var m: SeaMap = MapFixtures.from_rows(["#.."])
	var targets: Array[Vector2i] = [Vector2i(1, 0)]
	assert_false(DistanceField.from_until(m, Vector2i(0, 0), targets, 1).is_reachable(Vector2i(1, 0)))


func test_dock_in_the_only_open_lane_of_a_three_wide_channel_blocks_the_field() -> void:
	var m: SeaMap = SeaMap.create(15, 10)
	for y: int in 10:
		if y < 3 or y > 5:
			m.set_kind(Vector2i(7, y), TileKind.Kind.ROCK)
	assert_true(DistanceField.from(m, Vector2i(2, 4)).is_reachable(Vector2i(12, 4)), "lane open")
	m.home_docks = [Vector2i(7, 4)] as Array[Vector2i]
	var f: DistanceField = DistanceField.from(m, Vector2i(2, 4))
	assert_false(f.is_reachable(Vector2i(12, 4)), "no route past the dock")
	assert_true(f.is_reachable(Vector2i(7, 4)), "the dock itself is reachable")
