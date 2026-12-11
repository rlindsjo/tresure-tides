extends GutTest


func _sea(w: int, h: int) -> SeaMap:
	return SeaMap.create(w, h)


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
	var m: SeaMap = _sea(11, 9)
	for y: int in range(2, 7):
		m.set_kind(Vector2i(5, y), TileKind.Kind.ROCK)
	var nav := NavGrid.new(m)
	var p: Array[Vector2i] = nav.find_path(Vector2i(1, 4), Vector2i(9, 4))
	assert_false(p.is_empty())
	for c: Vector2i in p:
		assert_true(nav.is_sailable(c))
		assert_true(Passability.is_open(m, c))
	assert_eq(p[0], Vector2i(1, 4))
	assert_eq(p[p.size() - 1], Vector2i(9, 4))


func test_diagonal_between_open_cells_needs_both_orthogonals_open() -> void:
	# Rock at (4,2) closes (3,3) but leaves (2,3) and (3,4) open; the diagonal
	# between them would cut the closed corner.
	var m: SeaMap = _sea(9, 9)
	m.set_kind(Vector2i(4, 2), TileKind.Kind.ROCK)
	assert_false(Passability.is_open(m, Vector2i(3, 3)))
	assert_true(Passability.is_open(m, Vector2i(2, 3)))
	assert_true(Passability.is_open(m, Vector2i(3, 4)))
	var nav := NavGrid.new(m)
	var p: Array[Vector2i] = nav.find_path(Vector2i(2, 3), Vector2i(3, 4))
	assert_eq(p.size(), 3, "a detour, not the diagonal")
	assert_false(p.has(Vector2i(3, 3)))


func test_open_water_uses_diagonals() -> void:
	var nav: NavGrid = _nav(["...", "...", "..."])
	assert_eq(nav.find_path(Vector2i(0, 0), Vector2i(2, 2)).size(), 3)


func test_enclosed_lagoon_is_unreachable() -> void:
	var m: SeaMap = _sea(11, 11)
	for i: int in range(2, 9):
		for edge: Vector2i in [Vector2i(i, 2), Vector2i(i, 8), Vector2i(2, i), Vector2i(8, i)]:
			m.set_kind(edge, TileKind.Kind.ROCK)
	assert_true(Passability.is_open(m, Vector2i(5, 5)), "the lagoon centre is open")
	var nav := NavGrid.new(m)
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(5, 5)).is_empty())


func test_land_endpoints_give_empty_path() -> void:
	var nav: NavGrid = _nav(["..#"])
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(2, 0)).is_empty())
	assert_true(nav.find_path(Vector2i(2, 0), Vector2i(0, 0)).is_empty())


func test_out_of_bounds_input_gives_empty_path() -> void:
	var nav: NavGrid = _nav(["..."])
	assert_true(nav.find_path(Vector2i(-1, 0), Vector2i(2, 0)).is_empty())
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(3, 0)).is_empty())
	assert_true(nav.find_path(Vector2i(0, 0), Vector2i(0, 5)).is_empty())


func test_is_sailable_matches_open_cells_and_docks() -> void:
	var m: SeaMap = _sea(9, 9)
	m.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	m.home_docks = [Vector2i(4, 5)] as Array[Vector2i]
	var nav := NavGrid.new(m)
	assert_true(nav.is_sailable(Vector2i(0, 0)))
	assert_false(nav.is_sailable(Vector2i(4, 4)), "land")
	assert_false(nav.is_sailable(Vector2i(3, 4)), "beside land")
	assert_true(nav.is_sailable(Vector2i(4, 5)), "a dock beside land")
	assert_false(nav.is_sailable(Vector2i(-1, 0)))
	assert_false(nav.is_sailable(Vector2i(9, 9)))


func test_a_path_to_a_dock_ends_with_its_approach_cell_then_the_dock() -> void:
	var m: SeaMap = _sea(9, 9)
	m.set_kind(Vector2i(4, 4), TileKind.Kind.SAND)
	m.home_docks = [Vector2i(4, 5)] as Array[Vector2i]
	var nav := NavGrid.new(m)
	var p: Array[Vector2i] = nav.find_path(Vector2i(0, 8), Vector2i(4, 5))
	assert_eq(p[p.size() - 1], Vector2i(4, 5))
	assert_eq(p[p.size() - 2], Vector2i(4, 6), "entered orthogonally from the approach cell")
	var back: Array[Vector2i] = nav.find_path(Vector2i(4, 5), Vector2i(0, 8))
	assert_eq(back[0], Vector2i(4, 5))
	assert_eq(back[1], Vector2i(4, 6), "leaves orthogonally through the approach cell")


func test_dock_in_a_two_tile_gap_does_not_join_two_areas() -> void:
	# A wall at x = 7 with a 2 tile gap (rows 4 and 5): the gap is closed, and a
	# dock inside it must not make a route from the left sea to the right sea.
	var m: SeaMap = _sea(15, 10)
	for y: int in 10:
		if y != 4 and y != 5:
			m.set_kind(Vector2i(7, y), TileKind.Kind.ROCK)
	assert_false(Passability.is_open(m, Vector2i(7, 4)))
	assert_false(Passability.is_open(m, Vector2i(7, 5)))
	var shut := NavGrid.new(m)
	assert_true(shut.find_path(Vector2i(2, 4), Vector2i(12, 4)).is_empty(), "closed gap")
	m.home_docks = [Vector2i(7, 4)] as Array[Vector2i]
	var nav := NavGrid.new(m)
	assert_true(nav.is_sailable(Vector2i(7, 4)))
	assert_true(nav.find_path(Vector2i(2, 4), Vector2i(12, 4)).is_empty(), "no routing across a dock")
	var field: DistanceField = DistanceField.from(m, Vector2i(2, 4))
	assert_false(field.is_reachable(Vector2i(12, 4)))


func test_dock_in_the_only_open_lane_of_a_three_wide_channel_blocks_the_route() -> void:
	# Wall at x = 7 with a gap of rows 3..5: only (7,4) is open, with approach
	# cells (6,4) and (8,4) on both sides. The dock is a path end, so it must not
	# be routed through, even though both approaches are open.
	var m: SeaMap = _sea(15, 10)
	for y: int in 10:
		if y < 3 or y > 5:
			m.set_kind(Vector2i(7, y), TileKind.Kind.ROCK)
	assert_true(Passability.is_open(m, Vector2i(7, 4)))
	assert_true(NavGrid.new(m).find_path(Vector2i(2, 4), Vector2i(12, 4)).size() > 0, "lane open")
	m.home_docks = [Vector2i(7, 4)] as Array[Vector2i]
	var nav := NavGrid.new(m)
	assert_true(nav.find_path(Vector2i(2, 4), Vector2i(12, 4)).is_empty(), "no route past the dock")
	assert_false(nav.find_path(Vector2i(2, 4), Vector2i(7, 4)).is_empty(), "the dock itself is reachable")
	assert_false(nav.find_path(Vector2i(12, 4), Vector2i(7, 4)).is_empty(), "from the other side too")
