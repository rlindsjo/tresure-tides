extends GutTest


func _nav(rows: Array[String]) -> NavGrid:
	var m: SeaMap = MapFixtures.from_rows(rows)
	assert_not_null(m)
	return NavGrid.new(m)


func test_straight_path_includes_both_ends() -> void:
	var nav: NavGrid = _nav(["....."])
	var p: Array[Vector2i] = nav.find_path(Vector2i(0, 0), Vector2i(4, 0))
	assert_eq(p.size(), 5)
	assert_eq(p[0], Vector2i(0, 0))
	assert_eq(p[4], Vector2i(4, 0))


func test_same_cell_gives_single_cell_path() -> void:
	var nav: NavGrid = _nav(["..."])
	assert_eq(nav.find_path(Vector2i(1, 0), Vector2i(1, 0)), [Vector2i(1, 0)] as Array[Vector2i])


func test_path_goes_around_island() -> void:
	var nav: NavGrid = _nav([
		".....",
		"..#..",
		"..#..",
		"..#..",
		".....",
	])
	var p: Array[Vector2i] = nav.find_path(Vector2i(0, 2), Vector2i(4, 2))
	assert_false(p.is_empty())
	for c: Vector2i in p:
		assert_true(nav.is_sailable(c))
	assert_eq(p[0], Vector2i(0, 2))
	assert_eq(p[p.size() - 1], Vector2i(4, 2))


func test_path_does_not_cut_corners_past_land() -> void:
	# Diagonal (0,0)->(1,1) would squeeze between two land tiles.
	var nav: NavGrid = _nav([
		".#",
		"#.",
	])
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(1, 1)).is_empty())


func test_no_diagonal_when_one_neighbour_is_land() -> void:
	var nav: NavGrid = _nav([
		"..",
		"#.",
	])
	var p: Array[Vector2i] = nav.find_path(Vector2i(0, 0), Vector2i(1, 1))
	assert_eq(p, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)] as Array[Vector2i])


func test_open_water_uses_diagonals() -> void:
	var nav: NavGrid = _nav(["...", "...", "..."])
	assert_eq(nav.find_path(Vector2i(0, 0), Vector2i(2, 2)).size(), 3)


func test_enclosed_lagoon_is_unreachable() -> void:
	var nav: NavGrid = _nav([
		".....",
		".###.",
		".#.#.",
		".###.",
		".....",
	])
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(2, 2)).is_empty())


func test_land_endpoints_give_empty_path() -> void:
	var nav: NavGrid = _nav(["..#"])
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(2, 0)).is_empty())
	assert_true(nav.find_path(Vector2i(2, 0), Vector2i(0, 0)).is_empty())


func test_out_of_bounds_input_gives_empty_path() -> void:
	var nav: NavGrid = _nav(["..."])
	assert_true(nav.find_path(Vector2i(-1, 0), Vector2i(2, 0)).is_empty())
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(3, 0)).is_empty())
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(0, 5)).is_empty())


func test_is_sailable_matches_map() -> void:
	var nav: NavGrid = _nav([".#g", "r.."])
	assert_true(nav.is_sailable(Vector2i(0, 0)))
	assert_false(nav.is_sailable(Vector2i(1, 0)))
	assert_false(nav.is_sailable(Vector2i(2, 0)))
	assert_false(nav.is_sailable(Vector2i(0, 1)))
	assert_false(nav.is_sailable(Vector2i(-1, 0)))
	assert_false(nav.is_sailable(Vector2i(9, 9)))
