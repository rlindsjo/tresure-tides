extends GutTest

const DIAG: float = 1.41421356


func _path_length(p: Array[Vector2i]) -> float:
	var total: float = 0.0
	for i: int in range(1, p.size()):
		var step: Vector2i = p[i] - p[i - 1]
		total += DIAG if step.x != 0 and step.y != 0 else 1.0
	return total


func test_origin_distance_is_zero() -> void:
	var f: DistanceField = DistanceField.from(MapFixtures.from_rows(["..."]), Vector2i(1, 0))
	assert_eq(f.distance_to(Vector2i(1, 0)), 0.0)


func test_orthogonal_and_diagonal_costs() -> void:
	var f: DistanceField = DistanceField.from(MapFixtures.from_rows(["...", "...", "..."]), Vector2i(0, 0))
	assert_eq(f.distance_to(Vector2i(2, 0)), 2.0)
	assert_almost_eq(f.distance_to(Vector2i(1, 1)), DIAG, 0.0001)
	assert_almost_eq(f.distance_to(Vector2i(2, 2)), 2.0 * DIAG, 0.0001)


func test_land_and_out_of_bounds_are_infinite() -> void:
	var f: DistanceField = DistanceField.from(MapFixtures.from_rows(["..#"]), Vector2i(0, 0))
	assert_eq(f.distance_to(Vector2i(2, 0)), INF)
	assert_eq(f.distance_to(Vector2i(-1, 0)), INF)
	assert_eq(f.distance_to(Vector2i(0, 4)), INF)
	assert_false(f.is_reachable(Vector2i(2, 0)))
	assert_true(f.is_reachable(Vector2i(1, 0)))


func test_enclosed_lagoon_is_unreachable() -> void:
	var m: SeaMap = MapFixtures.from_rows([
		".....",
		".###.",
		".#.#.",
		".###.",
		".....",
	])
	var f: DistanceField = DistanceField.from(m, Vector2i(0, 0))
	assert_eq(f.distance_to(Vector2i(2, 2)), INF)


func test_land_origin_reaches_nothing() -> void:
	var f: DistanceField = DistanceField.from(MapFixtures.from_rows(["#.."]), Vector2i(0, 0))
	assert_false(f.is_reachable(Vector2i(1, 0)))
	assert_false(f.is_reachable(Vector2i(0, 0)))


func test_no_corner_cutting() -> void:
	var f: DistanceField = DistanceField.from(MapFixtures.from_rows([".#", "#."]), Vector2i(0, 0))
	assert_eq(f.distance_to(Vector2i(1, 1)), INF)
	var g: DistanceField = DistanceField.from(MapFixtures.from_rows(["..", "#."]), Vector2i(0, 0))
	assert_eq(g.distance_to(Vector2i(1, 1)), 2.0)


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
		var m: SeaMap = MapFixtures.from_rows(typed)
		var nav := NavGrid.new(m)
		var origin := Vector2i(0, 0)
		var f: DistanceField = DistanceField.from(m, origin)
		for y: int in m.height:
			for x: int in m.width:
				var c := Vector2i(x, y)
				var p: Array[Vector2i] = nav.find_path(origin, c)
				if p.is_empty():
					assert_eq(f.distance_to(c), INF, "unreachable %s" % c)
				else:
					assert_almost_eq(f.distance_to(c), _path_length(p), 0.001, "cell %s" % c)


func test_same_inputs_give_same_field() -> void:
	var m: SeaMap = MapFixtures.from_rows(["......", ".##...", "......"])
	var a: DistanceField = DistanceField.from(m, Vector2i(0, 0))
	var b: DistanceField = DistanceField.from(m, Vector2i(0, 0))
	for y: int in 3:
		for x: int in 6:
			assert_eq(a.distance_to(Vector2i(x, y)), b.distance_to(Vector2i(x, y)))


func test_full_size_all_sea_field_covers_every_cell() -> void:
	var m: SeaMap = SeaMap.create(64, 40)
	var start: int = Time.get_ticks_usec()
	var f: DistanceField = DistanceField.from(m, Vector2i(0, 0))
	var elapsed: int = Time.get_ticks_usec() - start
	gut.p("DistanceField 64x40 all-sea: %d usec" % elapsed)
	assert_almost_eq(f.distance_to(Vector2i(63, 39)), 39.0 * DIAG + 24.0, 0.01)
	assert_true(f.is_reachable(Vector2i(63, 0)))
